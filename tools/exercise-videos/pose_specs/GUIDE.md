# Pose spec writing guide

Each exercise gets one JSON object keyed by exercise_id. See `tier1_a.json` for 12 finished examples; match their depth and tone.

```json
"EX0000": {
  "camera": "side" | "front" | "three_quarter",
  "equipment": "What equipment is present and exactly where it sits on/near the body.",
  "start_pose": "First frame of the clip.",
  "mid_pose": "Halfway between start and end.",
  "end_pose": "Last frame of the clip: the far end of the range of motion.",
  "motion": "How the body moves from start to end and back; tempo; what stays still.",
  "avoid": "comma-separated list of wrong things that must not appear",
  "checks": { "start": [...], "mid": [...], "end": [...], "always": [...] },
  "planted": "optional: what stays exactly where it is between start and end, e.g. the right foot; the left foot steps back"
}
```

## Rules
1. These feed an IMAGE model and a VISION auditor. Describe visible geometry (joint angles, what touches what, where equipment is), not coaching feelings. "Back flat in one straight line from hips to head", not "neutral spine" or "brace the core".
2. start_pose = where a rep begins; end_pose = the opposite end of the range. The clip runs start -> end. Conventions, so similar exercises run the same way: squats, lunges and hinges from a stand start standing and end at the bottom; lifts from the floor, blocks or pins start there and end standing; bench and floor presses start at lockout and end at the chest; every overhead press starts at the shoulders and ends at lockout; rows, pull-ups and pulldowns start with straight arms; hip thrusts and back extensions start low and end in the straight line.
3. Camera: side for squats, hinges, deadlifts, rows, lunges, hip thrusts, push-up types (shows spine and bar path). front for movements whose key cue is left-right symmetry or knee tracking (lateral lunge, sumo stance, pull-ups can be three_quarter). three_quarter for bench/incline/overhead presses and machines.
4. Unilateral exercises: state which limb works. Default: RIGHT limb is the working side, and say where the other limb is.
5. Name every piece of equipment and its height/position (box height, bench angle in degrees, cable pulley height, handle type, grip direction in terms of where palms face).
6. checks: each is a single yes/no statement that is clearly judgeable from ONE still image. 2-4 per phase plus 2-4 in "always" (things true in every frame: equipment placement, grip, flat back).
   - Must be robust to occlusion in a side view: write "Every visible arm is straight" not "Both arms are straight".
   - Must not demand things a still cannot show (speed, breathing, muscle tension, pauses).
   - Include the identity-defining detail of the exercise variant (e.g. box present and hips touching it; palms facing each other for neutral grip; bar in the crook of the elbows for Zercher; rear foot elevated on a bench for Bulgarian split squat).
7. Pause/tempo variants share geometry with the base lift; say in `motion` that the athlete holds the end position motionless for two seconds.
8. Plain text only, no markdown inside strings. Sentences, not fragments. Metric units.
9. Technique must be standard, conservative, textbook form as taught by NSCA/ACSM-style references. If an exercise name is ambiguous, pick the most common interpretation and say so in a top-level "_notes" key inside that exercise's object.

10. PHYSICAL CONSISTENCY: before finishing each spec, confirm the scene is physically possible. If equipment must touch two things at once (a bar on the shoulders AND on rack safety bars; hips on a box AND feet on the floor), state the shared height explicitly. A real failure: safety bars were specified at thigh height for an Anderson squat, so the image put the bar at the waist instead of on the shoulders.
11. EQUIPMENT CHECKS USE BODY LANDMARKS: every spec needs an "always" check naming the body landmark the equipment is level with and the body part it touches, plus what it must NOT be (e.g. "The barbell is level with the shoulders and in contact with the upper trapezius, not at waist or hip height"). Add a check that hands grip the implement itself.

12. THE EQUIPMENT TEXT IS SENT WITH BOTH KEYFRAMES. It must be true at the start AND at the end, so describe what the equipment is and where fixed items stand, and leave where a moving implement is at each moment to start_pose and end_pose.
13. THE END FRAME IS AN EDIT OF THE START FRAME. Camera, fixed equipment and whatever stays planted must be identical in both, and the pair is audited for it. Say in `motion` which body parts stay planted (usually both feet; the hands on a fixed bar; the upper back on the bench) and make sure start_pose and end_pose agree on where they are.
15. HOW THE PROMPTS ARE BUILT (generate_videos.py). Every still and video prompt follows PROMPT_TEMPLATE.md: ROLE, SHOT (from `camera`), EQUIPMENT (from `equipment`), PLANTED (from `planted`, or every contact point at the start), then the poses. The start still gets `start_pose`; the end still is an edit of the start still and gets `end_pose`; the video prompt gets `start_pose` at 0 s, `mid_pose` at 2.5 s, `end_pose` at 5 s, `motion` as PATH, and `avoid` inside MUST NOT SHOW. Kling accepts 2500 characters: when the three poses do not fit, the start and end pose lines are replaced by references to the two stills, which Kling already has. So keep `equipment`, `motion` and `avoid` tight, and write `mid_pose` carefully: it is the only position the video model gets in words. `python3 generate_videos.py --show-prompt EX0001` prints the result.
14. HOW STRICT A CHECK IS. Checks that mention equipment, grip, hands or contact fail on a single failing vote; posture checks are decided by majority. Start a check with "!" to force the strict rule (for a posture point that defines the exercise, such as squat depth in a pause squat) or with "~" to force the tolerant one.

Output: one valid JSON file containing every assigned exercise_id. Validate with `python3 -c "import json;json.load(open('FILE'))"`.
