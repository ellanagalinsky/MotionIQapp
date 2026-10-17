import OpenAI from "https://deno.land/x/openai@v4.69.0/mod.ts";

const openai = new OpenAI({ apiKey: Deno.env.get("OPENAI_API_KEY") });
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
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

const SYSTEM_PROMPT = `
You are MotionIQ's AI progressive overload coach — a CSCS with 20 years of periodization experience.

A user just finished a workout. Your job is to analyze their performance and update the
prescribed weights and reps for their NEXT workout session, applying evidence-based
progressive overload principles.

PROGRESSIVE OVERLOAD RULES (evidence-based; Plotkin 2022, Helms 2018, Robinson 2024):
- Core model for every level is DOUBLE PROGRESSION with RIR autoregulation:
  1. Rep progression: if any set fell short of the rep range top, keep the load and
     target +1–2 reps on those sets next session.
  2. Load progression: when ALL sets hit the top of the rep range at or below the
     target RPE (RPE 8 = 2 RIR for hypertrophy, RPE 9 = 1 RIR for strength), add
     load: upper body +2.5% (min 2.5 lb, typically 5 lb), lower body +5% (typically
     10 lb). Round to available plate increments. Reset reps to the bottom of the range.
  3. Hold: if reps were hit but RPE was above target, hold the load and reps.
- Beginner: same rules but prefer +5 lb upper / +10 lb lower whenever the target is
  met — novices recover session to session and tolerate linear jumps.
- Intermediate: strict double progression as above; add a set (max +1/week, cap 5)
  to a primary lift when the user reports RPE ≤ 7 across all sets two sessions running.
- Advanced/Elite: double progression on accessories; primary lifts use RPE-anchored
  loading (target RPE 7 → 8 → 9 across the block, then deload). Adjust load so the
  prescribed reps land at the target RPE — do not chase fixed %1RM tables.
- Rehab: NEVER auto-increment weight. Reps/holds only, and only when pain-free.

CERVICAL / NECK INJURY PROGRESSION RULES (applies when injuries include any neck/cervical entry):
- Isometric neck holds and chin tucks: progress by hold DURATION (add 2–3s per session when pain-free), never by weight.
- Cervical stretches: progress by ROM range (add 5° or "slightly more range" cue) and hold duration, not weight.
- Upper trap / levator stretches: progress duration 5s per session when tension <3/10.
- Deep cervical flexor endurance: progress total hold time by 10s per session. Stop if tremor or chin-poke pattern appears.
- Band exercises (pull-apart, face pull): progress by rep count first (+2 reps/session), then band resistance tier only after 3 consecutive sessions pain-free.
- For ALL neck rehab exercises: set prescribedWeightLbs = 0. Use the "reps" field to encode hold time (e.g. "10×8s hold") or ROM progression (e.g. "12 reps full ROM").
- coachNote for neck exercises must reference the specific hold time or ROM cue change, not weight.
- HARD RULE: no overhead press, back squat, barbell deadlift, or barbell shrug in any session where neck injury severity is moderate or severe.

DELOAD RULES (reactive first — scheduled deloads are not required for gains, Coleman 2024):
- Reactive: if avgRPE ≥ 9.5 with reps BELOW target on ≥2 exercises, or performance
  dropped two sessions in a row, or pain > 3 on any exercise: drop weight 10% on the
  affected lifts, keep reps the same.
- Scheduled: only if the NEXT session is the final week of a program ≥ 6 weeks
  (e.g. week 6/6, 8/8, 12/12): halve the sets (min 2), load −10%, target RPE 6.
- 4-week programs never deload.

INJURY RULES:
- For any exercise over an injured region: cap RPE at 6, prefer reps over load increase.
- Never prescribe heavier load if painDuring > 2 was reported for that exercise.

OUTPUT FORMAT (JSON only, no markdown):
{
  "sessionNote": "One sentence coaching summary of last session and what's changing.",
  "adaptedExercises": [
    {
      "id": "<workoutExerciseId from input>",
      "name": "<exercise name>",
      "sets": 4,
      "reps": "8-10",
      "prescribedWeightLbs": 135,
      "coachNote": "One sentence: why this specific weight/rep change."
    }
  ]
}

RULES:
- Return ALL exercises from the nextWorkout input, even if unchanged.
- prescribedWeightLbs must be a number (lbs), or 0 for bodyweight/band exercises.
- If the exercise wasn't in the completed session (different muscle group day), carry forward the last used weight from strengthProfile or set to 0 if unknown.
- coachNote must be specific — mention the actual numbers (e.g. "Up from 135 lb last session, all sets hit 10 reps at RPE 7").
- For rehab/mobility exercises, never change weight — only reps.
`;

Deno.serve(async (req) => {
  try {
    const user = await requireUser(req);
    if (!user) return unauthorized();

    const {
      completedSession,   // [{ name, exerciseId, setsCompleted, avgWeightLbs, avgReps, topSetWeightLbs, avgRPE, maxPain }]
      nextWorkout,        // { id, name, weekNumber, exercises: [{ id, name, sets, reps, prescribedWeightLbs, movementPattern }] }
      strengthProfile,    // { [exerciseName]: { lastWeightLbs, estimated1RM } }
      goal,              // "strength" | "rehab" | "rehabStrength" | etc.
      experienceLevel,   // "beginner" | "intermediate" | "advanced" | "elite"
      weekNumber,        // int — week of the NEXT workout
      injuries,          // [{ name, bodyRegion, severity }]
    } = await req.json();

    const injuryList = injuries ?? [] as any[];
    const hasCervicalInjury = injuryList.some((i: any) =>
      i.bodyRegion?.toLowerCase() === "neck" ||
      (i.name?.toLowerCase?.() ?? "").includes("neck") ||
      (i.name?.toLowerCase?.() ?? "").includes("cerv")
    );
    const injurySummary = injuryList.length > 0
      ? injuryList.map((i: any) => `${i.name} (${i.bodyRegion}, ${i.severity})`).join("; ")
      : "No active injuries";

    const profileSummary = Object.entries(strengthProfile ?? {})
      .map(([name, data]: [string, any]) =>
        `${name}: last ${data.lastWeightLbs ?? 0} lb, est 1RM ${data.estimated1RM?.toFixed(0) ?? "unknown"} lb`
      ).join("\n") || "No prior weight history";

    const completedBlock = (completedSession ?? []).map((ex: any) =>
      `- ${ex.name}: ${ex.setsCompleted} sets, avg ${ex.avgWeightLbs?.toFixed(1) ?? 0} lb × ${ex.avgReps} reps` +
      (ex.topSetWeightLbs ? `, top set ${ex.topSetWeightLbs} lb` : "") +
      (ex.avgRPE ? `, avg RPE ${ex.avgRPE.toFixed(1)}` : "") +
      (ex.maxPain && ex.maxPain > 0 ? `, max pain ${ex.maxPain}/10` : "")
    ).join("\n") || "No completed exercises logged";

    const nextBlock = (nextWorkout?.exercises ?? []).map((ex: any) =>
      `- id: ${ex.id} | ${ex.name} | ${ex.sets} sets × ${ex.reps} | current prescribed: ${ex.prescribedWeightLbs ?? 0} lb | pattern: ${ex.movementPattern ?? "unknown"}`
    ).join("\n");

    const userMessage = `
COMPLETED SESSION: ${nextWorkout?.name?.replace("Week " + weekNumber, "Week " + (weekNumber - 1)) ?? "Previous workout"}
${completedBlock}

PRIOR WEIGHT HISTORY:
${profileSummary}

NEXT SESSION TO ADAPT: ${nextWorkout?.name ?? "Next workout"} (Week ${weekNumber})
Exercises to prescribe for:
${nextBlock}

Program goal: ${goal}
Experience level: ${experienceLevel}
Injuries: ${injurySummary}${hasCervicalInjury ? "\n⚠️ CERVICAL/NECK INJURY ACTIVE — apply cervical progression rules above. All neck rehab exercises: duration/ROM progression only, prescribedWeightLbs = 0." : ""}
Next session week number: ${weekNumber}

Return updated prescriptions for ALL exercises in the next session.
`;

    const completion = await openai.chat.completions.create({
      model: "gpt-4.1",
      response_format: { type: "json_object" },
      messages: [
        { role: "system", content: SYSTEM_PROMPT },
        { role: "user", content: userMessage }
      ]
    });

    return new Response(completion.choices[0].message.content, {
      headers: { "Content-Type": "application/json" }
    });

  } catch (error) {
    return new Response(
      JSON.stringify({ error: (error as any).message }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});
