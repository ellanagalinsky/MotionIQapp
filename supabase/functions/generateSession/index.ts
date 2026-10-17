// generateSession — MotionIQ
// Flow: auth → apply_progression (each active injury) → next_load_envelope
//       → OpenAI (constrained to envelope) → validate/clamp → program_workouts + plan_snapshots
//
// The database is the source of truth. The model only orders/selects/explains within
// the envelope; anything outside it is rejected or clamped and logged in plan_snapshots.

import OpenAI from "https://deno.land/x/openai@v4.69.0/mod.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

const MODEL = "gpt-4.1";
const openai = new OpenAI({ apiKey: Deno.env.get("OPENAI_API_KEY") });

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });

// ---------- types (mirror next_load_envelope output) ----------
type EnvelopeExercise = {
  exercise_id: string; name: string; movement_pattern: string | null; exercise_type: string;
  primary_muscle: string | null; equipment: string | null; unilateral: boolean | null;
  rehab_phase: string | null; default_sets: number | null; default_reps_or_duration: string | null;
  last_used_lbs: number | null; last_used_reps: string | null; suggested_load_lbs: number | null;
};
type Envelope = {
  user_id: string; generated_at: string;
  injuries: { user_injury_id: string; catalog_id: string; body_region: string | null; side: string;
              rehab_phase: string; severity: string; rule_id: number; requires_physician: boolean }[];
  envelope: { rpe_ceiling: number | null; sets_min: number | null; sets_max: number | null;
              reps_min: number | null; reps_max: number | null; load_increment_pct: number | null };
  allowed_exercises: EnvelopeExercise[];
};
type ModelExercise = {
  exercise_id: string; sets: number; reps: string; target_rpe: number;
  load_lbs: number | null; rest_seconds: number; is_therapeutic: boolean; clinical_note: string;
};
type ModelPlan = {
  workout_name: string; phase_rationale: string; progression_note: string;
  estimated_duration_minutes: number; exercises: ModelExercise[];
};

// ---------- prompt ----------
const SYSTEM_PROMPT = `
You are MotionIQ's AI Physical Therapist (DPT, sports medicine). You compose a single training
session for an injured athlete.

HARD CONSTRAINTS — these are enforced by a validator after you respond; violations are discarded:
1. Select ONLY from ALLOWED_EXERCISES. Reference them by exercise_id exactly as given. Never invent
   an exercise. Never use a name that is not paired with an id in the list.
2. sets must be within [sets_min, sets_max]; target_rpe must be <= rpe_ceiling.
3. load_lbs must be <= suggested_load_lbs when one is given; null when the exercise is bodyweight
   or the athlete has no load history for it.
4. Return exactly the requested number of exercises, no duplicate exercise_ids.

CLINICAL GUIDANCE — use your judgment inside the constraints:
- Order: mobility/activation → therapeutic work for the injured region → loaded work → accessory.
- Respect recent_exercises: rotate variety across sessions where the envelope allows.
- Balance the session across the requested focus_area; never load only the injured region.
- reps: use the envelope rep range for loaded work; use time/holds ("3x30 sec", "10 each side")
  for isometric and mobility work.
- rest_seconds: 30 | 45 | 60 | 90 | 120.
- clinical_note: ONE sentence of evidence-based rationale per exercise.

OUTPUT SCHEMA (JSON only, no markdown):
{
  "workout_name": "Lumbar Rehab — Subacute, Week 2",
  "phase_rationale": "One sentence.",
  "progression_note": "One sentence: what changes next session if symptoms stay within limits.",
  "estimated_duration_minutes": 40,
  "exercises": [
    { "exercise_id": "EX0153", "sets": 3, "reps": "10 each side", "target_rpe": 4,
      "load_lbs": null, "rest_seconds": 45, "is_therapeutic": true,
      "clinical_note": "Trains lumbar anti-rotation with minimal disc load." }
  ]
}`;

function buildUserPrompt(env: Envelope, allowed: EnvelopeExercise[], opts: {
  focus_area: string; count: number; week_number: number; recent: string[]; equipment: string[];
}) {
  const inj = env.injuries.map((i) =>
    `${i.catalog_id} (${i.body_region ?? "?"}, ${i.side}) — phase: ${i.rehab_phase}, severity: ${i.severity}` +
    (i.requires_physician ? " [physician clearance flag set]" : "")).join("; ") || "none active";
  const e = env.envelope;
  const list = allowed.map((x) =>
    `${x.exercise_id} | ${x.name} | ${x.exercise_type} | ${x.movement_pattern ?? "-"} | ${x.primary_muscle ?? "-"} | ${x.equipment ?? "-"}` +
    (x.suggested_load_lbs != null ? ` | suggested_load_lbs=${x.suggested_load_lbs}` : "") +
    (x.default_reps_or_duration ? ` | default=${x.default_sets ?? "?"}x${x.default_reps_or_duration}` : "")).join("\n");
  return `
SESSION CONTEXT
- focus_area: ${opts.focus_area}
- week_number: ${opts.week_number}
- exercises_to_generate: ${opts.count}
- active_injuries: ${inj}
- available_equipment: ${opts.equipment.length ? opts.equipment.join(", ") : "any listed"}
- recent_exercises (rotate away from if possible): ${opts.recent.length ? opts.recent.join(", ") : "none"}

DOSING ENVELOPE (tightest across all active injuries)
- sets_min=${e.sets_min} sets_max=${e.sets_max} reps_min=${e.reps_min} reps_max=${e.reps_max}
- rpe_ceiling=${e.rpe_ceiling} load_increment_pct=${e.load_increment_pct}

ALLOWED_EXERCISES (exercise_id | name | type | pattern | primary_muscle | equipment | extras)
${list}

Return JSON only.`;
}

// ---------- validation ----------
function validate(plan: ModelPlan, env: Envelope, allowed: EnvelopeExercise[], count: number) {
  const errors: string[] = [];
  const byId = new Map(allowed.map((x) => [x.exercise_id, x]));
  const e = env.envelope;
  const seen = new Set<string>();
  const out: (ModelExercise & { name: string; movement_pattern: string | null; exercise_type: string; equipment: string | null })[] = [];

  for (const [i, ex] of (plan.exercises ?? []).entries()) {
    const ref = byId.get(ex?.exercise_id);
    if (!ref) { errors.push(`#${i}: exercise_id '${ex?.exercise_id}' not in envelope — dropped`); continue; }
    if (seen.has(ref.exercise_id)) { errors.push(`#${i}: duplicate ${ref.exercise_id} — dropped`); continue; }
    seen.add(ref.exercise_id);

    let sets = Number.isInteger(ex.sets) ? ex.sets : (e.sets_min ?? 3);
    if (e.sets_min != null && sets < e.sets_min) { errors.push(`${ref.exercise_id}: sets ${sets} < min — clamped`); sets = e.sets_min; }
    if (e.sets_max != null && sets > e.sets_max) { errors.push(`${ref.exercise_id}: sets ${sets} > max — clamped`); sets = e.sets_max; }

    let rpe = typeof ex.target_rpe === "number" ? ex.target_rpe : (e.rpe_ceiling ?? 5);
    if (e.rpe_ceiling != null && rpe > e.rpe_ceiling) { errors.push(`${ref.exercise_id}: rpe ${rpe} > ceiling — clamped`); rpe = e.rpe_ceiling; }

    let load: number | null = typeof ex.load_lbs === "number" ? ex.load_lbs : null;
    if (load != null && ref.suggested_load_lbs != null && load > ref.suggested_load_lbs) {
      errors.push(`${ref.exercise_id}: load ${load} > suggested ${ref.suggested_load_lbs} — clamped`); load = ref.suggested_load_lbs;
    }
    if (load != null && ref.suggested_load_lbs == null && ref.last_used_lbs == null) {
      errors.push(`${ref.exercise_id}: load given with no history — nulled`); load = null;
    }

    const rest = [30, 45, 60, 90, 120].includes(ex.rest_seconds) ? ex.rest_seconds : 60;
    out.push({
      exercise_id: ref.exercise_id, name: ref.name, movement_pattern: ref.movement_pattern,
      exercise_type: ref.exercise_type, equipment: ref.equipment,
      sets, reps: typeof ex.reps === "string" && ex.reps.trim() ? ex.reps : (ref.default_reps_or_duration ?? `${e.reps_min ?? 8}-${e.reps_max ?? 12}`),
      target_rpe: rpe, load_lbs: load, rest_seconds: rest,
      is_therapeutic: !!ex.is_therapeutic, clinical_note: String(ex.clinical_note ?? "").slice(0, 300),
    });
  }
  if (out.length !== count) errors.push(`expected ${count} exercises, got ${out.length} after validation`);
  return { exercises: out, errors };
}

// Deterministic top-up so the user always gets a full session even if the model misbehaves twice.
function deterministicFill(existing: { exercise_id: string }[], allowed: EnvelopeExercise[], env: Envelope, count: number) {
  const have = new Set(existing.map((x) => x.exercise_id));
  const order = ["mobility", "isometric", "rehab", "prehab", "strength", "plyometric"];
  const pool = allowed.filter((x) => !have.has(x.exercise_id))
    .sort((a, b) => order.indexOf(a.exercise_type) - order.indexOf(b.exercise_type));
  const added: any[] = [];
  for (const x of pool) {
    if (existing.length + added.length >= count) break;
    added.push({
      exercise_id: x.exercise_id, name: x.name, movement_pattern: x.movement_pattern, exercise_type: x.exercise_type,
      equipment: x.equipment, sets: env.envelope.sets_min ?? 3,
      reps: x.default_reps_or_duration ?? `${env.envelope.reps_min ?? 8}-${env.envelope.reps_max ?? 12}`,
      target_rpe: Math.min(env.envelope.rpe_ceiling ?? 5, 5), load_lbs: null, rest_seconds: 60,
      is_therapeutic: x.exercise_type !== "strength", clinical_note: "Added by deterministic fill (model under-delivered).",
    });
  }
  return added;
}

const norm = (s: string | null | undefined) => (s ?? "").toLowerCase().replace(/[\s_-]+/g, "");

// ---------- handler ----------
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    // 1. auth — user identity from the caller's JWT, writes via service role
    const authHeader = req.headers.get("Authorization") ?? "";
    const userClient = createClient(SUPABASE_URL, ANON_KEY, { global: { headers: { Authorization: authHeader } } });
    const { data: { user }, error: authErr } = await userClient.auth.getUser();
    if (authErr || !user) return json({ error: "unauthorized" }, 401);
    const db = createClient(SUPABASE_URL, SERVICE_KEY);

    const body = await req.json().catch(() => ({}));
    const count = Math.min(Math.max(Number(body.count ?? 6), 3), 10);
    const focus_area = String(body.focus_area ?? body.split ?? "rehab");
    const week_number = Number(body.week_number ?? 1);
    const day_number = Number(body.day_number ?? 1);
    const equipment: string[] = Array.isArray(body.available_equipment) ? body.available_equipment : [];
    const dry_run = body.dry_run === true;

    // 2. progression check — advance/hold/regress every active injury BEFORE building the envelope
    const { data: injuries } = await db.from("user_injuries").select("id").eq("user_id", user.id).eq("is_active", true);
    const progression: any[] = [];
    for (const inj of injuries ?? []) {
      const { data, error } = await db.rpc("apply_progression", { p_user_injury_id: inj.id });
      if (error) progression.push({ user_injury_id: inj.id, error: error.message });
      else progression.push({ user_injury_id: inj.id, decision: data.decision, from: data.from_phase, to: data.to_phase, reason: data.reason });
    }

    // 3. envelope — the only thing the model sees
    const { data: envData, error: envErr } = await db.rpc("next_load_envelope", { p_user_id: user.id });
    if (envErr) return json({ error: `envelope: ${envErr.message}` }, 500);
    const env = envData as Envelope;

    let allowed = env.allowed_exercises ?? [];
    if (equipment.length) {
      const want = new Set(equipment.map(norm));
      want.add("bodyweight"); want.add("");
      allowed = allowed.filter((x) => want.has(norm(x.equipment)));
    }
    if (allowed.length < count) return json({ error: "envelope too small for requested count", allowed: allowed.length, progression }, 422);

    // recent exercises for variety
    const { data: recentRows } = await db.from("user_exercise_logs").select("exercise_id")
      .eq("user_id", user.id).order("logged_at", { ascending: false }).limit(30);
    const recent = [...new Set((recentRows ?? []).map((r: any) => r.exercise_id))];

    // 4. program
    let program_id: string | null = body.program_id ?? null;
    if (!program_id && !dry_run) {
      const { data: prog } = await db.from("user_programs").select("id").eq("user_id", user.id).eq("is_active", true)
        .order("generated_at", { ascending: false }).limit(1).maybeSingle();
      if (prog) program_id = prog.id;
      else {
        const { data: created, error } = await db.from("user_programs").insert({
          user_id: user.id, program_type: focus_area, injury_ids: env.injuries.map((i) => i.catalog_id), weeks_total: 12, is_active: true,
        }).select("id").single();
        if (error) return json({ error: `program: ${error.message}` }, 500);
        program_id = created.id;
      }
    }

    // 5. model — up to 2 attempts, second one gets the validator's complaints
    const userPrompt = buildUserPrompt(env, allowed, { focus_area, count, week_number, recent, equipment });
    let plan: ModelPlan | null = null; let validated: ReturnType<typeof validate> | null = null;
    let rawResponses: any[] = [];
    for (let attempt = 0; attempt < 2; attempt++) {
      const messages: any[] = [{ role: "system", content: SYSTEM_PROMPT }, { role: "user", content: userPrompt }];
      if (attempt > 0 && validated) {
        messages.push({ role: "assistant", content: JSON.stringify(plan) });
        messages.push({ role: "user", content: `The validator rejected parts of that plan:\n- ${validated.errors.join("\n- ")}\nRegenerate the full plan fixing every issue. JSON only.` });
      }
      const completion = await openai.chat.completions.create({ model: MODEL, response_format: { type: "json_object" }, temperature: 0.4, messages });
      const raw = completion.choices[0].message.content ?? "{}";
      rawResponses.push(raw);
      try { plan = JSON.parse(raw); } catch { plan = { exercises: [] } as any; }
      validated = validate(plan!, env, allowed, count);
      if (validated.exercises.length === count) break;
    }
    let exercises = validated!.exercises;
    const fillErrors: string[] = [];
    if (exercises.length < count) {
      const added = deterministicFill(exercises, allowed, env, count);
      fillErrors.push(`deterministic fill added ${added.length} exercise(s)`);
      exercises = [...exercises, ...added];
    }

    const workoutPayload = {
      workout_name: plan?.workout_name ?? `${focus_area} — week ${week_number}`,
      phase_rationale: plan?.phase_rationale ?? null,
      progression_note: plan?.progression_note ?? null,
      envelope: env.envelope,
      injuries: env.injuries,
      exercises,
    };
    const estimated = Number.isFinite(plan?.estimated_duration_minutes) ? plan!.estimated_duration_minutes : exercises.length * 6;

    if (dry_run) return json({ dry_run: true, progression, workout: workoutPayload, validation_errors: [...validated!.errors, ...fillErrors] });

    // 6. persist — workout first, then the audit snapshot pointing at it
    const { data: workout, error: wErr } = await db.from("program_workouts").insert({
      program_id, week_number, day_number, focus_area, exercises: workoutPayload, estimated_duration: estimated,
    }).select("id").single();
    if (wErr) return json({ error: `program_workouts: ${wErr.message}` }, 500);

    await db.from("plan_snapshots").insert({
      user_id: user.id, program_id, workout_id: workout.id,
      envelope: { envelope: env.envelope, injuries: env.injuries, allowed_count: allowed.length, equipment_filter: equipment, progression },
      model_name: MODEL, model_prompt: userPrompt,
      model_response: { attempts: rawResponses },
      validated_plan: workoutPayload,
      validation_errors: [...validated!.errors, ...fillErrors],
    });

    return json({ workout_id: workout.id, program_id, progression, workout: workoutPayload, validation_errors: [...validated!.errors, ...fillErrors] });
  } catch (err) {
    return json({ error: (err as Error).message }, 500);
  }
});
