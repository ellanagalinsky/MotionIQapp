-- ============================================================
-- CONTRAINDICATION SEEDING MIGRATION
-- MotionIQ — expands coverage from ~179 exercises to all 1,000
-- ============================================================
-- Run in Supabase SQL Editor (Dashboard → SQL Editor)
-- Safe to run multiple times — all INSERTs use WHERE NOT EXISTS
-- ci_id format: 'CIGEN_' + md5(exercise_id || injury_id) — deterministic, no conflicts
--
-- STEP 0: Verify current state before running
-- SELECT COUNT(DISTINCT exercise_id) AS covered_exercises,
--        COUNT(*) AS total_rows
-- FROM contraindications;
-- Expected before: ~179 exercises, ~6188 rows
-- Expected after:  ~1000 exercises, ~15000+ rows
-- ============================================================


-- ============================================================
-- PART 1: DATA QUALITY FIXES (run first)
-- ============================================================

-- Fix 1A: Normalize body_region in clinical_contraindications
-- Injuries table uses "knee", clinical_contraindications uses "kneeLeft" → mismatch
UPDATE clinical_contraindications
SET body_region = regexp_replace(body_region, '(Left|Right|left|right)$', '')
WHERE body_region ~ '(Left|Right|left|right)$';

-- Fix 1B: Set is_rehab/is_prehab = false where NULL on strength exercises
-- Prevents strength exercises from being silently excluded from strength days
UPDATE exercises
SET
  is_rehab  = COALESCE(is_rehab, false),
  is_prehab = COALESCE(is_prehab, false)
WHERE movement_pattern IN (
  'push','pull','squat','hinge','lunge',
  'carry','gait_locomotion','rotation','anti_rotation'
);

-- Fix 1C: Normalize primary_muscle values to match MuscleGroup rawValues
UPDATE exercises SET primary_muscle = 'chest'        WHERE primary_muscle ILIKE ANY(ARRAY['pec%','pectoral%','chest major']);
UPDATE exercises SET primary_muscle = 'quadriceps'   WHERE primary_muscle ILIKE ANY(ARRAY['quad%','quads']);
UPDATE exercises SET primary_muscle = 'hamstrings'   WHERE primary_muscle ILIKE ANY(ARRAY['hamstring','hams','ham%']);
UPDATE exercises SET primary_muscle = 'glutes'       WHERE primary_muscle ILIKE ANY(ARRAY['glute','gluteus%','glut%']);
UPDATE exercises SET primary_muscle = 'lats'         WHERE primary_muscle ILIKE ANY(ARRAY['lat','latissimus%','lats']);
UPDATE exercises SET primary_muscle = 'upper_back'   WHERE primary_muscle ILIKE ANY(ARRAY['upper back','mid back','middle back','rhomboid%']);
UPDATE exercises SET primary_muscle = 'shoulders'    WHERE primary_muscle ILIKE ANY(ARRAY['delt%','deltoid%','shoulder']);
UPDATE exercises SET primary_muscle = 'lower_back'   WHERE primary_muscle ILIKE ANY(ARRAY['lower back','erector%','spinal erector%']);
UPDATE exercises SET primary_muscle = 'hip_flexors'  WHERE primary_muscle ILIKE ANY(ARRAY['hip flexor%','psoas','iliopsoas']);
UPDATE exercises SET primary_muscle = 'rotator_cuff' WHERE primary_muscle ILIKE ANY(ARRAY['rotator cuff','rotator%','rc']);
UPDATE exercises SET primary_muscle = 'calves'       WHERE primary_muscle ILIKE ANY(ARRAY['calf','gastrocnemius','soleus']);

-- Fix 1D: Normalize anti-rotation pattern inconsistency
UPDATE exercises SET movement_pattern = 'anti_rotation' WHERE movement_pattern = 'anti-rotation';


-- ============================================================
-- PART 2: ADD NEW COLUMNS
-- ============================================================

-- split_focus: direct split routing (avoids movement_pattern → category derivation)
ALTER TABLE exercises
ADD COLUMN IF NOT EXISTS split_focus text
CHECK (split_focus IN ('push','pull','upper','lower','core','full','rehab','mobility','cardio'));

UPDATE exercises SET split_focus = CASE
  WHEN movement_pattern = 'push'                                                  THEN 'push'
  WHEN movement_pattern = 'pull'                                                  THEN 'pull'
  WHEN movement_pattern IN ('squat','hinge','lunge','gait_locomotion')            THEN 'lower'
  WHEN movement_pattern IN ('rotation','anti_rotation','isometric_stability','carry') THEN 'core'
  WHEN movement_pattern = 'mobility' OR is_prehab = true                          THEN 'mobility'
  WHEN movement_pattern = 'rehab'    OR is_rehab  = true                          THEN 'rehab'
  ELSE 'full'
END
WHERE split_focus IS NULL;

-- secondary_muscles: pipe-delimited, matches MuscleGroup rawValues
ALTER TABLE exercises ADD COLUMN IF NOT EXISTS secondary_muscles text;

UPDATE exercises SET secondary_muscles = 'triceps|shoulders'     WHERE movement_pattern = 'push' AND primary_muscle = 'chest';
UPDATE exercises SET secondary_muscles = 'shoulders|triceps'     WHERE movement_pattern = 'push' AND primary_muscle = 'shoulders';
UPDATE exercises SET secondary_muscles = 'biceps|traps'          WHERE movement_pattern = 'pull' AND primary_muscle = 'lats';
UPDATE exercises SET secondary_muscles = 'biceps|lats'           WHERE movement_pattern = 'pull' AND primary_muscle = 'upper_back';
UPDATE exercises SET secondary_muscles = 'hamstrings|lower_back' WHERE movement_pattern = 'hinge';
UPDATE exercises SET secondary_muscles = 'glutes|hamstrings'     WHERE movement_pattern = 'squat';
UPDATE exercises SET secondary_muscles = 'glutes|hip_flexors'    WHERE movement_pattern = 'lunge';
UPDATE exercises SET secondary_muscles = 'core|lower_back'       WHERE movement_pattern = 'carry';
UPDATE exercises SET secondary_muscles = 'calves|glutes'         WHERE movement_pattern = 'gait_locomotion';
UPDATE exercises SET secondary_muscles = 'core|obliques'         WHERE movement_pattern = 'rotation';
UPDATE exercises SET secondary_muscles = 'core|glutes'           WHERE movement_pattern IN ('anti_rotation','isometric_stability');

-- fatigue_index: CNS demand 1–5 (used to prevent back-to-back high-demand days)
ALTER TABLE exercises ADD COLUMN IF NOT EXISTS fatigue_index int CHECK (fatigue_index BETWEEN 1 AND 5);

UPDATE exercises SET fatigue_index = 5
WHERE movement_pattern IN ('squat','hinge') AND equipment IN ('barbell','trap_bar');

UPDATE exercises SET fatigue_index = 4
WHERE fatigue_index IS NULL AND movement_pattern IN ('push','pull') AND equipment = 'barbell';

UPDATE exercises SET fatigue_index = 3
WHERE fatigue_index IS NULL AND movement_pattern IN ('push','pull','squat','hinge','lunge')
  AND equipment IN ('dumbbell','kettlebell','cable_machine');

UPDATE exercises SET fatigue_index = 2
WHERE fatigue_index IS NULL AND movement_pattern IN ('rotation','anti_rotation','carry','gait_locomotion');

UPDATE exercises SET fatigue_index = 1
WHERE fatigue_index IS NULL AND (is_rehab = true OR is_prehab = true OR movement_pattern IN ('mobility','isometric_stability'));

UPDATE exercises SET fatigue_index = 2 WHERE fatigue_index IS NULL;

-- max_weekly_frequency: how often an exercise can appear per week
ALTER TABLE exercises ADD COLUMN IF NOT EXISTS max_weekly_frequency int DEFAULT 2;

UPDATE exercises SET max_weekly_frequency = 3 WHERE movement_pattern IN ('mobility','isometric_stability') OR is_prehab = true;
UPDATE exercises SET max_weekly_frequency = 1 WHERE fatigue_index = 5;
UPDATE exercises SET max_weekly_frequency = 2 WHERE fatigue_index IN (3,4) AND max_weekly_frequency != 1;


-- ============================================================
-- PART 3: NEW TABLES
-- ============================================================

-- Muscle recovery windows — minimum rest between sessions targeting same muscle
CREATE TABLE IF NOT EXISTS muscle_recovery_windows (
  muscle                  text PRIMARY KEY,
  min_recovery_hours      int  NOT NULL,
  optimal_frequency_per_week int NOT NULL DEFAULT 2,
  notes                   text
);

INSERT INTO muscle_recovery_windows (muscle, min_recovery_hours, optimal_frequency_per_week, notes) VALUES
  ('quadriceps',  72, 2, 'High volume needs 72h; maintenance OK at 48h'),
  ('hamstrings',  72, 2, 'Eccentric-dominant — needs full recovery'),
  ('glutes',      72, 2, 'Large muscle; tolerate 2x/week well'),
  ('chest',       48, 2, 'Recover within 48h for intermediate+'),
  ('lats',        48, 2, 'High endurance fiber mix — recover fast'),
  ('upper_back',  48, 3, 'Postural muscles; can train more frequently'),
  ('shoulders',   48, 2, 'Rotator cuff needs full 48h minimum'),
  ('biceps',      36, 3, 'Small muscle — recovers in 36h'),
  ('triceps',     36, 3, 'Small muscle — recovers in 36h'),
  ('core',        24, 4, 'Primarily stabilizer; tolerate daily work'),
  ('obliques',    24, 4, 'Stabilizer — recover within 24h'),
  ('lower_back',  96, 1, 'Slow-twitch dominant but injury-prone — limit frequency'),
  ('hip_flexors', 48, 3, 'Often undertrained; tolerate moderate frequency'),
  ('calves',      24, 4, 'High endurance — tolerate daily training'),
  ('adductors',   48, 2, 'Often undertrained; similar to glutes'),
  ('abductors',   48, 2, 'Often undertrained; similar to glutes'),
  ('traps',       48, 2, 'Slow-twitch dominant; tolerate moderate frequency'),
  ('rotator_cuff',72, 2, 'Injury-prone stabilizer — conservative frequency'),
  ('neck',        96, 1, 'Extremely conservative — only in rehab context'),
  ('forearms',    24, 4, 'High endurance — tolerate daily work')
ON CONFLICT (muscle) DO NOTHING;


-- ============================================================
-- PART 4: CONTRAINDICATION SEEDING
-- ============================================================
-- Clinical rules by movement_pattern × body_region
-- Severity: 1 = deprioritize  2 = remove + substitute  3 = hard block
-- ci_id = 'CIGEN_' || md5(exercise_id || '_' || injury_id) — unique per pair, deterministic
--
-- body_region values in Injuries table (run to confirm yours):
--   SELECT DISTINCT body_region FROM "Injuries" ORDER BY body_region;
--
-- Expected values: cervical, spine, lumbar, knee, shoulder, hip, ankle, elbow, wrist, foot
-- ============================================================


-- ── HINGE (deadlifts, RDLs, good mornings, hip hinges) ──────────────────
-- Severity 3 for spine/lumbar: hip hinge under load = direct spinal flexion
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 3,
  'Hip hinge pattern requires lumbar flexion under load — direct axial and shear stress for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'hinge'
  AND i.body_region IN ('spine','lumbar')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for hip: large ROM through hip joint under external load
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Hip hinge loads hip joint through full ROM — reduce depth and load for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'hinge'
  AND i.body_region = 'hip'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for cervical: setup position and bracing creates axial cervical load
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Deadlift/hinge bracing creates axial cervical compression — modify with trap bar or limit load for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'hinge'
  AND i.body_region = 'cervical'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for knee: hinge involves some knee flexion (mild deceleration demand)
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Hinge involves mild knee flexion and eccentric loading — monitor pain and reduce ROM if needed for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'hinge'
  AND i.body_region = 'knee'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── SQUAT (back squat, front squat, goblet, box squat, leg press, hack) ──
-- Severity 3 for knee: direct high-load knee flexion
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 3,
  'Deep knee flexion under load directly stresses the knee joint — use leg press or box squat modification for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'squat'
  AND i.body_region = 'knee'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for spine/lumbar: axial compression through spine
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Squat creates high axial spinal compression — substitute goblet squat or leg press to reduce spinal load for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'squat'
  AND i.body_region IN ('spine','lumbar')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for hip: hip flexion under load — labrum/FAI risk
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Deep squat creates hip impingement risk — limit depth and avoid valgus collapse for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'squat'
  AND i.body_region = 'hip'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for ankle: dorsiflexion demand; stiff ankle creates compensatory knee valgus
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Squat requires full ankle dorsiflexion — use heel elevation or box squat for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'squat'
  AND i.body_region IN ('ankle','foot')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── PUSH — OVERHEAD (primary_muscle = 'shoulders') ──────────────────────
-- Severity 3 for shoulder: overhead position maximal shoulder impingement risk
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 3,
  'Overhead press places shoulder in maximal impingement position — substitute lateral raise or cable Y for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'push'
  AND e.primary_muscle = 'shoulders'
  AND i.body_region = 'shoulder'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 3 for cervical: axial compression from bar placement or bracing during OHP
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 3,
  'Overhead press creates direct cervical axial compression — fully contraindicated during cervical rehab for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'push'
  AND e.primary_muscle = 'shoulders'
  AND i.body_region = 'cervical'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for elbow: tricep extension component of overhead press
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Overhead press extension phase loads elbow — use lighter load and avoid lockout for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'push'
  AND e.primary_muscle = 'shoulders'
  AND i.body_region = 'elbow'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── PUSH — HORIZONTAL (primary_muscle = 'chest': bench, push-up, dip) ───
-- Severity 2 for shoulder: horizontal press stresses anterior capsule and rotator cuff
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Horizontal press stresses the anterior shoulder capsule and rotator cuff — substitute dumbbell variation or cable fly for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'push'
  AND e.primary_muscle = 'chest'
  AND i.body_region = 'shoulder'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for cervical: cervical bracing during heavy bench press
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Heavy bench requires cervical isometric bracing — keep loads moderate and use neutral neck position for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'push'
  AND e.primary_muscle = 'chest'
  AND i.body_region = 'cervical'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for elbow: tricep extension under load (dips especially)
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Push pattern loads elbow extension under load — avoid dips; substitute machine press for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'push'
  AND e.primary_muscle = 'chest'
  AND i.body_region = 'elbow'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── PULL (rows, pulldowns, pull-ups, face pulls) ──────────────────────
-- Severity 2 for shoulder: pull requires full glenohumeral ROM and rotator cuff loading
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Pull patterns require full shoulder ROM and rotator cuff stabilization — substitute cable row or band pull-apart for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'pull'
  AND i.body_region = 'shoulder'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for cervical: row/pulldown requires cervical bracing and retraction
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Rowing and pulldown require cervical retraction under load — keep loads low and prioritize scapular retraction for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'pull'
  AND i.body_region = 'cervical'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for elbow: supination/pronation during curls and rows
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Pull pattern loads elbow flexion — avoid heavy curls and rows; substitute TRX or cable face pull for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'pull'
  AND i.body_region = 'elbow'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for wrist: grip and pronation/supination during pulling
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Pull exercises require wrist grip and forearm rotation — use straps and neutral grip to reduce wrist stress for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'pull'
  AND i.body_region = 'wrist'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── LUNGE (forward, reverse, walking, split squat, Bulgarian) ────────
-- Severity 2 for knee: single-leg knee flexion under bodyweight/load
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Lunge creates single-leg knee flexion with valgus risk — substitute step-up or reverse lunge on unaffected leg for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'lunge'
  AND i.body_region = 'knee'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for hip: hip flexor stretch under load in lunge position
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Lunge stretches the hip flexor complex under load — use shortened stride and elevate front foot for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'lunge'
  AND i.body_region = 'hip'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for ankle: balance demand during single-leg stance
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Lunge requires single-leg balance and ankle stability — use TRX or wall support for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'lunge'
  AND i.body_region IN ('ankle','foot')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── ROTATION (cable rotation, woodchop, medicine ball throws) ─────────
-- Severity 3 for spine/lumbar: rotational spinal stress — highest-risk pattern
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 3,
  'Rotational patterns create high torsional spinal stress — hard contraindicated for ' || i.injury_name || '; progress to anti-rotation first'
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'rotation'
  AND i.body_region IN ('spine','lumbar','cervical')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for shoulder: rotator cuff and labrum stress during rotation
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Rotational exercises stress the rotator cuff and shoulder labrum — use low-load cable at waist height for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'rotation'
  AND i.body_region = 'shoulder'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for hip: rotation from the hip requires adequate hip mobility
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Rotational exercises require hip rotation ROM — limit range and use seated variation for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'rotation'
  AND i.body_region = 'hip'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── CARRY (farmer's carry, suitcase, yoke, waiter's walk) ────────────
-- Severity 3 for spine/cervical: sustained axial compression through entire carry
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 3,
  'Loaded carry creates sustained axial spinal and cervical compression — substitute sled push or unloaded walking for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'carry'
  AND i.body_region IN ('spine','lumbar','cervical')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for shoulder: grip and shoulder girdle isometric load during carry
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Farmer carry requires sustained shoulder depression and grip — substitute suitcase carry on unaffected side for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'carry'
  AND i.body_region = 'shoulder'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for knee/hip: loaded walking demands
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Loaded carry adds compressive force through hip and knee during gait — reduce load and distance for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'carry'
  AND i.body_region IN ('knee','hip')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── GAIT / LOCOMOTION (running, sprinting, sled, agility) ─────────────
-- Severity 3 for ankle/foot: direct impact loading through foot and ankle
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 3,
  'Running and locomotion create repetitive impact through the ankle and foot — substitute cycling or pool running for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'gait_locomotion'
  AND i.body_region IN ('ankle','foot')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for knee: repetitive flexion-extension impact
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Running creates repetitive knee impact and ITB stress — substitute cycling, swimming, or walking for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'gait_locomotion'
  AND i.body_region = 'knee'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 2 for hip: hip flexion-extension speed and impact
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 2,
  'Running creates repetitive hip flexor load and impact — substitute cycling or aqua jogging for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'gait_locomotion'
  AND i.body_region = 'hip'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for spine: rotational forces from running gait
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Running gait creates mild lumbar rotation — limit to brisk walking during acute/subacute phases for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'gait_locomotion'
  AND i.body_region IN ('spine','lumbar')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── ANTI-ROTATION (Pallof press, cable chop holds, dead bug) ──────────
-- Generally the safest pattern — only block in acute phases
-- Severity 1 for spine/lumbar: requires bracing in acute phase
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Anti-rotation requires spinal bracing — safe in subacute and beyond but deprioritize in acute phases for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'anti_rotation'
  AND i.body_region IN ('spine','lumbar')
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for shoulder: arm extension during Pallof press
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Anti-rotation presses require anterior shoulder stability — use short lever arm and low load for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'anti_rotation'
  AND i.body_region = 'shoulder'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ── ISOMETRIC STABILITY (plank, wall sit, hollow body, dead hang) ─────
-- Severity 1 for cervical: neck loading in plank/prone positions
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Plank positions require cervical neutral — avoid if active cervical pain; use incline plank variation for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'isometric_stability'
  AND i.body_region = 'cervical'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);

-- Severity 1 for shoulder: overhead isometric (dead hang, wall handstand)
INSERT INTO contraindications (ci_id, exercise_id, injury_id, severity, clinical_reasoning)
SELECT
  'CIGEN_' || md5(e.exercise_id || '_' || i.injury_id),
  e.exercise_id, i.injury_id, 1,
  'Some isometric positions (dead hang, overhead hold) require shoulder end-range — substitute floor plank for ' || i.injury_name
FROM exercises e CROSS JOIN "Injuries" i
WHERE e.movement_pattern = 'isometric_stability'
  AND i.body_region = 'shoulder'
  AND NOT EXISTS (SELECT 1 FROM contraindications c WHERE c.exercise_id = e.exercise_id AND c.injury_id = i.injury_id);


-- ============================================================
-- PART 5: VERIFY RESULTS
-- ============================================================

-- Run these after the migration to confirm coverage
SELECT
  COUNT(DISTINCT exercise_id) AS exercises_covered,
  COUNT(*) AS total_ci_rows
FROM contraindications;
-- Expected: ~1000 exercises, 15000–25000 rows

-- See coverage by movement pattern
SELECT
  e.movement_pattern,
  COUNT(DISTINCT e.exercise_id) AS total_exercises,
  COUNT(DISTINCT c.exercise_id) AS exercises_with_ci,
  COUNT(*) AS ci_rows
FROM exercises e
LEFT JOIN contraindications c ON e.exercise_id = c.exercise_id
GROUP BY e.movement_pattern
ORDER BY e.movement_pattern;

-- Confirm body_region fix worked
SELECT DISTINCT body_region FROM clinical_contraindications ORDER BY body_region;
-- Should show: cervical, spine, knee, shoulder, hip etc. (no "kneeLeft" etc.)

-- Any exercises still with NULL movement_pattern (can't be covered)
SELECT exercise_id, name, primary_muscle, exercise_type
FROM exercises WHERE movement_pattern IS NULL;
