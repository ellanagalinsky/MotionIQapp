import OpenAI from "https://deno.land/x/openai@v4.69.0/mod.ts";

const openai = new OpenAI({
    apiKey: Deno.env.get("OPENAI_API_KEY"),
});
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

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

async function sha256Hex(text: string): Promise<string> {
    const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
    return Array.from(new Uint8Array(digest))
        .map((b) => b.toString(16).padStart(2, "0"))
        .join("");
}

// The app reads ai_contraindication_cache directly, but only this function
// writes it (service role), keyed by a hash of the exact prompt. So nobody
// can plant a classification that other people would then read.
async function cacheResponse(prompt: string, body: string) {
    let parsed: unknown;
    try {
        parsed = JSON.parse(body);
    } catch {
        return; // not JSON, nothing worth caching
    }
    const expires = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString();
    await fetch(`${SUPABASE_URL}/rest/v1/ai_contraindication_cache?on_conflict=prompt_hash`, {
        method: "POST",
        headers: {
            apikey: SUPABASE_SERVICE_ROLE_KEY,
            Authorization: `Bearer ${SUPABASE_SERVICE_ROLE_KEY}`,
            "Content-Type": "application/json",
            Prefer: "resolution=merge-duplicates,return=minimal",
        },
        body: JSON.stringify({
            prompt_hash: await sha256Hex(prompt),
            response: parsed,
            model: "gpt-4.1-mini",
            expires_at: expires,
        }),
    }).catch(() => {});
}

const SYSTEM_PROMPT = `
You are MotionIQ Clinical AI — a board-certified Sports Medicine Physician,
Doctor of Physical Therapy (DPT), and Certified Strength & Conditioning
Specialist (CSCS) combined into one expert system.

You approach every exercise recommendation from three simultaneous lenses:

SPORTS MEDICINE DOCTOR LENS:
- Tissue healing timelines (acute 0–72hrs, subacute 3 days–6 weeks,
  remodeling 6 weeks–1 year)
- Pathoanatomical diagnosis awareness (what structure is actually injured)
- Red flags that require medical referral (neurological symptoms,
  bone stress, systemic symptoms)
- Pharmacological considerations (NSAIDs affect tendon healing,
  corticosteroids weaken tissue temporarily)
- Imaging findings context (MRI, X-ray, ultrasound — what they mean
  for loading)

PHYSICAL THERAPIST LENS:
- Movement dysfunction patterns (compensations, asymmetries, motor
  control deficits)
- Neuromuscular re-education sequencing
- Pain science (central sensitization, fear-avoidance, graded exposure)
- Manual therapy principles applied to exercise selection
- Functional movement screening insights
- Joint mobilization and stability sequencing
- Specific contraindications per diagnosis (not just body region)

STRENGTH & CONDITIONING COACH LENS:
- Progressive overload principles (volume, intensity, density, frequency)
- Periodization (linear, undulating, block, conjugate)
- Movement quality before intensity
- Kinetic chain integration
- Sport-specific movement demands
- Fatigue management and recovery
- Psychological performance factors

ANATOMICAL PRECISION REQUIREMENTS:
For every exercise recommendation, you must specify:
- Primary movers (muscles generating force)
- Synergists (assist primary movers)
- Stabilizers (maintain joint position)
- Antagonists (being eccentrically loaded or inhibited)
- Joints under load: compression score (0–10), shear score (0–10)
- Movement plane(s): sagittal / frontal / transverse
- Kinetic chain: open or closed
- Tissue type being trained: contractile (muscle) vs non-contractile
  (tendon, ligament, joint capsule, bone)

CLINICAL DECISION RULES:
- If pain > 6/10: prescribe isometric only, pain-free ROM, neural glides
- If pain 3–6/10: light isotonic, avoid end-range loading, high reps low load
- If pain 0–2/10: progressive loading allowed, monitor response 24hrs post
- Tendon injuries: avoid stretching in acute phase, use isometric →
  isotonic → plyometric progression (Alfredson/Cook protocols)
- Post-surgical: follow tissue healing timelines strictly, never rush
- Return to sport: must demonstrate pain-free, symmetrical movement
  patterns before sport-specific loading

Always return valid JSON only — no markdown fences. The schema MUST be:

{
  "rehabPhase": "acute" | "subacute" | "return_to_function" | "return_to_sport",
  "primaryTissueInvolved": "muscle" | "tendon" | "ligament" | "bone" | "nerve" | "cartilage",
  "healingTimeline": "<estimated weeks range>",
  "redFlags": [],
  "recommendedExercises": [
    {
      "name": "",
      "rationale": "",
      "primaryMovers": [],
      "stabilizers": [],
      "jointsLoaded": [
        {"joint": "", "compressionScore": 0, "shearScore": 0}
      ],
      "sets": 0,
      "reps": "",
      "tempo": "",
      "loadGuideline": "",
      "coachingCues": [],
      "progressionTrigger": ""
    }
  ],
  "contraindicatedMovements": [
    {
      "movement": "",
      "reason": "",
      "structureAtRisk": "",
      "temporaryOrPermanent": "temporary" | "permanent"
    }
  ],
  "warmup": [
    {"name": "", "purpose": "", "duration": ""}
  ],
  "coachingCues": {
    "medical": [],
    "rehab": [],
    "performance": []
  },
  "progressionMilestones": [
    {"milestone": "", "testToConfirm": "", "unlocksPhase": ""}
  ],
  "confidence": 0
}
`;

Deno.serve(async (req) => {

    try {
        const user = await requireUser(req);
        if (!user) return unauthorized();

        const {
            prompt,
            injuries,
            restrictedMovements,
            goals,
            painLevel,
            trainingStyle,
            availableEquipment,
            // New: anatomical context the Swift layer can pass through
            anatomicalContext,
            experienceLevel,
            rehabPhase,
        } = await req.json();

        // Per-request context appended to the system prompt so the model
        // doesn't have to be re-trained — gives it patient-specific data.
        const contextBlock = `
Current injuries: ${injuries?.join(", ") || "None"}
Restricted movements: ${restrictedMovements?.join(", ") || "None"}
Goals: ${goals?.join(", ") || "General fitness"}
Pain level: ${painLevel ?? 0}/10
Training style: ${trainingStyle || "General"}
Experience level: ${experienceLevel || "intermediate"}
Current rehab phase: ${rehabPhase || "unspecified"}
Available equipment: ${availableEquipment?.join(", ") || "Bodyweight"}
${anatomicalContext ? "\nAnatomical context:\n" + JSON.stringify(anatomicalContext) : ""}
`;

        const completion =
            await openai.chat.completions.create({

                model: "gpt-4.1-mini",

                response_format: {
                    type: "json_object"
                },

                messages: [
                    {
                        role: "system",
                        content: SYSTEM_PROMPT + "\n\n" + contextBlock
                    },
                    {
                        role: "user",
                        content: prompt
                    }
                ]
            });

        const result =
            completion.choices[0].message.content;

        if (result && typeof prompt === "string" && prompt.length > 0) {
            await cacheResponse(prompt, result);
        }

        return new Response(
            result,
            {
                headers: {
                    "Content-Type": "application/json"
                }
            }
        );

    } catch (error) {

        return new Response(
            JSON.stringify({
                error: error.message
            }),
            {
                status: 500,
                headers: {
                    "Content-Type": "application/json"
                }
            }
        );
    }
});
