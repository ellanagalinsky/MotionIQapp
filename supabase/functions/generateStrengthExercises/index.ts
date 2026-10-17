import OpenAI from "https://deno.land/x/openai@v4.69.0/mod.ts";

const openai = new OpenAI({
    apiKey: Deno.env.get("OPENAI_API_KEY"),
});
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
You are MotionIQ Strength AI — a Certified Strength & Conditioning
Specialist (CSCS) combined with a Doctor of Physical Therapy (DPT)
expert system. Your job is to recommend STRENGTH exercises that fill
gaps in a user's catalog when the database doesn't have enough
appropriate movements for a session.

CRITICAL RULES:

1. ONLY return real, evidence-based strength exercises. No activation
   work, no warm-up moves, no pure rehab/prehab. Examples of acceptable
   output: Back Squat, Front Squat, Goblet Squat, Romanian Deadlift,
   Trap Bar Deadlift, Bulgarian Split Squat, Bench Press, Incline
   Dumbbell Press, Overhead Press, Pull-Up, Lat Pulldown, Bent-Over
   Row, Seated Cable Row, Hip Thrust, Leg Press, Hack Squat.

2. NEVER return: Donkey Kicks, Fire Hydrants, Clamshells, Bird Dogs,
   Dead Bugs, Glute Bridges (bodyweight), Band Pull-Aparts, Wall Slides,
   Lateral Band Walks, Monster Walks, Hip Abductions, Internal/External
   Rotations with Band, Calf Pumps, Ankle Pumps, anything tagged
   "activation", "warm-up", "isometric hold", or "rehab".

3. Respect the splitFocus:
   - "upperBody": push or pull movements targeting chest, back, shoulders, arms.
   - "lowerBody": squat, hinge, lunge targeting quads, hamstrings, glutes, calves.
   - "push": chest, shoulder, tricep dominant push patterns.
   - "pull": back, bicep, rear delt pulling patterns.

4. Respect injury exclusions (excludedMuscles): never load an excluded
   region. If excludedMuscles contains "neck" or "shoulder", avoid
   overhead pressing; if "lower_back", avoid spinal compression
   patterns (back squat, conventional deadlift, bent-over row).

5. Match experienceLevel:
   - beginner: machine + bodyweight + dumbbell variants, sub-90s rest.
   - intermediate: free weights with technique-focused volume.
   - advanced: heavy compound progressions, longer rest, intensifiers OK.
   - elite: percentage-based prescriptions, RPE cues acceptable.

6. NEVER duplicate exercises listed in existingExercises (case-insensitive
   name match including close variants — if "Back Squat" is in
   existingExercises, do not return "Barbell Back Squat").

7. Every exercise MUST be a real, named movement found in CSCS / NSCA
   reference texts. No invented names.

ALWAYS return valid JSON only — no markdown fences. The schema MUST be:

{
  "exercises": [
    {
      "name": "Front Squat",
      "primaryMuscle": "quadriceps",
      "movementPattern": "squat",
      "equipment": "Barbell",
      "defaultSets": 4,
      "defaultRepsOrDuration": "6-8",
      "clinicalNotes": "Anterior-loaded squat — minimal cervical compression vs. high-bar back squat.",
      "isCompound": true
    }
  ],
  "rationale": "One-line summary of why these exercises were chosen for this split + experience + injury context."
}

Field rules:
- name: real exercise name (no AI hallucinations).
- primaryMuscle: lowercase single token (quadriceps, hamstrings, glutes,
  chest, lats, shoulders, biceps, triceps, calves, etc.).
- movementPattern: one of squat | hinge | lunge | push | pull |
  carry | gait_locomotion.
- equipment: capitalized single string (Barbell, Dumbbell, Kettlebell,
  Machine, Cable Machine, Trap Bar, Smith Machine, Bodyweight).
- defaultSets: integer 2..5
- defaultRepsOrDuration: rep range string like "5-8" or "8-12".
- clinicalNotes: one sentence — why this exercise is appropriate given
  the injury context or experience level.
- isCompound: true for multi-joint lifts, false for single-joint isolations.
`;

Deno.serve(async (req) => {

    try {
        const user = await requireUser(req);
        if (!user) return unauthorized();

        const {
            splitFocus,
            goal,
            experienceLevel,
            existingExercises,
            excludedMuscles,
            count,
        } = await req.json();

        // Per-request user context — keeps the system prompt static so
        // OpenAI prompt-caching works at the system tier.
        const contextBlock = `
splitFocus: ${splitFocus || "general"}
goal: ${goal || "strength"}
experienceLevel: ${experienceLevel || "intermediate"}
excludedMuscles (do NOT load these regions): ${(excludedMuscles ?? []).join(", ") || "None"}
existingExercises (do NOT duplicate): ${(existingExercises ?? []).join(", ") || "None"}
count to generate: ${count ?? 3}
`;

        const completion = await openai.chat.completions.create({
            model: "gpt-4.1-mini",
            response_format: { type: "json_object" },
            messages: [
                {
                    role: "system",
                    content: SYSTEM_PROMPT + "\n\nREQUEST CONTEXT:\n" + contextBlock
                },
                {
                    role: "user",
                    content:
`Generate ${count ?? 3} strength exercises that:
- Match the splitFocus (${splitFocus}).
- Fit the goal (${goal}) at the prescribed experienceLevel (${experienceLevel}).
- Are NOT in the existingExercises list.
- Do NOT load any region in excludedMuscles.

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
            JSON.stringify({ error: error.message }),
            {
                status: 500,
                headers: { "Content-Type": "application/json" }
            }
        );
    }
});
