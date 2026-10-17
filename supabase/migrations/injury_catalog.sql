-- ============================================================
-- INJURY CATALOG MIGRATION
-- MotionIQ — clinical reference table for all supported injuries
-- Links to Injuries (user rows) and drives contraindication logic
-- ============================================================


-- ============================================================
-- PART 1: INJURY CATALOG TABLE
-- ============================================================

CREATE TABLE IF NOT EXISTS injury_catalog (
  catalog_id              text PRIMARY KEY,   -- e.g. 'CERV_C1', 'KNEE_ACL', 'LUMB_L4'
  body_region             text NOT NULL,       -- matches Injuries.body_region
  sub_region              text,                -- spinal level or anatomical sub-site
  injury_name             text NOT NULL,
  injury_type             text NOT NULL,       -- disc | nerve | fracture | sprain | strain | impingement | instability | tension | stress_fracture | contusion | tear
  display_name            text NOT NULL,       -- user-facing name shown in app
  symptoms_local          text,                -- pain at injury site
  symptoms_referred       text,                -- radiculopathy / referred patterns
  dermatome_regions       text[],              -- body regions where numbness/tingling appears
  red_flags               text,                -- when to send user to physician
  default_rehab_phase     text NOT NULL        -- starting phase: acute | subacute | return_to_function | return_to_sport
    CHECK (default_rehab_phase IN ('acute','subacute','return_to_function','return_to_sport')),
  default_severity        int NOT NULL DEFAULT 2  -- 1=deprioritize, 2=substitute, 3=block
    CHECK (default_severity BETWEEN 1 AND 3),
  is_spinal               boolean NOT NULL DEFAULT false,
  is_neurological         boolean NOT NULL DEFAULT false,  -- has radiculopathy component
  requires_physician      boolean NOT NULL DEFAULT false,  -- must see doctor before exercise
  safe_movement_patterns  text[],              -- explicitly safe patterns for this injury
  blocked_movement_patterns text[]             -- explicitly blocked regardless of phase
);


-- ============================================================
-- PART 2: SEED — CERVICAL SPINE
-- ============================================================

INSERT INTO injury_catalog VALUES
('CERV_C1C2', 'cervical', 'C1-C2', 'Atlantoaxial Instability / Upper Cervical Injury',
 'instability', 'C1-C2 Cervical Injury',
 'Base of skull pain, upper neck stiffness, headaches',
 'Dizziness, visual disturbance, balance problems',
 ARRAY['occiput','upper_cervical'],
 'Instability at C1-C2 can be life-threatening with flexion. Physician clearance required before any exercise.',
 'acute', 3, true, true, true,
 ARRAY['isometric_stability','mobility'],
 ARRAY['hinge','squat','carry','rotation','gait_locomotion']),

('CERV_C3C4', 'cervical', 'C3-C4', 'Mid-Cervical Disc / Facet Injury',
 'disc', 'C3-C4 Neck Injury',
 'Mid-neck pain, stiffness, headache at base of skull',
 'Upper trapezius ache, levator scapulae referral, no hand symptoms',
 ARRAY['upper_trap','cervical'],
 'If dizziness or drop attacks occur, stop exercise and refer to physician.',
 'subacute', 2, true, false, false,
 ARRAY['isometric_stability','mobility','pull','push'],
 ARRAY['carry','rotation','overhead_press']),

('CERV_C5', 'cervical', 'C5', 'C5 Nerve Root Compression',
 'nerve', 'C5 Cervical Radiculopathy',
 'Lateral neck pain, anterior shoulder pain',
 'Deltoid weakness, lateral upper arm numbness/tingling',
 ARRAY['deltoid','lateral_arm'],
 'Progressive weakness in deltoid or inability to raise arm — refer to physician.',
 'subacute', 2, true, true, false,
 ARRAY['isometric_stability','mobility'],
 ARRAY['carry','overhead_press','hinge']),

('CERV_C6', 'cervical', 'C6', 'C6 Nerve Root Compression',
 'nerve', 'C6 Cervical Radiculopathy',
 'Neck pain radiating to lateral forearm',
 'Thumb and index finger numbness, bicep weakness',
 ARRAY['lateral_forearm','thumb','index_finger'],
 'Bicep weakness or reflex loss — refer to physician.',
 'subacute', 2, true, true, false,
 ARRAY['isometric_stability','mobility','lower_body'],
 ARRAY['carry','overhead_press','push','pull']),

('CERV_C7', 'cervical', 'C7', 'C7 Nerve Root Compression (Most Common)',
 'nerve', 'C7 Cervical Radiculopathy',
 'Posterior neck to posterior arm and forearm',
 'Middle finger numbness, tricep weakness, reduced tricep reflex',
 ARRAY['posterior_arm','middle_finger'],
 'Tricep weakness or reflex loss — refer to physician.',
 'subacute', 2, true, true, false,
 ARRAY['isometric_stability','mobility','lower_body'],
 ARRAY['carry','overhead_press','push','pull','hinge']),

('CERV_C8', 'cervical', 'C8', 'C8 Nerve Root Compression',
 'nerve', 'C8 Cervical Radiculopathy',
 'Lower neck, medial forearm pain',
 'Ring and pinky finger numbness, grip weakness, intrinsic hand weakness',
 ARRAY['medial_forearm','ring_finger','pinky'],
 'Grip weakness or hand atrophy — refer to physician.',
 'subacute', 2, true, true, false,
 ARRAY['isometric_stability','mobility','lower_body'],
 ARRAY['carry','hinge','pull','push'])

ON CONFLICT (catalog_id) DO NOTHING;


-- ============================================================
-- PART 3: SEED — THORACIC SPINE
-- ============================================================

INSERT INTO injury_catalog VALUES
('THOR_T1T2', 'thoracic', 'T1-T2', 'Upper Thoracic Disc / Facet',
 'disc', 'T1-T2 Upper Mid-Back Injury',
 'Upper mid-back pain between shoulder blades, rib head tenderness',
 'Inner arm referral (can mimic C8 radiculopathy)',
 ARRAY['upper_back','medial_arm'],
 'Myelopathy signs (clumsiness, balance loss) — emergency referral.',
 'subacute', 2, true, false, false,
 ARRAY['isometric_stability','mobility','lower_body'],
 ARRAY['carry','rotation','hinge']),

('THOR_T3T5', 'thoracic', 'T3-T5', 'Mid-Thoracic Facet / Scheuermann''s',
 'disc', 'T3-T5 Mid-Back Injury',
 'Mid-scapular ache, worse with sitting and rotation',
 'Anterior chest referral — can mimic cardiac pain',
 ARRAY['mid_back','anterior_chest'],
 'Chest pain with exertion not relieved by position change — rule out cardiac.',
 'subacute', 2, true, false, false,
 ARRAY['isometric_stability','mobility','lower_body','pull'],
 ARRAY['carry','rotation','hinge','overhead_press']),

('THOR_T6T8', 'thoracic', 'T6-T8', 'Lower Thoracic Disc / Compression Fracture',
 'disc', 'T6-T8 Lower Mid-Back Injury',
 'Mid-back pain under shoulder blades, point tenderness',
 'Anterior chest wrap, upper abdominal referral',
 ARRAY['lower_mid_back','upper_abdomen'],
 'Acute compression fracture in osteoporotic patients — physician clearance for loading.',
 'subacute', 2, true, false, false,
 ARRAY['isometric_stability','mobility'],
 ARRAY['carry','rotation','hinge','squat'])

ON CONFLICT (catalog_id) DO NOTHING;


-- ============================================================
-- PART 4: SEED — LUMBAR SPINE
-- ============================================================

INSERT INTO injury_catalog VALUES
('LUMB_L1L2', 'lumbar', 'L1-L2', 'Upper Lumbar Disc / Facet',
 'disc', 'L1-L2 Low Back Injury',
 'Lower lumbar pain, groin ache',
 'Upper anterior thigh referral, hip flexor weakness',
 ARRAY['groin','upper_thigh'],
 'Saddle anesthesia (numbness in groin/perineum) — cauda equina emergency.',
 'subacute', 2, true, false, false,
 ARRAY['isometric_stability','mobility','upper_body'],
 ARRAY['hinge','squat','carry','rotation']),

('LUMB_L3L4', 'lumbar', 'L3-L4', 'L3-L4 Disc Herniation',
 'disc', 'L3-L4 Low Back Injury',
 'Lumbar pain, anterior thigh ache',
 'Medial knee numbness, quad weakness, reduced patellar reflex',
 ARRAY['anterior_thigh','medial_knee'],
 'Quad weakness causing knee buckling — physician assessment.',
 'subacute', 2, true, true, false,
 ARRAY['isometric_stability','mobility','upper_body','anti_rotation'],
 ARRAY['hinge','squat','carry','rotation','lunge']),

('LUMB_L4L5', 'lumbar', 'L4-L5', 'L4-L5 Disc Herniation (Most Common)',
 'disc', 'L4-L5 Low Back Disc',
 'Lumbar pain radiating to lateral calf',
 'Top of foot numbness, great toe weakness (L5 motor), foot drop in severe cases',
 ARRAY['lateral_leg','dorsal_foot','great_toe'],
 'Foot drop (inability to dorsiflex) — urgent physician referral.',
 'subacute', 2, true, true, false,
 ARRAY['isometric_stability','mobility','upper_body','anti_rotation'],
 ARRAY['hinge','squat','carry','rotation','lunge','gait_locomotion']),

('LUMB_L5S1', 'lumbar', 'L5-S1', 'L5-S1 Disc Herniation / Spondylolisthesis',
 'disc', 'L5-S1 Low Back Disc',
 'Lumbar and buttock pain, posterior thigh ache',
 'Calf and heel numbness, Achilles weakness, reduced Achilles reflex',
 ARRAY['posterior_thigh','calf','heel'],
 'Loss of bowel/bladder control — cauda equina emergency.',
 'subacute', 3, true, true, false,
 ARRAY['isometric_stability','mobility','upper_body'],
 ARRAY['hinge','squat','carry','rotation','lunge','gait_locomotion'])

ON CONFLICT (catalog_id) DO NOTHING;


-- ============================================================
-- PART 5: SEED — SACRAL SPINE
-- ============================================================

INSERT INTO injury_catalog VALUES
('SACR_S1S2', 'sacral', 'S1-S2', 'S1-S2 Nerve Root / Sacroiliac Joint',
 'nerve', 'S1-S2 Sacral / SI Joint Injury',
 'Sacrum pain, buttock ache, posterior hip pain',
 'Posterior thigh to calf, plantar foot numbness, peroneal weakness',
 ARRAY['buttock','posterior_thigh','calf','plantar_foot'],
 'Bowel/bladder symptoms — cauda equina emergency.',
 'subacute', 2, true, true, false,
 ARRAY['isometric_stability','mobility','upper_body'],
 ARRAY['hinge','squat','carry','rotation','gait_locomotion']),

('SACR_S3S5', 'sacral', 'S3-S5', 'Lower Sacral / Coccyx Injury',
 'nerve', 'S3-S5 Coccyx / Pelvic Floor Injury',
 'Tailbone pain, sitting intolerance, pelvic floor discomfort',
 'Perineal area, inner thigh, possible bladder urgency',
 ARRAY['perineum','inner_thigh'],
 'Any bowel or bladder dysfunction — physician referral immediately.',
 'subacute', 2, true, true, true,
 ARRAY['isometric_stability','mobility','upper_body'],
 ARRAY['squat','hinge','lunge','carry','gait_locomotion'])

ON CONFLICT (catalog_id) DO NOTHING;


-- ============================================================
-- PART 6: SEED — PERIPHERAL INJURIES
-- ============================================================

INSERT INTO injury_catalog VALUES

-- Ankle / Foot
('ANKLE_SPRAIN', 'ankle', 'lateral', 'Lateral Ankle Sprain',
 'sprain', 'Ankle Sprain',
 'Lateral ankle pain, swelling, bruising, antalgic gait',
 'No referral — local only',
 ARRAY['lateral_ankle'],
 'Ottawa rules positive (bone tenderness + inability to bear weight) — X-ray needed.',
 'acute', 2, false, false, false,
 ARRAY['isometric_stability','mobility','upper_body','anti_rotation'],
 ARRAY['gait_locomotion','lunge','squat']),

('FOOT_FRACTURE', 'ankle', 'foot', 'Foot Fracture',
 'fracture', 'Foot Fracture',
 'Dorsal foot pain, point tenderness, weight-bearing pain',
 'No referral',
 ARRAY['dorsal_foot'],
 'Confirmed or suspected fracture — physician clearance required before weight-bearing exercise.',
 'acute', 3, false, false, true,
 ARRAY['upper_body','isometric_stability'],
 ARRAY['gait_locomotion','lunge','squat','hinge','carry']),

-- Wrist / Hand
('WRIST_FRACTURE', 'wrist', 'distal_radius', 'Wrist Fracture / Distal Radius',
 'fracture', 'Wrist Fracture',
 'Wrist pain, swelling, grip weakness, ROM restriction',
 'No referral',
 ARRAY['wrist','hand'],
 'Cast or splint in place — no weight-bearing through wrist.',
 'acute', 3, false, false, true,
 ARRAY['lower_body','isometric_stability','gait_locomotion'],
 ARRAY['push','pull','carry','hinge']),

('HAND_PAIN', 'wrist', 'hand', 'Hand Pain / Carpal Tunnel',
 'strain', 'Hand / Wrist Pain',
 'Palmar/dorsal hand pain, finger stiffness, grip weakness',
 'Carpal tunnel: thumb/index/middle finger numbness',
 ARRAY['palm','fingers'],
 'Constant hand numbness or thenar atrophy — physician referral.',
 'subacute', 1, false, false, false,
 ARRAY['lower_body','isometric_stability','gait_locomotion'],
 ARRAY['push','pull','carry']),

-- Elbow
('ELBOW_FRACTURE', 'elbow', 'radial_head', 'Elbow Fracture / Dislocation',
 'fracture', 'Elbow Fracture',
 'Elbow pain, ROM loss, swelling, instability',
 'No referral',
 ARRAY['elbow','forearm'],
 'Any suspected fracture or dislocation — physician clearance before returning to loading.',
 'acute', 3, false, false, true,
 ARRAY['lower_body','isometric_stability','gait_locomotion'],
 ARRAY['push','pull','carry']),

('ELBOW_PAIN', 'elbow', 'lateral_medial', 'Lateral / Medial Epicondylitis',
 'strain', 'Elbow Pain (Tennis / Golfer Elbow)',
 'Lateral or medial epicondyle pain, grip pain, wrist extension/flexion pain',
 'Forearm referral pattern',
 ARRAY['forearm','elbow'],
 NULL,
 'subacute', 1, false, false, false,
 ARRAY['lower_body','isometric_stability','gait_locomotion'],
 ARRAY['pull','carry']),

-- Shoulder
('SHOULDER_DISLO', 'shoulder', 'glenohumeral', 'Shoulder Dislocation / Instability',
 'instability', 'Shoulder Dislocation',
 'Anterior shoulder pain, apprehension sign, visible deformity in acute',
 'Axillary nerve injury: lateral deltoid numbness',
 ARRAY['anterior_shoulder','lateral_deltoid'],
 'First-time dislocation or recurrent instability — orthopedic evaluation.',
 'acute', 3, false, false, false,
 ARRAY['lower_body','isometric_stability','anti_rotation'],
 ARRAY['push','pull','carry','overhead_press','rotation']),

('SHOULDER_PAIN', 'shoulder', 'rotator_cuff', 'Shoulder Pain / Rotator Cuff',
 'impingement', 'Shoulder Pain',
 'Anterior/lateral shoulder ache, painful arc 60–120°, overhead pain',
 'Possible C5 referral to deltoid',
 ARRAY['anterior_shoulder','lateral_shoulder'],
 NULL,
 'subacute', 2, false, false, false,
 ARRAY['lower_body','isometric_stability','anti_rotation'],
 ARRAY['overhead_press','push','pull','carry']),

-- Neck / Trap
('NECK_TENSION', 'cervical', 'muscular', 'Neck / Trap Tension',
 'tension', 'Neck & Trap Tightness',
 'Upper trap tightness, levator scapulae ache, cervicogenic headache',
 'No neurological referral — muscular only',
 ARRAY['upper_trap','occiput'],
 NULL,
 'subacute', 1, false, false, false,
 ARRAY['lower_body','isometric_stability','mobility','pull'],
 ARRAY['carry','overhead_press']),

-- Pec
('PEC_INJURY', 'chest', 'pectoralis', 'Pec Minor / Major Injury',
 'tear', 'Pec Injury',
 'Anterior chest pain, weakness on pressing, bruising in acute tear',
 'No referral',
 ARRAY['anterior_chest','axilla'],
 'Pec major complete tear (palpable defect or retracted mass) — surgical evaluation.',
 'acute', 3, false, false, false,
 ARRAY['lower_body','isometric_stability','pull','gait_locomotion'],
 ARRAY['push','carry']),

-- Knee
('KNEE_DISLO', 'knee', 'ligament', 'Knee Dislocation / Ligament Injury',
 'instability', 'Knee Injury',
 'Knee pain, swelling, instability, giving-way episodes',
 'No referral — local only',
 ARRAY['knee','popliteal'],
 'Knee dislocation is vascular emergency — check distal pulse, ER if acute.',
 'acute', 3, false, false, false,
 ARRAY['upper_body','isometric_stability'],
 ARRAY['squat','lunge','gait_locomotion','hinge']),

('KNEE_PAIN', 'knee', 'patella', 'Knee Pain / Patellofemoral',
 'impingement', 'Knee Pain',
 'Anterior knee pain, patellar grinding, pain with stairs/sitting',
 'No referral',
 ARRAY['anterior_knee'],
 NULL,
 'subacute', 2, false, false, false,
 ARRAY['upper_body','isometric_stability','anti_rotation'],
 ARRAY['squat','lunge','gait_locomotion']),

-- Shin
('SHIN_PAIN', 'ankle', 'tibia', 'Shin Splints / Tibial Stress',
 'stress_fracture', 'Shin Pain',
 'Medial tibial border pain, worse with running, point tenderness',
 'No referral',
 ARRAY['medial_tibia'],
 'Point bony tenderness at single spot — rule out stress fracture with X-ray/MRI.',
 'subacute', 2, false, false, false,
 ARRAY['upper_body','isometric_stability','squat','hinge'],
 ARRAY['gait_locomotion','lunge']),

-- Calf
('CALF_STRAIN', 'ankle', 'gastrocnemius', 'Calf Strain / Tear',
 'strain', 'Calf Pain',
 'Posterior calf pain, sudden onset, possible bruising, plantar flexion weakness',
 'No referral',
 ARRAY['posterior_calf'],
 'Sudden severe calf pain + swelling — DVT must be ruled out before exercise.',
 'acute', 2, false, false, false,
 ARRAY['upper_body','isometric_stability','squat','hinge'],
 ARRAY['gait_locomotion','lunge','carry']),

-- Forearm
('FOREARM_PAIN', 'elbow', 'forearm', 'Forearm Pain / Pronator Syndrome',
 'strain', 'Forearm Pain',
 'Proximal forearm ache, wrist extensor tightness, typing/gripping pain',
 'Possible median nerve: thumb/index finger paresthesia',
 ARRAY['forearm','palm'],
 NULL,
 'subacute', 1, false, false, false,
 ARRAY['lower_body','isometric_stability','gait_locomotion'],
 ARRAY['pull','carry']),

-- Hip
('HIP_FRACTURE', 'hip', 'femoral_neck', 'Hip Fracture / Stress Fracture',
 'fracture', 'Hip Fracture',
 'Groin pain, lateral hip pain, pain with weight-bearing, shortened leg in acute',
 'No referral',
 ARRAY['groin','lateral_hip'],
 'Suspected fracture — physician clearance required. Non-weight-bearing until cleared.',
 'acute', 3, false, false, true,
 ARRAY['upper_body','isometric_stability'],
 ARRAY['squat','lunge','hinge','gait_locomotion','carry']),

('HIP_PAIN', 'hip', 'labrum', 'Hip Pain / Labral / FAI',
 'impingement', 'Hip Pain & Weakness',
 'Groin ache, lateral hip pain, clicking, C-sign positive, Trendelenburg gait',
 'Anterior thigh referral in FAI',
 ARRAY['groin','anterior_thigh'],
 'Clicking with locking or giving way — orthopedic evaluation for labral tear.',
 'subacute', 2, false, false, false,
 ARRAY['upper_body','isometric_stability','anti_rotation'],
 ARRAY['squat','lunge','hinge']),

('HIP_TIGHTNESS', 'hip', 'hip_flexor', 'Hip Flexor Tightness / Strain',
 'strain', 'Hip Tightness',
 'Anterior hip ache, hip flexor tightness, pain at end of hip extension',
 'No referral',
 ARRAY['anterior_hip','groin'],
 NULL,
 'subacute', 1, false, false, false,
 ARRAY['upper_body','isometric_stability','pull'],
 ARRAY['lunge','hinge']),

-- Glute
('GLUTE_INJURY', 'hip', 'glute', 'Glute Injury / Piriformis',
 'strain', 'Glute Pain',
 'Buttock ache, piriformis tenderness, sitting intolerance',
 'Possible sciatic referral down posterior leg (piriformis syndrome)',
 ARRAY['buttock','posterior_thigh'],
 'Constant posterior thigh numbness — rule out true L5/S1 radiculopathy.',
 'subacute', 2, false, false, false,
 ARRAY['upper_body','isometric_stability','push','pull'],
 ARRAY['squat','hinge','lunge']),

-- Abdominal
('ABD_INJURY', 'abdominal', 'rectus', 'Abdominal Strain / Sports Hernia',
 'strain', 'Abdominal Injury',
 'Anterior abdominal pain, oblique pain, pain with coughing/sneezing/sit-ups',
 'Inguinal region referral in sports hernia',
 ARRAY['anterior_abdomen','inguinal'],
 'Palpable bulge at inguinal canal — hernia evaluation required.',
 'acute', 2, false, false, false,
 ARRAY['lower_body','isometric_stability','gait_locomotion'],
 ARRAY['rotation','anti_rotation','hinge','carry'])

ON CONFLICT (catalog_id) DO NOTHING;


-- ============================================================
-- PART 7: LINK catalog_id TO Injuries TABLE
-- ============================================================

-- Add catalog_id FK to user's Injuries table
ALTER TABLE "Injuries"
ADD COLUMN IF NOT EXISTS catalog_id text REFERENCES injury_catalog(catalog_id);

-- Add spinal_level column so users can specify C5, L4-L5, etc.
ALTER TABLE "Injuries"
ADD COLUMN IF NOT EXISTS spinal_level text;

-- Add symptom_regions: where the user feels referred pain
ALTER TABLE "Injuries"
ADD COLUMN IF NOT EXISTS symptom_regions text[];

-- Add neurological flags
ALTER TABLE "Injuries"
ADD COLUMN IF NOT EXISTS has_numbness boolean DEFAULT false;
ALTER TABLE "Injuries"
ADD COLUMN IF NOT EXISTS has_weakness boolean DEFAULT false;
ALTER TABLE "Injuries"
ADD COLUMN IF NOT EXISTS has_radiculopathy boolean DEFAULT false;


-- ============================================================
-- PART 8: CATALOG-DRIVEN CONTRAINDICATIONS VIEW
-- ============================================================

-- This view joins user injuries to catalog movement blocks.
-- Use it in the app filter instead of raw contraindication rows.
CREATE OR REPLACE VIEW user_exercise_blocks AS
SELECT
  inj.id                           AS injury_id,
  inj.user_id,
  inj.body_region,
  ic.catalog_id,
  ic.injury_name,
  ic.default_severity              AS severity,
  unnest(ic.blocked_movement_patterns) AS blocked_pattern
FROM "Injuries" inj
JOIN injury_catalog ic ON inj.catalog_id = ic.catalog_id
WHERE inj.is_active = true;

-- Safe patterns per active injury (for rehab day filtering)
CREATE OR REPLACE VIEW user_safe_patterns AS
SELECT
  inj.id                           AS injury_id,
  inj.user_id,
  ic.catalog_id,
  ic.injury_name,
  unnest(ic.safe_movement_patterns) AS safe_pattern
FROM "Injuries" inj
JOIN injury_catalog ic ON inj.catalog_id = ic.catalog_id
WHERE inj.is_active = true;


-- ============================================================
-- PART 9: HELPER — Get all blocks for a user
-- ============================================================
-- Use in Swift with:
-- SELECT * FROM user_exercise_blocks WHERE user_id = $1
-- Returns all (injury_id, severity, blocked_pattern) rows.
-- Your Swift filter: exercises WHERE movement_pattern NOT IN blocked_patterns (severity >= 2)


-- ============================================================
-- PART 10: RED FLAG QUERY
-- ============================================================
-- Call this when user updates pain score to 8+ or adds new injury.
-- Returns injuries that require physician clearance.
SELECT
  inj.id,
  inj.body_region,
  ic.display_name,
  ic.red_flags,
  ic.requires_physician
FROM "Injuries" inj
JOIN injury_catalog ic ON inj.catalog_id = ic.catalog_id
WHERE inj.is_active = true
  AND ic.requires_physician = true;


-- ============================================================
-- PART 11: POPULATE EXISTING INJURIES (best-effort match)
-- ============================================================
-- After inserting catalog rows, try to link existing Injuries
-- rows to catalog entries by body_region + injury_type guess.
-- Review and manually correct mismatches in the dashboard.

UPDATE "Injuries" SET catalog_id = 'CERV_C7'
WHERE body_region = 'cervical' AND catalog_id IS NULL;

UPDATE "Injuries" SET catalog_id = 'LUMB_L4L5'
WHERE body_region = 'lumbar' AND catalog_id IS NULL;

UPDATE "Injuries" SET catalog_id = 'SHOULDER_PAIN'
WHERE body_region = 'shoulder' AND catalog_id IS NULL;

UPDATE "Injuries" SET catalog_id = 'KNEE_PAIN'
WHERE body_region = 'knee' AND catalog_id IS NULL;

UPDATE "Injuries" SET catalog_id = 'HIP_PAIN'
WHERE body_region = 'hip' AND catalog_id IS NULL;

UPDATE "Injuries" SET catalog_id = 'ANKLE_SPRAIN'
WHERE body_region = 'ankle' AND catalog_id IS NULL;


-- ============================================================
-- PART 12: VERIFY
-- ============================================================
SELECT
  body_region,
  sub_region,
  display_name,
  default_rehab_phase,
  default_severity,
  requires_physician,
  array_length(blocked_movement_patterns, 1) AS blocked_count
FROM injury_catalog
ORDER BY body_region, sub_region;
