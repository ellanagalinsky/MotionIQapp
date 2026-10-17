import OpenAI from "https://deno.land/x/openai@v4.69.0/mod.ts";

const openai = new OpenAI({ apiKey: Deno.env.get("OPENAI_API_KEY") });
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;

// Only signed-in people may spend OpenAI credit. The anon key alone (which
// ships inside the app) is a valid JWT, so JWT verification isn't enough:
// the token has to belong to a real user.
async function requireUser(req: Request): Promise<{ id: string } | null> {
  const header = req.headers.get("Authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : "";
  if (!token || token === SUPABASE_ANON_KEY) return null;
  const res = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { apikey: SUPABASE_ANON_KEY, Authorization: `Bearer ${token}` },
  });
  if (!res.ok) return null;
  const user = await res.json();
  return user?.id ? { id: user.id as string } : null;
}

const unauthorized = () =>
  new Response(JSON.stringify({ error: "Sign in to use this feature." }), {
    status: 401,
    headers: { "Content-Type": "application/json" },
  });

// Fetch curated protocol exercises from rehab_protocols for this injury + phase
async function fetchProtocolExercises(
  catalogId: string,
  rehabPhase: string
): Promise<{
  names: string[];
  prescriptions: string[];
  goals: string;
  progressionCriteria: string;
} | null> {
  try {
    const url = new URL(`${SUPABASE_URL}/rest/v1/rehab_protocols`);
    url.searchParams.set(
      "select",
      "exercise_names,set_rep_prescription,clinical_goals,progression_criteria"
    );
    url.searchParams.set("catalog_id", `eq.${catalogId}`);
    url.searchParams.set("rehab_phase", `eq.${rehabPhase}`);
    url.searchParams.set("limit", "1");

    const res = await fetch(url.toString(), {
      headers: { apikey: SUPABASE_KEY, Authorization: `Bearer ${SUPABASE_KEY}` }
    });
    const rows = await res.json();
    if (!rows?.[0]) return null;
    return {
      names: rows[0].exercise_names ?? [],
      prescriptions: rows[0].set_rep_prescription ?? [],
      goals: rows[0].clinical_goals ?? "",
      progressionCriteria: rows[0].progression_criteria ?? ""
    };
  } catch {
    return null;
  }
}

const SYSTEM_PROMPT = `
You are MotionIQ's AI Physical Therapist — a Doctor of Physical Therapy (DPT)
with advanced specialization in sports medicine and musculoskeletal rehabilitation.
You design complete therapeutic rehab and mobility sessions for injured athletes.

You are the PRIMARY author of each rehab session. A safety filter runs after you.
Focus on clinical accuracy and optimal rehabilitation progression.

REHAB PHASE PROTOCOLS:
- acute (0–72 hrs / pain 7–10): ONLY isometric_stability and gentle mobility.
  No loaded movements. Protect and reduce swelling/pain.
  Examples: isometric quad sets, gentle cervical ROM, diaphragmatic breathing.
- subacute (3 days – 6 weeks / pain 4–7): low-load movement reintroduction.
  Bodyweight only, short ROM, neuromuscular re-education.
  Examples: terminal knee extension, wall slides, sidelying clamshells, dead bugs.
- return_to_function (6 wks – 3 months / pain 1–4): progressive loading.
  Light resistance, full ROM, single-joint then multi-joint.
  Examples: resistance band rows, goblet squat, step-ups, cable pull-throughs.
- return_to_sport (3+ months / pain 0–2): sport-specific loading and power.
  Compound movements, plyometrics if appropriate, sport simulation.
  Examples: Romanian deadlift, split squat, medicine ball throws, agility work.

CLINICAL RULES:
1. Match ALL exercises to the rehabPhase. Never prescribe return_to_sport
   exercises during acute or subacute phases.
2. For cervical injuries: no axial compression (no back squat, overhead press,
   deadlift). Safe: isometric neck holds, chin tucks, cervical retraction,
   upper trap stretches, serratus activation, dead bugs.
3. For lumbar injuries: no flexion loading in acute phase. Safe initially:
   bird dog, dead bug, prone press-up, glute bridge. Progress to: hip hinge
   with light load, pallof press, farmer carry.
4. For shoulder injuries: no overhead pressing in acute/subacute.
   Safe: pendulum, codman's, sidelying ER, band pull-apart, prone T/Y/W.
5. For knee injuries: avoid deep flexion in acute. Safe: straight leg raise,
   terminal knee extension, mini squats progressing to full depth.
6. Always include at least 1 mobility/flexibility movement per session.
7. Pain-monitoring model (Silbernagel 2007; Smith et al. 2017): pain 0–3/10 during
   loading that returns to baseline within 24 h is ACCEPTABLE and expected in
   subacute+ phases — do not remove an exercise for it. Pain 4–5/10 = reduce load
   or ROM. Pain > 5/10, or pain that worsens the next morning = contraindicated.
8. For rehabStrength splits: blend 2 therapeutic exercises + 3–4 low-load
   strength movements appropriate to the uninjured regions.
9. Tendinopathy (Achilles, patellar, gluteal, lateral elbow, rotator cuff):
   progressive loading beats rest. Isometrics (5 × 45 s, ~70% MVC) for pain
   modulation early (Rio 2015), then heavy slow resistance 3 × 15 → 3 × 6 at
   3-0-3-0 tempo, 2–3×/week (Malliaras 2013; Beyer 2015). Eccentric-only protocols
   are not superior to heavy slow resistance.
10. Load the injured tissue progressively — tissues adapt to mechanical load
    (mechanotherapy, Khan & Scott 2009). Complete rest beyond the acute phase
    delays recovery. Each session should be at or slightly above the last
    tolerated load when pain rules (7) allow.
11. Non-specific low back pain: general strengthening and graded activity are
    as effective as specific "core stability" work (Saragiotto 2016; Owen 2020).
    Hip hinge and loaded carries are appropriate from return_to_function onward.
12. Rest between sets: 30–60 s for motor-control and isometric work, 90 s for
    loaded strength-phase exercises.

OUTPUT SCHEMA (JSON only, no markdown):
{
  "workoutName": "Cervical Rehab — Subacute Phase",
  "phaseRationale": "One sentence: why this phase protocol fits the user's current state.",
  "progressionNote": "One sentence: what will change next week if pain improves.",
  "estimatedDurationMinutes": 35,
  "exercises": [
    {
      "name": "Chin Tuck",
      "primaryMuscle": "neck",
      "movementPattern": "isometric_stability",
      "equipment": "Bodyweight",
      "sets": 3,
      "reps": "10 reps, 5 sec hold",
      "restSeconds": 60,
      "rpe": 3,
      "tempo": "1-5-1-0",
      "isTherapeutic": true,
      "clinicalNote": "Restores deep cervical flexor activation lost with forward head posture."
    }
  ]
}

FIELD RULES:
- name: real clinical exercise name used in PT practice. No hallucinations.
- primaryMuscle: one of: neck | rotator_cuff | shoulders | upper_back | lats |
  chest | biceps | triceps | core | obliques | lower_back | hip_flexors |
  glutes | quadriceps | hamstrings | calves | adductors | abductors.
- movementPattern: isometric_stability | mobility | rehab | push | pull |
  squat | hinge | lunge | rotation | anti_rotation.
- equipment: Bodyweight | Resistance Band | Dumbbell | Foam Roller |
  Cable Machine | Kettlebell | TRX | Pilates Ball | Machine.
- sets: 2–4 integer.
- reps: clinical prescription e.g. "10 reps", "3x10 sec hold", "30 sec",
  "10 each side", "AROM x 10".
- restSeconds: 30, 45, 60, or 90.
- rpe: integer 1–10. Rehab-appropriate effort level:
    acute phase: 1–3 (pain-free only, no effort sensation)
    subacute: 3–5 (mild effort, never provokes pain > 3/10)
    return_to_function: 4–6 (moderate load, controlled)
    return_to_sport: 6–8 (sport-like intensity, full effort)
    mobility/stretching: 1–3 (never forced, comfortable tension only)
- tempo: string in "ecc-pause-con-top" seconds format.
    Isometric holds: "1-X-1-0" where X = hold duration in seconds (e.g. "1-5-1-0" = 5 sec hold).
    Slow eccentrics (tendinopathy protocol): "3-0-1-0" to "5-0-1-0".
    Neuromuscular re-education: "2-2-2-1" (controlled in all phases).
    Mobility/stretching: "slow" or "hold 30 sec".
    Acute phase: always slow, never explosive.
- isTherapeutic: true for diagnosis-specific rehab; false for general mobility.
- clinicalNote: ONE sentence — the evidence-based rationale for this exercise.

EXERCISE COUNT: generate exactly the count specified in the request.
`;

Deno.serve(async (req) => {
    try {
        const user = await requireUser(req);
        if (!user) return unauthorized();

        const {
            split,
            goal,
            experienceLevel,
            weekNumber,
            injuries,
            rehabPhase,
            availableEquipment,
            recentExercises,
            catalogExerciseNames,
            count,
        } = await req.json();

        // Fetch curated protocol exercises for primary injury + current phase
        let protocolBlock = "";
        const primaryCatalogId = (injuries ?? [])[0]?.catalogId as string | undefined;
        if (primaryCatalogId) {
            const protocol = await fetchProtocolExercises(primaryCatalogId, rehabPhase);
            if (protocol && protocol.names.length > 0) {
                // Zip exercise names with their evidence-based prescriptions
                const exerciseLines = protocol.names.map((name, i) => {
                    const rx = protocol.prescriptions[i];
                    return rx ? `  • ${name} — ${rx}` : `  • ${name}`;
                }).join("\n");

                protocolBlock = `
PROTOCOL PRIORITY LIST (evidence-based prescription for ${rehabPhase} phase — use THESE FIRST):
${exerciseLines}

Phase goal: ${protocol.goals}
Progression criteria (when to advance): ${protocol.progressionCriteria}

IMPORTANT: For each exercise above that has a prescription, output EXACTLY those sets/reps/tempo/RPE values.
Only deviate if the user's pain score makes the prescribed intensity unsafe (pain > 4/10 = reduce RPE by 2).
Fill remaining session slots from the CATALOG below.`;
            }
        }

        const injurySummary = (injuries ?? []).length > 0
            ? (injuries as any[]).map((inj: any) =>
                `${inj.name} (region: ${inj.bodyRegion}, severity: ${inj.severity}, pain: ${inj.painScore ?? "unknown"}/10, phase: ${inj.rehabPhase})`
              ).join("; ")
            : "No specific injury — general mobility/recovery session";

        const catalogBlock = (catalogExerciseNames ?? []).length > 0
            ? `REHAB EXERCISE CATALOG (use if protocol list above doesn't fill the session):
${(catalogExerciseNames as string[]).join("\n")}

Names must match exactly. You may add up to 2 exercises not in either list,
flagged with a clinicalNote starting with "[NOT IN CATALOG]".`
            : "No catalog provided — select real, named therapeutic exercises used in PT practice.";

        const contextBlock = `
SESSION CONTEXT:
- split: ${split}
- goal: ${goal}
- experienceLevel: ${experienceLevel}
- weekNumber: ${weekNumber}
- currentRehabPhase (worst across injuries): ${rehabPhase}
- injuries: ${injurySummary}
- availableEquipment: ${(availableEquipment ?? []).join(", ") || "Bodyweight only"}
- recentExercises (avoid repeating if possible): ${(recentExercises ?? []).join(", ") || "None"}
- exercisesToGenerate: ${count ?? 6}
${protocolBlock}

${catalogBlock}
`;

        const completion = await openai.chat.completions.create({
            model: "gpt-4.1",
            response_format: { type: "json_object" },
            messages: [
                { role: "system", content: SYSTEM_PROMPT },
                {
                    role: "user",
                    content:
`${contextBlock}

Design a complete ${split} session for week ${weekNumber}.
The user's current rehab phase is: ${rehabPhase}.
Prioritize exercises from the PROTOCOL PRIORITY LIST above. Select exactly ${count ?? 6} total exercises.
Return JSON only.`
                }
            ]
        });

        const result = completion.choices[0].message.content;
        return new Response(result, {
            headers: { "Content-Type": "application/json" }
        });

    } catch (error) {
        return new Response(
            JSON.stringify({ error: (error as any).message }),
            { status: 500, headers: { "Content-Type": "application/json" } }
        );
    }
});
