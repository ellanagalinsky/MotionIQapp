-- ============================================================
-- REHAB PROTOCOLS TABLE
-- Maps injury_catalog entries → rehab phase → curated exercise list
-- with exact clinical prescriptions injected into the AI prompt.
--
-- Catalog IDs match InjuryCatalog.swift exactly.
-- Evidence sources listed in clinical_goals where named.
-- ============================================================

CREATE TABLE IF NOT EXISTS rehab_protocols (
  protocol_id            text PRIMARY KEY,
  catalog_id             text NOT NULL REFERENCES injury_catalog(catalog_id),
  rehab_phase            text NOT NULL
    CHECK (rehab_phase IN ('acute','subacute','return_to_function','return_to_sport')),
  exercise_names         text[] NOT NULL,
  -- Exact dose per exercise, positionally matched to exercise_names.
  -- Injected into GPT prompt so AI outputs the right sets/reps/tempo/RPE.
  set_rep_prescription   text[] NOT NULL DEFAULT '{}',
  clinical_goals         text NOT NULL,
  progression_criteria   text,
  weeks_typical          int,
  created_at             timestamptz DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_rehab_protocols_catalog ON rehab_protocols(catalog_id);
CREATE INDEX IF NOT EXISTS idx_rehab_protocols_phase   ON rehab_protocols(rehab_phase);


-- ============================================================
-- CERVICAL SPINE — C1–C2 (physician-cleared only)
-- ============================================================
INSERT INTO rehab_protocols
  (protocol_id, catalog_id, rehab_phase, exercise_names, set_rep_prescription,
   clinical_goals, progression_criteria, weeks_typical) VALUES

('CERV_C1C2_ACUTE', 'CERV_C1C2', 'acute',
 ARRAY['Diaphragmatic Breathing','Chin Tuck Supine','Cervical Retraction Supine',
       'Scapular Depression Retraction','Upper Trapezius Stretch'],
 ARRAY['3×5 min','3×10 reps 5s hold tempo 1-5-1-0 RPE 2',
       '3×10 reps tempo 1-3-1-0 RPE 2','3×15 reps RPE 2','30s each side RPE 1'],
 'Reduce occipital headache and muscle guarding. No cervical loading whatsoever.',
 'Pain < 4/10 at rest, no dizziness or drop-attack symptoms', 2),

('CERV_C1C2_SUB', 'CERV_C1C2', 'subacute',
 ARRAY['Chin Tuck Supine','Isometric Cervical Flexion','Cervical Rotation ROM',
       'Levator Scapulae Stretch','Prone T Exercise','Serratus Anterior Wall Slide'],
 ARRAY['3×10 reps 5s hold tempo 1-5-1-0 RPE 3','3×5 reps 10s hold RPE 3',
       '3×10 each side RPE 2','30s each side','3×12 reps tempo 3-1-1-0 RPE 3',
       '3×10 reps RPE 3'],
 'Restore deep cervical flexor endurance and scapular control without axial load. (Jull et al., CCFT protocol)',
 'Full pain-free ROM, no radicular symptoms with sustained postures', 4),


-- ============================================================
-- CERVICAL SPINE — C3–C4
-- ============================================================
('CERV_C3C4_ACUTE', 'CERV_C3C4', 'acute',
 ARRAY['Diaphragmatic Breathing','Chin Tuck Supine','Cervical Retraction Supine',
       'Shoulder Pendulum','Scapular Depression Retraction'],
 ARRAY['3×5 min','3×10 reps 5s hold RPE 2','3×10 reps RPE 2',
       '3×1 min each arm RPE 1','3×15 reps RPE 2'],
 'Unload C3–C4 segment. Maintain shoulder mobility to prevent secondary stiffness.',
 'Shoulder cap pain reducing, pain < 3/10 at rest', 2),

('CERV_C3C4_SUB', 'CERV_C3C4', 'subacute',
 ARRAY['Chin Tuck Supine','Isometric Cervical Flexion','Prone T Exercise',
       'Prone Y Exercise','Serratus Anterior Wall Slide','Band Pull Apart'],
 ARRAY['3×10 5s hold tempo 1-5-1-0 RPE 3','3×5 10s hold RPE 3',
       '3×12 tempo 3-1-1-0 RPE 3','3×12 tempo 3-1-1-0 RPE 3',
       '3×10 RPE 3','3×15 tempo 2-0-1-0 RPE 4'],
 'Restore deep neck flexor endurance and lower trapezius/serratus force couples.',
 'Shoulder referral resolved, full cervical rotation pain-free', 4),


-- ============================================================
-- CERVICAL SPINE — C5 RADICULOPATHY
-- ============================================================
('CERV_C5_ACUTE', 'CERV_C5', 'acute',
 ARRAY['Cervical Retraction Supine','Chin Tuck Supine','Shoulder Pendulum',
       'Scapular Depression Retraction','Prone Y Exercise'],
 ARRAY['3×10 RPE 2','3×10 5s hold tempo 1-5-1-0 RPE 2',
       '3×1 min RPE 1','3×15 RPE 2','3×12 tempo 3-1-1-0 RPE 2'],
 'Unload C5 nerve root via cervical retraction. Maintain glenohumeral mobility. No deltoid resistance.',
 'Shoulder ache < 3/10, no new deltoid weakness', 2),

('CERV_C5_SUB', 'CERV_C5', 'subacute',
 ARRAY['Sidelying External Rotation','Prone T Exercise','Prone Y Exercise',
       'Band Pull Apart','Serratus Anterior Punch','Chin Tuck Supine'],
 ARRAY['3×15 tempo 3-1-1-0 RPE 4','3×12 tempo 3-1-1-0 RPE 3',
       '3×12 tempo 3-1-1-0 RPE 3','3×20 tempo 2-0-1-0 RPE 4',
       '3×10 RPE 3','3×10 5s hold RPE 3'],
 'Restore rotator cuff balance (ER:IR 66%+) and scapular control without overhead load.',
 'Full shoulder ROM, deltoid MMT 4/5+, Spurling test negative', 4),

('CERV_C5_RTF', 'CERV_C5', 'return_to_function',
 ARRAY['Cable Face Pull','Dumbbell Lateral Raise','Prone W Exercise',
       'TRX Row','Pallof Press','Bird Dog'],
 ARRAY['4×15 tempo 2-1-1-0 RPE 6','3×15 tempo 3-0-1-0 RPE 6',
       '3×12 tempo 3-1-1-0 RPE 5','3×12 tempo 3-1-1-0 RPE 6',
       '3×12 each side RPE 5','3×10 each side tempo 3-1-3-1 RPE 4'],
 'Progressive shoulder loading within pain-free arc. Prioritize posterior cuff and scapular stabilizers.',
 'Overhead reach without pain, normal reflexes bilaterally', 4),

('CERV_C5_RTS', 'CERV_C5', 'return_to_sport',
 ARRAY['Overhead Press Dumbbell','Cable Lateral Raise','Pull-Up Assisted',
       'Single Arm Cable Row','Kettlebell Carry','Push-Up Plus'],
 ARRAY['4×8-10 RPE 7','3×15 RPE 7','3×8 RPE 7',
       '4×12 each RPE 7','3×40m RPE 6','3×15 RPE 6'],
 'Full return to overhead loading and sport-specific strength. Monitor for symptom recurrence.',
 'Pain-free overhead press at pre-injury load, no neck symptoms', 4),


-- ============================================================
-- CERVICAL SPINE — C6 RADICULOPATHY
-- ============================================================
('CERV_C6_ACUTE', 'CERV_C6', 'acute',
 ARRAY['Cervical Retraction Supine','Chin Tuck Supine','Wrist Extensor Stretch',
       'Median Nerve Flossing','Diaphragmatic Breathing'],
 ARRAY['3×10 RPE 2','3×10 5s hold RPE 2','30s each side RPE 1',
       '3×10 slow oscillations RPE 2','3×5 min'],
 'Neural tension relief via retraction and median nerve mobilization. No wrist loading.',
 'Thumb/index numbness improving or centralizing toward neck', 2),

('CERV_C6_SUB', 'CERV_C6', 'subacute',
 ARRAY['Chin Tuck Supine','Prone T Exercise','Sidelying External Rotation',
       'Scapular Depression Retraction','Dead Bug','Eccentric Wrist Extension'],
 ARRAY['3×10 5s hold tempo 1-5-1-0 RPE 3','3×12 tempo 3-1-1-0 RPE 3',
       '3×15 tempo 3-1-1-0 RPE 4','3×15 RPE 3',
       '3×10 each side tempo 3-1-3-1 RPE 4',
       '3×15 tempo 3-0-1-0 RPE 4'],
 'Restore deep cervical flexor endurance, scapular control, and wrist extensor tendon capacity via eccentric loading.',
 'No hand numbness at rest, bicep MMT 4/5+, grip improving', 4),

('CERV_C6_RTF', 'CERV_C6', 'return_to_function',
 ARRAY['TRX Row','Cable Face Pull','Dumbbell Bicep Curl','Wrist Curl',
       'Reverse Wrist Curl','Pallof Press'],
 ARRAY['4×12 tempo 3-1-1-0 RPE 6','4×15 tempo 2-1-1-0 RPE 6',
       '3×12 tempo 3-0-1-0 RPE 6','3×15 tempo 3-0-1-0 RPE 5',
       '3×15 tempo 3-0-1-0 RPE 5','3×12 each RPE 5'],
 'Progressive upper extremity loading respecting C6 dermatome. Monitor for thumb/index symptoms.',
 'Full grip strength, pain-free elbow/wrist loading, normal brachioradialis reflex', 4),


-- ============================================================
-- CERVICAL SPINE — C7 RADICULOPATHY
-- ============================================================
('CERV_C7_ACUTE', 'CERV_C7', 'acute',
 ARRAY['Cervical Retraction Supine','Chin Tuck Supine','Radial Nerve Flossing',
       'Tricep Stretch Gentle','Scapular Depression Retraction'],
 ARRAY['3×10 RPE 2','3×10 5s hold RPE 2','3×10 slow oscillations RPE 2',
       '30s each side RPE 1','3×15 RPE 2'],
 'Radial nerve tensioning relief. No tricep or elbow extension loading.',
 'Middle finger numbness improving, tricep not worsening', 2),

('CERV_C7_SUB', 'CERV_C7', 'subacute',
 ARRAY['Prone Y Exercise','Prone T Exercise','Sidelying External Rotation',
       'Dead Bug','Isometric Tricep Extension','Band Pull Apart'],
 ARRAY['3×12 tempo 3-1-1-0 RPE 3','3×12 tempo 3-1-1-0 RPE 3',
       '3×15 tempo 3-1-1-0 RPE 4','3×10 each tempo 3-1-3-1 RPE 4',
       '3×10 5s hold RPE 3','3×20 tempo 2-0-1-0 RPE 4'],
 'Restore lower trap, serratus, and tricep neuromuscular control without loaded elbow extension.',
 'Tricep MMT 4/5+, no numbness with light exercise, full elbow ROM', 4),

('CERV_C7_RTF', 'CERV_C7', 'return_to_function',
 ARRAY['TRX Row','Cable Pushdown','Overhead Tricep Extension Cable',
       'Pallof Press','Dumbbell Row Single Arm','Cable Face Pull'],
 ARRAY['4×12 tempo 3-1-1-0 RPE 6','3×15 tempo 3-0-1-0 RPE 6',
       '3×12 tempo 3-1-1-0 RPE 6','3×12 each RPE 5',
       '4×12 tempo 3-1-1-0 RPE 6','4×15 tempo 2-1-1-0 RPE 6'],
 'Restore full tricep and pressing capacity.',
 'Normal tricep reflex, pain-free pressing at moderate load', 4),


-- ============================================================
-- CERVICAL SPINE — C8 RADICULOPATHY
-- ============================================================
('CERV_C8_ACUTE', 'CERV_C8', 'acute',
 ARRAY['Cervical Retraction Supine','Chin Tuck Supine','Ulnar Nerve Flossing',
       'Finger Extension Exercise','Forearm Pronation Supination'],
 ARRAY['3×10 RPE 2','3×10 5s hold RPE 2','3×10 slow oscillations RPE 2',
       '3×15 RPE 2','3×20 RPE 2'],
 'Ulnar nerve mobilization and hand intrinsic re-activation. No grip loading.',
 'Grip strength improving, ring/pinky numbness reducing', 2),

('CERV_C8_SUB', 'CERV_C8', 'subacute',
 ARRAY['Grip Strengthening Putty','Wrist Curl','Wrist Extension','Forearm Pronation Supination',
       'Chin Tuck Supine','Prone T Exercise'],
 ARRAY['3×20 RPE 4','3×15 tempo 3-0-1-0 RPE 4','3×15 tempo 3-0-1-0 RPE 4',
       '3×20 RPE 3','3×10 5s hold RPE 3','3×12 tempo 3-1-1-0 RPE 3'],
 'Restore hand intrinsic and forearm flexor strength with eccentric bias.',
 'Normal grip symmetry, no constant hand symptoms', 4),


-- ============================================================
-- NECK / TRAPEZIUS STRAIN
-- ============================================================
('NECK_TRAP_SUB', 'NECK_TRAP', 'subacute',
 ARRAY['Upper Trapezius Stretch','Levator Scapulae Stretch','Chin Tuck Supine',
       'Cervical Rotation ROM','Scalene Stretch','Prone T Exercise'],
 ARRAY['30s each side RPE 1','30s each side RPE 1','3×10 5s hold RPE 2',
       '3×10 each RPE 2','30s each side RPE 1','3×12 tempo 3-1-1-0 RPE 3'],
 'Release muscular tension, restore cervical mobility, activate lower trapezius.',
 'Full ROM pain-free, headache resolved, sustained sitting 60 min', 2),

('NECK_TRAP_RTF', 'NECK_TRAP', 'return_to_function',
 ARRAY['Dead Bug','Bird Dog','Band Pull Apart','Prone W Exercise',
       'Pallof Press','Seated Cable Row'],
 ARRAY['3×10 each tempo 3-1-3-1 RPE 4','3×10 each tempo 3-1-3-1 RPE 4',
       '3×20 tempo 2-0-1-0 RPE 4','3×12 tempo 3-1-1-0 RPE 4',
       '3×12 each RPE 5','4×12 tempo 3-1-1-0 RPE 6'],
 'Cervicothoracic stabilization and postural endurance for sustained activity.',
 'No tension with 8-hour desk work, 5/5 MMT upper traps', 2),


-- ============================================================
-- THORACIC SPINE — T1–T4
-- ============================================================
('THOR_T1T4_SUB', 'THOR_T1T4', 'subacute',
 ARRAY['Thoracic Extension Over Foam Roller','Cat Cow','Prone T Exercise',
       'Prone Y Exercise','Rib Mobilization Breathing','Chin Tuck Supine'],
 ARRAY['3×8 segments hold 5s each','3×10 slow RPE 2','3×12 tempo 3-1-1-0 RPE 3',
       '3×12 tempo 3-1-1-0 RPE 3','3×5 min RPE 1','3×10 5s hold RPE 2'],
 'Restore upper thoracic extension mobility and scapular stabilizer strength.',
 'Mid-back ROM improving, inter-scapular pain < 2/10, no arm referral', 3),

('THOR_T1T4_RTF', 'THOR_T1T4', 'return_to_function',
 ARRAY['Seated Cable Row','Band Pull Apart','Push-Up Plus',
       'Pallof Press','Prone W Exercise','Thoracic Extension Over Foam Roller'],
 ARRAY['4×12 tempo 3-1-1-0 RPE 6','3×20 tempo 2-0-1-0 RPE 5',
       '3×15 RPE 5','3×12 each RPE 5','3×12 tempo 3-1-1-0 RPE 5',
       '2×8 5s holds'],
 'Restore postural strength and thoracic extension capacity under load.',
 'Full overhead reach, no inter-scapular pain with pressing', 3),


-- ============================================================
-- THORACIC SPINE — T5–T8
-- ============================================================
('THOR_T5T8_SUB', 'THOR_T5T8', 'subacute',
 ARRAY['Thoracic Extension Over Foam Roller','Open Book Rotation','Cat Cow',
       'Prone T Exercise','Dead Bug','Bird Dog'],
 ARRAY['3×8 segments hold 5s','3×10 each slow RPE 2','3×10 slow RPE 2',
       '3×12 tempo 3-1-1-0 RPE 3','3×10 each tempo 3-1-3-1 RPE 4',
       '3×10 each tempo 3-1-3-1 RPE 4'],
 'Restore thoracic rotation and core stabilization under neutral spine.',
 'Full thoracic rotation without rib pain, extension without point tenderness', 4),

('THOR_T5T8_RTF', 'THOR_T5T8', 'return_to_function',
 ARRAY['Pallof Press','Seated Cable Row','Cable Woodchop',
       'Prone W Exercise','Romanian Deadlift','Bird Dog'],
 ARRAY['3×12 each RPE 5','4×12 tempo 3-1-1-0 RPE 6','3×12 each RPE 6',
       '3×12 tempo 3-1-1-0 RPE 5','3×10 tempo 3-1-1-0 RPE 6',
       '3×10 each tempo 3-1-3-1 RPE 4'],
 'Restore mid-back strength and rotation under load.',
 'Pain-free loaded hinge and rotation, no rib discomfort with exertion', 4),


-- ============================================================
-- LUMBAR SPINE — L1–L3
-- ============================================================
('LUMB_L1L3_ACUTE', 'LUMB_L1L3', 'acute',
 ARRAY['Prone Press-Up','Supine Pelvic Tilt','Diaphragmatic Breathing',
       'Sciatic Nerve Flossing','Glute Bridge'],
 ARRAY['3×10 hold 3s RPE 2','3×15 RPE 2','3×5 min',
       '3×10 slow oscillations RPE 2','3×15 tempo 1-2-1-0 RPE 3'],
 'McKenzie extension bias to centralize upper lumbar/groin symptoms. No lumbar flexion loading.',
 'Anterior thigh referral centralizing toward back', 2),

('LUMB_L1L3_SUB', 'LUMB_L1L3', 'subacute',
 ARRAY['Bird Dog','Dead Bug','Glute Bridge','Side-Lying Clamshell',
       'Pallof Press','Hip Flexor Stretch'],
 ARRAY['3×10 each 5s hold tempo 3-1-3-1 RPE 4',
       '3×10 each tempo 3-1-3-1 RPE 4','3×15 tempo 1-2-1-0 RPE 4',
       '3×20 RPE 3','3×12 each RPE 5','30s each side RPE 1'],
 'McGill Big 3 foundation: lumbopelvic stability with neutral spine. Progressive hip abductor loading.',
 'Full hip extension ROM, pain < 2/10 with sustained walking', 4),

('LUMB_L1L3_RTF', 'LUMB_L1L3', 'return_to_function',
 ARRAY['Romanian Deadlift','Goblet Squat','Step Up','Hip Thrust',
       'Pallof Press','Suitcase Carry'],
 ARRAY['3×10 tempo 3-1-1-0 RPE 6','3×12 tempo 3-1-1-0 RPE 6',
       '3×12 each RPE 6','4×12 tempo 1-2-1-0 RPE 6',
       '3×12 each RPE 6','3×30m each side RPE 5'],
 'Progressive hip hinge and functional carrying under load.',
 'Pain-free hinge to floor height, no groin symptoms with moderate load', 4),


-- ============================================================
-- LUMBAR SPINE — L4–L5 (most common disc level)
-- ============================================================
('LUMB_L4L5_ACUTE', 'LUMB_L4L5', 'acute',
 ARRAY['Prone Press-Up','Supine Pelvic Tilt','Diaphragmatic Breathing',
       'Sciatic Nerve Flossing','Glute Bridge'],
 ARRAY['3×10 hold 3s RPE 2','3×15 RPE 2','3×5 min',
       '3×10 slow oscillations RPE 2','3×15 tempo 1-2-1-0 RPE 3'],
 'McKenzie extension press-up to centralize L4–L5 disc herniation. Sciatic nerve mobilization. No flexion loading.',
 'Foot/shin symptoms centralizing toward back; no worsening of leg symptoms', 2),

('LUMB_L4L5_SUB', 'LUMB_L4L5', 'subacute',
 ARRAY['Bird Dog','Dead Bug','Side-Lying Clamshell','Glute Bridge',
       'Pallof Press','Transverse Abdominis Activation'],
 ARRAY['3×10 each 5s hold tempo 3-1-3-1 RPE 4',
       '3×10 each tempo 3-1-3-1 RPE 4','3×20 RPE 3',
       '3×15 tempo 1-2-1-0 RPE 4','3×12 each RPE 5',
       '3×10 10s hold RPE 3'],
 'McGill Big 3 core stability. Glute and hip abductor activation to reduce disc load via pelvic control.',
 'No foot drop, dorsiflexion strength 4/5+, pain < 3/10 with 30-min walk', 4),

('LUMB_L4L5_RTF', 'LUMB_L4L5', 'return_to_function',
 ARRAY['Romanian Deadlift','Goblet Squat','Step Up','Cable Pull-Through',
       'Single Leg Glute Bridge','Suitcase Carry'],
 ARRAY['3×10 tempo 3-1-1-0 RPE 6','3×12 tempo 3-1-1-0 RPE 6',
       '3×12 each RPE 6','3×15 tempo 2-1-1-0 RPE 6',
       '3×12 each tempo 1-2-1-0 RPE 5','3×30m each side RPE 5'],
 'Progressive hip hinge loading. No axial spinal loading until neutral hinge is stable.',
 'Pain-free hinge with 50% bodyweight, no leg symptoms with moderate load', 4),

('LUMB_L4L5_RTS', 'LUMB_L4L5', 'return_to_sport',
 ARRAY['Trap Bar Deadlift','Back Squat','Farmer Carry','Box Jump',
       'Nordic Hamstring Curl','Pallof Press Heavy'],
 ARRAY['4×5 RPE 8','4×6-8 RPE 8','4×40m RPE 7',
       '4×5 RPE 8','3×6 tempo 3-0-X-0 RPE 7','4×12 each RPE 7'],
 'Return to full loaded compound movement and explosive power.',
 'Deadlift 1.5× bodyweight pain-free, hop test symmetry ≥ 90%', 4),


-- ============================================================
-- LUMBAR SPINE — L5–S1 / SCIATICA
-- ============================================================
('LUMB_L5S1_ACUTE', 'LUMB_L5S1', 'acute',
 ARRAY['Prone Press-Up','Supine Pelvic Tilt','Sciatic Nerve Flossing',
       'Diaphragmatic Breathing','Glute Bridge'],
 ARRAY['3×10 hold 3s RPE 2','3×15 RPE 2','3×10 slow oscillations RPE 2',
       '3×5 min','3×15 tempo 1-2-1-0 RPE 3'],
 'McKenzie extension centralization for L5–S1 disc. Sciatic nerve flossing reduces dural adhesion.',
 'Calf/heel symptoms centralizing; no bladder or bowel change', 2),

('LUMB_L5S1_SUB', 'LUMB_L5S1', 'subacute',
 ARRAY['Bird Dog','Dead Bug','Glute Bridge','Side-Lying Clamshell',
       'Pallof Press','Monster Walk'],
 ARRAY['3×10 each 5s hold tempo 3-1-3-1 RPE 4',
       '3×10 each tempo 3-1-3-1 RPE 4','3×15 tempo 1-2-1-0 RPE 4',
       '3×20 RPE 3','3×12 each RPE 5','3×20m RPE 4'],
 'Lumbar stabilization. Peroneal and glute max strengthening to support L5–S1 root function.',
 'Achilles reflex returning, single-leg heel raise possible, pain < 3/10', 4),

('LUMB_L5S1_RTF', 'LUMB_L5S1', 'return_to_function',
 ARRAY['Romanian Deadlift','Goblet Squat','Single Leg Calf Raise',
       'Step Up','Cable Pull-Through','Suitcase Carry'],
 ARRAY['3×10 tempo 3-1-1-0 RPE 6','3×12 tempo 3-1-1-0 RPE 6',
       '3×15 tempo 3-0-1-0 RPE 6','3×12 each RPE 6',
       '3×15 tempo 2-1-1-0 RPE 6','3×30m each side RPE 5'],
 'Progressive hip hinge and unilateral calf loading reflecting L5–S1 myotome recovery.',
 'No calf weakness, 20 single-leg calf raises pain-free', 4),


-- ============================================================
-- SACRAL / SI JOINT
-- ============================================================
('SACR_PAIN_ACUTE', 'SACR_PAIN', 'acute',
 ARRAY['Supine Pelvic Tilt','Glute Bridge','Diaphragmatic Breathing',
       'Hip Flexor Stretch','SIJ Belt Bracing Education'],
 ARRAY['3×15 RPE 2','3×15 tempo 1-2-1-0 RPE 3','3×5 min',
       '30s each side RPE 1','education only'],
 'Reduce SIJ shear forces. Activate gluteus maximus as primary SIJ compressor.',
 'Weight-bearing without sharp buttock pain, single-leg stance possible', 2),

('SACR_PAIN_SUB', 'SACR_PAIN', 'subacute',
 ARRAY['Glute Bridge','Side-Lying Clamshell','Bird Dog','Monster Walk',
       'Single Leg Glute Bridge','Pallof Press'],
 ARRAY['3×15 tempo 1-2-1-0 RPE 4','3×20 RPE 4',
       '3×10 each 5s hold tempo 3-1-3-1 RPE 4','3×20m RPE 4',
       '3×12 each tempo 1-2-1-0 RPE 5','3×12 each RPE 5'],
 'SIJ stabilization via glute max, piriformis, and pelvic floor co-activation.',
 'Positive ASLR test resolved, no posterior thigh symptoms with walking', 4),

('SACR_PAIN_RTF', 'SACR_PAIN', 'return_to_function',
 ARRAY['Hip Thrust','Romanian Deadlift','Step Up','Single Leg Balance',
       'Cable Hip Extension','Pallof Press'],
 ARRAY['4×12 tempo 1-2-1-0 RPE 6','3×10 tempo 3-1-1-0 RPE 6',
       '3×12 each RPE 6','3×30s each RPE 5',
       '3×15 each RPE 6','3×12 each RPE 6'],
 'Progressive loading with maintained SIJ stability.',
 'No SIJ pain with loaded hinge, plantar sensation normal', 4),


-- ============================================================
-- SHOULDER — ROTATOR CUFF STRAIN / TEAR
-- Prioritizes posterior capsule, lower trap, serratus (Kibler et al.)
-- ============================================================
('SHLDR_RC_ACUTE', 'SHLDR_RC', 'acute',
 ARRAY['Shoulder Pendulum','Shoulder AROM Supine','Sidelying External Rotation',
       'Scapular Depression Retraction','Codman Circles'],
 ARRAY['3×1 min each RPE 1','3×10 each direction RPE 2',
       '3×15 tempo 3-1-1-0 RPE 3','3×15 RPE 2','3×1 min RPE 1'],
 'Restore pain-free AROM within 90° and initiate posterior cuff neuromuscular activation. No overhead or resisted pressing.',
 'Full AROM to 90° flexion pain-free, no night pain', 2),

('SHLDR_RC_SUB', 'SHLDR_RC', 'subacute',
 ARRAY['Sidelying External Rotation','Prone T Exercise','Prone Y Exercise',
       'Serratus Anterior Wall Slide','Band Pull Apart','Posterior Capsule Stretch'],
 ARRAY['4×15 tempo 3-1-1-0 RPE 4','3×12 tempo 3-1-1-0 RPE 4',
       '3×12 tempo 3-1-1-0 RPE 4','3×10 RPE 3',
       '3×20 tempo 2-0-1-0 RPE 4','30s each side RPE 1'],
 'Restore rotator cuff force couple balance (ER:IR ≥ 66%) and scapular upward rotation. Hawkins and Neer impingement positions avoided.',
 'Hawkins/Neer test negative, full AROM, empty-can pain-free', 4),

('SHLDR_RC_RTF', 'SHLDR_RC', 'return_to_function',
 ARRAY['Cable Face Pull','Prone W Exercise','TRX Row',
       'Dumbbell Lateral Raise','Single Arm Cable Row','Push-Up Plus'],
 ARRAY['4×15 tempo 2-1-1-0 RPE 6','3×12 tempo 3-1-1-0 RPE 5',
       '4×12 tempo 3-1-1-0 RPE 6','3×15 tempo 3-0-1-0 RPE 6',
       '4×12 tempo 3-1-1-0 RPE 6','3×15 RPE 5'],
 'Progressive resistance training respecting pain-free arc. No overhead pressing until 5/5 MMT.',
 'Full ROM, 5/5 MMT all planes, overhead reach without pain', 4),

('SHLDR_RC_RTS', 'SHLDR_RC', 'return_to_sport',
 ARRAY['Overhead Dumbbell Press','Pull-Up','Barbell Row',
       'Cable Face Pull','Medicine Ball Overhead Throw','Kettlebell Carry'],
 ARRAY['4×8-10 RPE 7','4×8 RPE 7','4×10 tempo 3-1-1-0 RPE 7',
       '3×20 RPE 6','3×10 RPE 7','3×40m RPE 6'],
 'Full return to overhead strength and power. Sport-specific loading as tolerated.',
 'Overhead press at 90% pre-injury load, no pain with throwing pattern', 4),


-- ============================================================
-- SHOULDER — IMPINGEMENT
-- ============================================================
('SHLDR_IMPINGE_SUB', 'SHLDR_IMPINGE', 'subacute',
 ARRAY['Posterior Capsule Stretch','Sidelying External Rotation','Prone T Exercise',
       'Serratus Anterior Wall Slide','Band Pull Apart','Prone Y Exercise'],
 ARRAY['30s each side RPE 1','4×15 tempo 3-1-1-0 RPE 4',
       '3×12 tempo 3-1-1-0 RPE 4','3×10 RPE 3',
       '3×20 tempo 2-0-1-0 RPE 4','3×12 tempo 3-1-1-0 RPE 4'],
 'Restore posterior capsule mobility and scapular upward rotation to open subacromial space. (Kibler scapular dyskinesis protocol)',
 'Painful arc resolving, Hawkins test negative, full AROM', 3),

('SHLDR_IMPINGE_RTF', 'SHLDR_IMPINGE', 'return_to_function',
 ARRAY['Cable Face Pull','TRX Row','Dumbbell Lateral Raise',
       'Prone W Exercise','Push-Up Plus','Single Arm Cable Row'],
 ARRAY['4×15 tempo 2-1-1-0 RPE 6','4×12 tempo 3-1-1-0 RPE 6',
       '3×15 tempo 3-0-1-0 RPE 6','3×12 tempo 3-1-1-0 RPE 5',
       '3×15 RPE 5','4×12 tempo 3-1-1-0 RPE 6'],
 'Progressive posterior cuff and lower trap loading. Introduce pressing at or below shoulder height.',
 'Pain-free pressing at shoulder height, no arc pain', 3),


-- ============================================================
-- SHOULDER — INSTABILITY / DISLOCATION (Bankart, MDI)
-- ============================================================
('SHLDR_INSTAB_ACUTE', 'SHLDR_INSTAB', 'acute',
 ARRAY['Shoulder Pendulum','Elbow Flexion Extension ROM','Scapular Depression Retraction',
       'Codman Circles','Isometric Shoulder Adduction'],
 ARRAY['3×1 min RPE 1','3×20 RPE 2','3×15 RPE 2',
       '3×1 min RPE 1','3×10 5s hold RPE 3'],
 'Protect repair or conservative management. Restore pain-free AROM below 90°. Strictly no ER past neutral, no abduction past 60° if anterior instability.',
 'AROM 80° flexion pain-free, no apprehension at side', 3),

('SHLDR_INSTAB_SUB', 'SHLDR_INSTAB', 'subacute',
 ARRAY['Sidelying External Rotation','Prone T Exercise','Prone Y Exercise',
       'Serratus Anterior Wall Slide','Isometric Shoulder Adduction','Band Pull Apart'],
 ARRAY['4×15 tempo 3-1-1-0 RPE 4','3×12 tempo 3-1-1-0 RPE 4',
       '3×12 tempo 3-1-1-0 RPE 4','3×10 RPE 3',
       '3×10 5s hold RPE 4','3×20 tempo 2-0-1-0 RPE 4'],
 'Dynamic stabilizer retraining. Subscapularis (anterior stability) and infraspinatus (posterior) in balance.',
 'Apprehension test negative, full AROM, no subluxation events', 6),

('SHLDR_INSTAB_RTF', 'SHLDR_INSTAB', 'return_to_function',
 ARRAY['TRX Row','Cable Face Pull','Push-Up Plus',
       'Dumbbell External Rotation Standing','Prone W Exercise','Single Arm Cable Row'],
 ARRAY['4×12 tempo 3-1-1-0 RPE 6','4×15 tempo 2-1-1-0 RPE 6',
       '3×15 RPE 5','3×15 tempo 3-1-1-0 RPE 6',
       '3×12 tempo 3-1-1-0 RPE 5','4×12 tempo 3-1-1-0 RPE 6'],
 'Dynamic stabilization under progressive load. Monitor for apprehension at end-range.',
 'No apprehension at 90° abduction ER, loaded push-up stable', 6),


-- ============================================================
-- ELBOW — LATERAL EPICONDYLITIS (Tyler Twist / Eccentric)
-- Evidence: Stasinopoulos & Johnson 2007 meta-analysis
-- ============================================================
('ELBOW_LAT_ACUTE', 'ELBOW_LAT', 'acute',
 ARRAY['Wrist Extensor Stretch','Forearm Pronation Supination','Cold Therapy Education',
       'Grip Relaxation Exercise','Cervical Retraction Supine'],
 ARRAY['3×30s each side RPE 1','3×20 slow RPE 2','education',
       '3×10 slow RPE 2','3×10 RPE 2'],
 'Reduce loading on ECRB origin. Active rest — avoid gripping/wrist extension aggravation.',
 'Grip pain < 4/10 at rest', 1),

('ELBOW_LAT_SUB', 'ELBOW_LAT', 'subacute',
 ARRAY['Eccentric Wrist Extension Dumbbell','Isometric Wrist Extension',
       'Forearm Pronation Supination','Wrist Extensor Stretch','Grip Strengthening Putty'],
 ARRAY['3×15 tempo 3-0-1-0 RPE 5 (pain up to 5/10 allowed — Alfredson eccentric protocol)',
       '5×10s hold each RPE 5','3×20 slow RPE 3',
       '3×30s each side RPE 1','3×20 RPE 4'],
 'Eccentric wrist extensor loading at ECRB tendon (Tyler Twist variant). Pain up to 5/10 during set is acceptable per Alfredson protocol. Monitor next-day soreness — should not exceed 5/10.',
 'Grip pain-free, Cozen test negative, grip strength within 20% of contralateral', 4),

('ELBOW_LAT_RTF', 'ELBOW_LAT', 'return_to_function',
 ARRAY['Reverse Wrist Curl','Dumbbell Row Single Arm','TRX Row',
       'Farmer Carry','Wrist Curl','Eccentric Wrist Extension Dumbbell'],
 ARRAY['3×15 tempo 3-0-1-0 RPE 6','4×12 tempo 3-1-1-0 RPE 6',
       '4×12 tempo 3-1-1-0 RPE 6','3×40m RPE 6',
       '3×15 tempo 3-0-1-0 RPE 5','2×15 tempo 3-0-1-0 RPE 5'],
 'Progressive forearm and elbow loading with eccentric maintenance.',
 'Pain-free gripping and pulling at full load, return to sport activity', 4),


-- ============================================================
-- ELBOW — MEDIAL EPICONDYLITIS (Golfer's Elbow)
-- ============================================================
('ELBOW_MED_SUB', 'ELBOW_MED', 'subacute',
 ARRAY['Eccentric Wrist Flexion Dumbbell','Isometric Wrist Flexion',
       'Forearm Pronation Supination','Wrist Flexor Stretch','Grip Strengthening Putty'],
 ARRAY['3×15 tempo 3-0-1-0 RPE 5 (pain up to 5/10 allowed)',
       '5×10s hold RPE 5','3×20 slow RPE 3',
       '3×30s each side RPE 1','3×20 RPE 4'],
 'Eccentric wrist flexor loading at FCR/PT origin. Alfredson eccentric principles applied to medial tendinopathy.',
 'Grip pain-free with wrist flexion, Golfer''s elbow test negative', 4),

('ELBOW_MED_RTF', 'ELBOW_MED', 'return_to_function',
 ARRAY['Wrist Curl Dumbbell','Dumbbell Bicep Curl','TRX Row',
       'Farmer Carry','Reverse Curl','Eccentric Wrist Flexion Dumbbell'],
 ARRAY['3×15 tempo 3-0-1-0 RPE 6','3×12 tempo 3-0-1-0 RPE 6',
       '4×12 tempo 3-1-1-0 RPE 6','3×40m RPE 6',
       '3×15 tempo 3-0-1-0 RPE 5','2×15 tempo 3-0-1-0 RPE 5'],
 'Progressive forearm flexor and elbow loading.',
 'Pain-free gripping and pulling, return to throwing/racquet activity', 4),


-- ============================================================
-- WRIST / HAND
-- ============================================================
('WRIST_PAIN_ACUTE', 'WRIST_PAIN', 'acute',
 ARRAY['Wrist AROM Flexion Extension','Forearm Pronation Supination',
       'Diaphragmatic Breathing','Finger Tendon Gliding','Gentle Wrist Circles'],
 ARRAY['3×10 each direction RPE 2','3×20 slow RPE 2',
       '3×5 min','3×10 each RPE 2','3×10 slow RPE 2'],
 'Restore pain-free wrist AROM. No axial load through wrist.',
 'Full AROM pain-free, scaphoid tenderness resolving', 2),

('WRIST_PAIN_SUB', 'WRIST_PAIN', 'subacute',
 ARRAY['Wrist Curl Dumbbell','Reverse Wrist Curl Dumbbell','Forearm Pronation Supination',
       'Grip Strengthening Putty','Wrist Extensor Stretch','Eccentric Wrist Extension'],
 ARRAY['3×15 tempo 3-0-1-0 RPE 4','3×15 tempo 3-0-1-0 RPE 4',
       '3×20 RPE 3','3×20 RPE 4','30s each side RPE 1',
       '3×15 tempo 3-0-1-0 RPE 4'],
 'Eccentric loading of wrist flexors and extensors to restore tendon capacity.',
 'Pain-free gripping, push-up on knuckles possible', 3),

('WRIST_PAIN_RTF', 'WRIST_PAIN', 'return_to_function',
 ARRAY['Dumbbell Row Single Arm','Farmer Carry','Push-Up','TRX Row',
       'Wrist Curl Dumbbell','Reverse Wrist Curl Dumbbell'],
 ARRAY['4×12 tempo 3-1-1-0 RPE 6','3×40m RPE 6','3×15 RPE 6',
       '4×12 tempo 3-1-1-0 RPE 6','3×15 tempo 3-0-1-0 RPE 6',
       '3×15 tempo 3-0-1-0 RPE 6'],
 'Full wrist loading under progressive resistance.',
 'Pain-free push-up, grip within 10% of contralateral', 3),


-- ============================================================
-- FOREARM — STRAIN / COMPARTMENT
-- ============================================================
('FOREARM_PAIN_SUB', 'FOREARM_PAIN', 'subacute',
 ARRAY['Forearm Pronation Supination','Wrist Extensor Stretch','Wrist Flexor Stretch',
       'Grip Strengthening Putty','Median Nerve Flossing','Eccentric Wrist Extension'],
 ARRAY['3×20 slow RPE 3','30s each side RPE 1','30s each side RPE 1',
       '3×20 RPE 4','3×10 slow oscillations RPE 2','3×15 tempo 3-0-1-0 RPE 5'],
 'Reduce compartment tension and restore forearm extensibility. Eccentric reloading of wrist extensors.',
 'Typing pain-free, forearm ache < 2/10 with light activity', 3),

('FOREARM_PAIN_RTF', 'FOREARM_PAIN', 'return_to_function',
 ARRAY['Reverse Wrist Curl Dumbbell','Wrist Curl Dumbbell','Dumbbell Row Single Arm',
       'Farmer Carry','TRX Row','Grip Strengthening Putty'],
 ARRAY['3×15 tempo 3-0-1-0 RPE 6','3×15 tempo 3-0-1-0 RPE 6',
       '4×12 tempo 3-1-1-0 RPE 6','3×40m RPE 6',
       '4×12 tempo 3-1-1-0 RPE 6','3×20 RPE 5'],
 'Progressive forearm and grip loading.',
 'Pain-free gripping under load, no compartment tightness with exertion', 3),


-- ============================================================
-- CHEST / PEC STRAIN
-- ============================================================
('PEC_STRAIN_ACUTE', 'PEC_STRAIN', 'acute',
 ARRAY['Shoulder Pendulum','Scapular Depression Retraction','Sidelying External Rotation',
       'Isometric Shoulder Adduction','Pec Stretch Gentle'],
 ARRAY['3×1 min RPE 1','3×15 RPE 2','3×15 tempo 3-1-1-0 RPE 3',
       '3×10 5s hold RPE 3','30s each side RPE 1'],
 'Protect pectoralis repair. No pressing, active adduction, or shoulder abduction past 60°.',
 'Pain < 3/10 with arm at side, no palpable gap increasing', 3),

('PEC_STRAIN_SUB', 'PEC_STRAIN', 'subacute',
 ARRAY['Prone T Exercise','Prone Y Exercise','Band Pull Apart',
       'TRX Row','Serratus Anterior Wall Slide','Cable Face Pull'],
 ARRAY['3×12 tempo 3-1-1-0 RPE 4','3×12 tempo 3-1-1-0 RPE 4',
       '3×20 tempo 2-0-1-0 RPE 4','4×12 tempo 3-1-1-0 RPE 5',
       '3×10 RPE 3','4×15 tempo 2-1-1-0 RPE 5'],
 'Restore scapular control and posterior cuff strength before adding pressing load.',
 'Pain-free isometric adduction, no palpable defect change', 6),

('PEC_STRAIN_RTF', 'PEC_STRAIN', 'return_to_function',
 ARRAY['Dumbbell Chest Press Incline','Cable Chest Fly Low to High',
       'Push-Up','TRX Push-Up','Dumbbell Press Flat','Band Press'],
 ARRAY['3×12 tempo 3-1-1-0 RPE 6','3×15 tempo 3-0-1-0 RPE 6',
       '3×15 RPE 6','3×12 RPE 6','3×10 tempo 3-1-1-0 RPE 7',
       '3×15 tempo 2-0-1-0 RPE 6'],
 'Progressive pressing load starting with incline (less stretch stress on pec) before flat and decline.',
 'Pain-free flat press at 70% pre-injury load, no ecchymosis recurrence', 6),


-- ============================================================
-- HIP FLEXOR STRAIN
-- ============================================================
('HIP_FLEX_ACUTE', 'HIP_FLEX', 'acute',
 ARRAY['Hip Flexor Stretch Supine','Diaphragmatic Breathing','Glute Bridge',
       'Isometric Hip Flexion Wall','Supine Pelvic Tilt'],
 ARRAY['30s each side RPE 1','3×5 min','3×15 tempo 1-2-1-0 RPE 3',
       '3×10 5s hold RPE 3','3×15 RPE 2'],
 'Reduce hip flexor tension. Gentle isometric activation within pain-free range.',
 'Passive hip extension ROM improving, pain < 3/10 with walking', 1),

('HIP_FLEX_SUB', 'HIP_FLEX', 'subacute',
 ARRAY['Hip Flexor Stretch Kneeling','Side-Lying Hip Abduction','Glute Bridge',
       'Dead Bug','Monster Walk','Single Leg Glute Bridge'],
 ARRAY['30s each side RPE 2','3×20 RPE 4','3×15 tempo 1-2-1-0 RPE 4',
       '3×10 each tempo 3-1-3-1 RPE 4','3×20m RPE 4',
       '3×12 each tempo 1-2-1-0 RPE 5'],
 'Restore hip flexor length and contralateral glute strength to unload psoas.',
 'Thomas test negative, pain-free jogging, kicking without pain', 3),

('HIP_FLEX_RTF', 'HIP_FLEX', 'return_to_function',
 ARRAY['Romanian Deadlift','Step Up','Hip Thrust','Lunge Walking',
       'Cable Hip Flexion','Suitcase Carry'],
 ARRAY['3×10 tempo 3-1-1-0 RPE 6','3×12 each RPE 6',
       '4×12 tempo 1-2-1-0 RPE 6','3×12 each RPE 6',
       '3×15 each tempo 2-1-1-0 RPE 6','3×30m each side RPE 5'],
 'Progressive hip loading with full hip extension ROM.',
 'Pain-free sprinting, full kick motion, hip flexion MMT 5/5', 3),


-- ============================================================
-- GLUTEAL / PIRIFORMIS STRAIN
-- ============================================================
('GLUTE_PAIN_SUB', 'GLUTE_PAIN', 'subacute',
 ARRAY['Piriformis Stretch','Side-Lying Clamshell','Glute Bridge',
       'Monster Walk','Deep Squat Piriformis Mobilization','Hip Abduction Standing'],
 ARRAY['30s each side RPE 1','3×20 RPE 4','3×15 tempo 1-2-1-0 RPE 4',
       '3×20m RPE 4','3×30s each RPE 2','3×20 each RPE 4'],
 'Reduce piriformis hypertonicity via stretch and gluteus medius activation to restore hip rotator balance.',
 'FAIR test negative, sitting tolerance > 30 min, no posterior thigh referral', 3),

('GLUTE_PAIN_RTF', 'GLUTE_PAIN', 'return_to_function',
 ARRAY['Hip Thrust','Romanian Deadlift','Step Up','Lateral Band Walk',
       'Single Leg Glute Bridge','Cable Hip Extension'],
 ARRAY['4×12 tempo 1-2-1-0 RPE 6','3×10 tempo 3-1-1-0 RPE 6',
       '3×12 each RPE 6','3×20m RPE 5',
       '3×12 each tempo 1-2-1-0 RPE 5','3×15 each tempo 2-1-1-0 RPE 6'],
 'Progressive glute loading with single-leg emphasis.',
 'No buttock pain with running or sustained sitting, glute max MMT 5/5', 3),


-- ============================================================
-- KNEE — ACL SPRAIN / TEAR
-- Shelbourne & Nitz accelerated protocol framework
-- ============================================================
('KNEE_ACL_ACUTE', 'KNEE_ACL', 'acute',
 ARRAY['Quad Set Isometric','Straight Leg Raise','Short Arc Quad',
       'Ankle Pumps','Isometric Quad Contraction at 60°'],
 ARRAY['3×10 10s hold RPE 3','4×15 tempo 1-1-1-0 RPE 4',
       '3×15 RPE 3','3×20 RPE 2','3×10 5s hold RPE 4'],
 'Restore quad activation and reduce effusion. Quad-first approach (Shelbourne). Full passive extension is the priority — flex later.',
 'Quad set without quadriceps lag, swelling reducing, full passive extension matching contralateral', 2),

('KNEE_ACL_SUB', 'KNEE_ACL', 'subacute',
 ARRAY['Terminal Knee Extension Band','Mini Squat','Step Up',
       'Side-Lying Hip Abduction','Single Leg Balance','Calf Raise'],
 ARRAY['4×20 tempo 2-1-1-0 RPE 5','3×15 tempo 3-1-1-0 RPE 5',
       '3×12 each RPE 5','3×20 RPE 4',
       '3×30s each RPE 4','3×20 tempo 2-0-1-0 RPE 5'],
 'Progressive quad and hip abductor strengthening 0–45° initially, advancing to 90°. (Beynnon ACL loading guidelines)',
 'Single-leg squat to 45° pain-free, no effusion after exercise', 6),

('KNEE_ACL_RTF', 'KNEE_ACL', 'return_to_function',
 ARRAY['Leg Press Single Leg','Romanian Deadlift','Step Down',
       'Lateral Band Walk','Nordic Hamstring Curl','Split Squat'],
 ARRAY['4×12 each tempo 3-1-1-0 RPE 6','3×10 tempo 3-1-1-0 RPE 7',
       '4×12 each tempo 3-1-1-0 RPE 6','3×20m RPE 5',
       '3×6 tempo 3-0-X-0 RPE 7','3×12 each tempo 3-1-1-0 RPE 7'],
 'Loaded knee flexion to 90°+ and hamstring:quad ratio restoration (≥ 0.6). Nordic curls for hamstring eccentric capacity.',
 'Single-leg squat to 90°, no effusion, hamstring:quad ratio ≥ 0.6', 6),

('KNEE_ACL_RTS', 'KNEE_ACL', 'return_to_sport',
 ARRAY['Box Jump','Single Leg Hop','Lateral Bound',
       'Bulgarian Split Squat','Nordic Hamstring Curl','Agility Ladder'],
 ARRAY['4×5 RPE 8','4×5 each RPE 7','3×5 each RPE 8',
       '4×8 each tempo 3-1-X-0 RPE 8','3×8 tempo 3-0-X-0 RPE 8',
       '4×30s RPE 7'],
 'Limb Symmetry Index ≥ 90% on hop tests required before unrestricted sport return. Plyometric and reactive loading progression.',
 'Triple hop LSI ≥ 90%, 9+ months post-op if surgical, psychological readiness score > 65', 8),


-- ============================================================
-- KNEE — PATELLOFEMORAL PAIN / PATELLAR TENDINOPATHY
-- VMO and hip abductor focus (Witvrouw et al.)
-- ============================================================
('KNEE_PATELLA_ACUTE', 'KNEE_PATELLA', 'acute',
 ARRAY['Quad Set Isometric','VMO Quad Set','Straight Leg Raise',
       'Hip Abduction Standing','Short Arc Quad'],
 ARRAY['3×10 10s hold RPE 3','3×15 tempo 1-3-1-0 RPE 4',
       '3×15 tempo 1-1-1-0 RPE 3','3×20 RPE 3','3×15 RPE 3'],
 'VMO activation without patellar compression. Avoid full-range squatting and stair loading initially.',
 'Stair descent without anterior knee pain, Clarke test negative', 2),

('KNEE_PATELLA_SUB', 'KNEE_PATELLA', 'subacute',
 ARRAY['Terminal Knee Extension Band','VMO Squat Wall Slide','Step Up',
       'Side-Lying Clamshell','Hip Abduction Standing','Single Leg Balance'],
 ARRAY['4×20 tempo 2-1-1-0 RPE 5','3×15 30° range tempo 3-1-1-0 RPE 5',
       '3×12 each RPE 5','3×20 RPE 4',
       '3×20 RPE 4','3×30s each RPE 4'],
 'VMO and hip abductor activation to improve patellar tracking. Wall slide limited to 30° initially per Witvrouw protocol.',
 'Stair descent without pain, prolonged sitting test negative, VMO palpable with activity', 3),

('KNEE_PATELLA_RTF', 'KNEE_PATELLA', 'return_to_function',
 ARRAY['Decline Single Leg Squat','Leg Press','Step Down',
       'Hip Thrust','Nordic Hamstring Curl','Lateral Band Walk'],
 ARRAY['3×15 tempo 3-0-1-0 RPE 7 (pain up to 5/10 ok — patellar tendon loading)',
       '4×12 tempo 3-1-1-0 RPE 6','4×12 each tempo 3-1-1-0 RPE 6',
       '4×12 tempo 1-2-1-0 RPE 6','3×6 tempo 3-0-X-0 RPE 7',
       '3×20m RPE 5'],
 'Heavy slow resistance via decline squat (Cook & Purdam 2009) for patellar tendinopathy. Progressive knee flexion for PFPS.',
 'Running without anterior knee pain, decline squat pain-free', 4),


-- ============================================================
-- KNEE — MENISCUS TEAR / IRRITATION
-- ============================================================
('KNEE_MENISCUS_ACUTE', 'KNEE_MENISCUS', 'acute',
 ARRAY['Quad Set Isometric','Straight Leg Raise','Ankle Pumps',
       'Short Arc Quad','Supine Knee Extension ROM'],
 ARRAY['3×10 10s hold RPE 3','4×15 tempo 1-1-1-0 RPE 4',
       '3×20 RPE 2','3×15 RPE 3','3×10 slow RPE 3'],
 'Reduce joint effusion and restore quad activation. Avoid deep flexion (> 90°) and loaded twisting.',
 'Quad set without lag, joint-line pain < 3/10, locking resolved', 2),

('KNEE_MENISCUS_SUB', 'KNEE_MENISCUS', 'subacute',
 ARRAY['Terminal Knee Extension Band','Mini Squat 0-60°','Step Up',
       'Side-Lying Hip Abduction','Calf Raise','Single Leg Balance'],
 ARRAY['4×20 tempo 2-1-1-0 RPE 5','3×15 tempo 3-1-1-0 RPE 5',
       '3×12 each RPE 5','3×20 RPE 4',
       '3×20 tempo 2-0-1-0 RPE 5','3×30s each RPE 4'],
 'Progressive quad loading avoiding meniscal compression at end-range flexion (> 90°) until cleared.',
 'No joint-line tenderness, McMurray negative, squat to 90° pain-free', 4),

('KNEE_MENISCUS_RTF', 'KNEE_MENISCUS', 'return_to_function',
 ARRAY['Leg Press Full Range','Romanian Deadlift','Step Down',
       'Split Squat','Nordic Hamstring Curl','Lateral Band Walk'],
 ARRAY['4×12 tempo 3-1-1-0 RPE 6','3×10 tempo 3-1-1-0 RPE 7',
       '4×12 each tempo 3-1-1-0 RPE 6','3×12 each tempo 3-1-1-0 RPE 7',
       '3×6 tempo 3-0-X-0 RPE 7','3×20m RPE 5'],
 'Full knee ROM loading. Rotational exercises introduced when meniscus stable.',
 'Full squat pain-free, pivoting without locking or catching', 4),


-- ============================================================
-- SHIN SPLINTS (MTSS)
-- ============================================================
('SHIN_SPLINTS_ACUTE', 'SHIN_SPLINTS', 'acute',
 ARRAY['Calf Raise Seated','Tibialis Anterior Raise','Ankle Alphabet',
       'Single Leg Balance','Foam Roll Calf'],
 ARRAY['3×20 slow RPE 3','3×20 tempo 2-0-1-0 RPE 3','3×1 min RPE 2',
       '3×30s RPE 3','3×60s each'],
 'Reduce tibial stress. Restore calf and tibialis anterior strength without impact. Ottawa rules to rule out stress fracture.',
 'Pain-free walking 30 min, medial tibia point tenderness resolving', 3),

('SHIN_SPLINTS_SUB', 'SHIN_SPLINTS', 'subacute',
 ARRAY['Standing Calf Raise','Single Leg Calf Raise','Tibialis Anterior Raise',
       'Single Leg Balance','Step Up','Resistance Band Dorsiflexion'],
 ARRAY['3×20 tempo 2-0-1-0 RPE 5','3×15 tempo 3-0-1-0 RPE 5',
       '3×20 tempo 2-0-1-0 RPE 4','3×30s each RPE 4',
       '3×12 each RPE 5','3×20 RPE 4'],
 'Bone stress adaptation through progressive muscle loading. Eccentric calf loading to reduce tibial bending forces.',
 'Walk/jog 20 min without pain, 20 single-leg calf raises pain-free', 4),

('SHIN_SPLINTS_RTF', 'SHIN_SPLINTS', 'return_to_function',
 ARRAY['Single Leg Calf Raise Heavy','Jump Rope Low Intensity','Step Down',
       'Lateral Band Walk','Mini-Squat Single Leg','Heel-to-Toe Walk'],
 ARRAY['4×20 tempo 3-0-1-0 RPE 6','3×1 min RPE 5','4×12 each tempo 3-1-1-0 RPE 6',
       '3×20m RPE 5','3×15 each tempo 3-1-1-0 RPE 6','3×1 min RPE 4'],
 'Return to impact loading. Run-walk progression after this stage.',
 'Jog 20 min continuously without symptoms, run-walk test passed', 3),


-- ============================================================
-- CALF STRAIN (Gastrocnemius / Soleus)
-- Alfredson eccentric principles applied
-- ============================================================
('CALF_STRAIN_ACUTE', 'CALF_STRAIN', 'acute',
 ARRAY['Ankle Pumps','Seated Calf Raise','Ankle Alphabet',
       'Towel Calf Stretch Gentle','Isometric Plantarflexion'],
 ARRAY['3×20 RPE 2','3×20 slow RPE 3','3×1 min RPE 2',
       '30s each side RPE 1','3×10 5s hold RPE 3'],
 'Restore pain-free active plantarflexion. Rule out Achilles rupture (palpable gap, Thompson test). No push-off loading.',
 'Single-leg calf raise possible, no DVT signs, Thompson test negative', 2),

('CALF_STRAIN_SUB', 'CALF_STRAIN', 'subacute',
 ARRAY['Standing Calf Raise Eccentric','Single Leg Calf Raise','Heel-to-Toe Walk',
       'Single Leg Balance','Seated Calf Raise','Step Up'],
 ARRAY['3×15 tempo 3-0-1-0 RPE 5','3×15 tempo 3-0-1-0 RPE 5',
       '3×1 min RPE 3','3×30s each RPE 4','3×20 tempo 3-0-1-0 RPE 4',
       '3×12 each RPE 5'],
 'Alfredson eccentric heel-drop protocol on a step: slow lowering (3s) on injured leg, raise with both. Pain up to 5/10 acceptable.',
 '25 single-leg calf raises pain-free, no push-off pain with walking', 3),

('CALF_STRAIN_RTF', 'CALF_STRAIN', 'return_to_function',
 ARRAY['Single Leg Calf Raise Heavy','Box Jump','Lateral Bound',
       'Step Down','Leg Press Calf','Agility Ladder'],
 ARRAY['4×20 tempo 3-0-1-0 RPE 7','3×5 RPE 7','3×5 each RPE 7',
       '4×12 each tempo 3-1-1-0 RPE 6','4×20 RPE 6','3×30s RPE 6'],
 'Return to plyometric loading. Progressive impact introduction.',
 '25 single-leg calf raises with weight, run without limp', 3),


-- ============================================================
-- ANKLE SPRAIN (Lateral — ATFL/CFL)
-- Ottawa rules, peroneal strength, proprioception priority
-- ============================================================
('ANKLE_SPRAIN_ACUTE', 'ANKLE_SPRAIN', 'acute',
 ARRAY['Ankle Pumps','Ankle Alphabet','Isometric Ankle Eversion',
       'Seated Calf Raise','Ankle Four-Way AROM'],
 ARRAY['3×20 RPE 2','3×1 min RPE 2','3×10 5s hold RPE 3',
       '3×15 slow RPE 3','3×10 each direction RPE 2'],
 'POLICE principle (Protection, Optimal Loading, Ice, Compression, Elevation). Peroneal isometric to prevent atrophy.',
 'No swelling at rest, pain < 3/10 with weight-bearing, Ottawa rules negative', 1),

('ANKLE_SPRAIN_SUB', 'ANKLE_SPRAIN', 'subacute',
 ARRAY['Single Leg Balance','Resistance Band Ankle Eversion','Calf Raise',
       'Ankle Four-Way Resistance Band','Heel-to-Toe Walk','Bosu Balance Bilateral'],
 ARRAY['3×30s each RPE 4','4×20 tempo 2-0-1-0 RPE 4','3×20 tempo 2-0-1-0 RPE 5',
       '3×15 each direction RPE 4','3×1 min RPE 3','3×60s RPE 4'],
 'Peroneal tendon strengthening (primary ATFL synergist) and proprioceptive retraining. (Freeman 1965, Tropp 1984 — balance training reduces re-sprain)',
 'Single-leg balance 30s eyes closed, heel-toe gait normalized', 3),

('ANKLE_SPRAIN_RTF', 'ANKLE_SPRAIN', 'return_to_function',
 ARRAY['Single Leg Calf Raise','Lateral Band Walk','Step Up',
       'Box Step Down','Single Leg Squat','Resistance Band Ankle Eversion Heavy'],
 ARRAY['3×20 tempo 3-0-1-0 RPE 6','3×20m RPE 5','3×12 each RPE 6',
       '4×12 each tempo 3-1-1-0 RPE 6','3×12 each RPE 6',
       '4×20 tempo 2-0-1-0 RPE 6'],
 'Dynamic stability and return-to-running preparation. Y-Balance test to clear for sport.',
 'Y-Balance composite score ≥ 94% of contralateral, jog 10 min without pain', 3),

('ANKLE_SPRAIN_RTS', 'ANKLE_SPRAIN', 'return_to_sport',
 ARRAY['Box Jump','Lateral Bound','Agility Ladder',
       'Single Leg Hop','Change of Direction Drill','Jump Rope'],
 ARRAY['4×5 RPE 7','3×5 each RPE 7','4×30s RPE 7',
       '4×5 each RPE 7','3×30s RPE 8','3×1 min RPE 7'],
 'Reactive and plyometric loading. Cut-and-change mechanics assessed before full clearance.',
 'Hop test symmetry ≥ 90%, side-cut without hesitation, no swelling post-activity', 3),


-- ============================================================
-- ABDOMINAL / CORE STRAIN
-- ============================================================
('CORE_STRAIN_ACUTE', 'CORE_STRAIN', 'acute',
 ARRAY['Diaphragmatic Breathing','Supine Pelvic Tilt','Gentle Knee to Chest',
       'Isometric Core Bracing Supine','Hip Flexor Stretch'],
 ARRAY['3×5 min RPE 1','3×15 RPE 2','3×30s each RPE 1',
       '3×10 5s hold RPE 3','30s each side RPE 1'],
 'Protect abdominal tissue. No Valsalva or intra-abdominal pressure increase. Monitor for hernia signs.',
 'No pain with coughing, sneeze response controlled, no bulge', 3),

('CORE_STRAIN_SUB', 'CORE_STRAIN', 'subacute',
 ARRAY['Dead Bug','Bird Dog','Glute Bridge','Pallof Press',
       'Side-Lying Hip Abduction','Standing Hip Flexion'],
 ARRAY['3×10 each tempo 3-1-3-1 RPE 4','3×10 each tempo 3-1-3-1 RPE 4',
       '3×15 tempo 1-2-1-0 RPE 4','3×12 each RPE 5',
       '3×20 RPE 4','3×15 each tempo 2-1-1-0 RPE 4'],
 'Restore transverse abdominis and oblique function via anti-extension/anti-rotation loading.',
 'Full hip flexion without groin pain, no hernia bulge with moderate effort', 6),

('CORE_STRAIN_RTF', 'CORE_STRAIN', 'return_to_function',
 ARRAY['Plank','Side Plank','Romanian Deadlift',
       'Goblet Squat','Anti-Rotation Press','Cable Woodchop'],
 ARRAY['3×60s RPE 6','3×45s each RPE 6','3×10 tempo 3-1-1-0 RPE 6',
       '3×12 tempo 3-1-1-0 RPE 6','3×12 each RPE 6','3×12 each RPE 6'],
 'Progressive intra-abdominal pressure loading under neutral spine.',
 'Heavy lift pain-free, plank 60s, no inguinal discomfort with loaded hinge', 4),

-- ============================================================
-- NECK_TENSION — general tight neck / upper trap tension
-- Most common user complaint. No disc pathology, no radiculopathy.
-- Progressive overload: duration-based, not weight-based.
-- ============================================================
-- ============================================================
-- LUMB_L1L2 — Upper lumbar disc / facet (groin referral pattern)
-- ============================================================
('LUMB_L1L2_ACUTE', 'LUMB_L1L2', 'acute',
 ARRAY['Supine Knee-to-Chest Stretch','Diaphragmatic Breathing','Prone Press-Up (gentle)',
       'Pelvic Floor Activation','Supine Hip Flexor Stretch'],
 ARRAY['3×30s each side RPE 2','5×5 breath cycles RPE 1','3×8 hold 3s RPE 2',
       '3×10 hold 5s RPE 2','3×30s each side RPE 2'],
 'Decompress upper lumbar segments. No axial load. Restore normal breathing pattern and pelvic floor tone to reduce L1–L2 disc pressure.',
 'Groin referral centralizing; pain < 4/10 at rest; able to tolerate 20-min walking', 2),

('LUMB_L1L2_SUB', 'LUMB_L1L2', 'subacute',
 ARRAY['Bird Dog','Dead Bug','Glute Bridge','Side-Lying Hip Abduction',
       'Transverse Abdominis Activation','Standing Hip Flexion (light)'],
 ARRAY['3×10 each 5s hold RPE 4','3×10 each RPE 4','3×15 RPE 4',
       '3×20 RPE 3','3×10 10s hold RPE 3','3×15 each RPE 4'],
 'Restore deep core and hip flexor length. Upper lumbar facets respond well to hip stability work and anti-extension loading.',
 'Hip flexion pain-free, groin referral resolved, tolerate 60-min activity', 4),

('LUMB_L1L2_RTF', 'LUMB_L1L2', 'return_to_function',
 ARRAY['Goblet Squat (to 90°)','Romanian Deadlift','Pallof Press',
       'Cable Row (standing)','Hip Flexor Stretch with Load','Plank'],
 ARRAY['3×12 tempo 3-1-1-0 RPE 5','3×10 tempo 3-1-1-0 RPE 6',
       '3×12 each RPE 5','3×12 RPE 5','3×30s each RPE 4','3×45s RPE 5'],
 'Progressive loading through hip hinge and squat patterns. Monitor for groin referral during loading.',
 'Squat and hinge pain-free at 60% BW load; no groin referral during exercise or 24h after', 4),

('LUMB_L1L2_RTS', 'LUMB_L1L2', 'return_to_sport',
 ARRAY['Barbell Back Squat','Barbell Deadlift','Barbell Row',
       'Farmers Carry','Weighted Lunge','Power Clean (intermediate+)'],
 ARRAY['4×6 RPE 7','4×5 RPE 7','4×8 RPE 7',
       '3×30m RPE 6','3×10 each RPE 6','3×5 RPE 7'],
 'Return to full compound loading. Maintain neutral lumbar spine. Monitor upper lumbar extension pain under load.',
 'Compound lower body lifts at pre-injury loads pain-free for 3+ consecutive sessions', 4),

-- ============================================================
-- LUMB_L3L4 — L3–L4 disc herniation (quad weakness / medial knee referral)
-- ============================================================
('LUMB_L3L4_ACUTE', 'LUMB_L3L4', 'acute',
 ARRAY['Supine Pelvic Tilt','Prone Press-Up','Diaphragmatic Breathing',
       'Femoral Nerve Flossing','Supine Knee-to-Chest Stretch'],
 ARRAY['3×15 RPE 2','3×10 hold 3s RPE 2','3×5 min',
       '3×10 slow oscillations RPE 2','3×30s each RPE 2'],
 'McKenzie extension to centralize L3–L4 herniation. Femoral nerve mobilization for anterior thigh referral. No flexion loading.',
 'Anterior thigh / medial knee symptoms centralizing toward back; no knee buckling', 2),

('LUMB_L3L4_SUB', 'LUMB_L3L4', 'subacute',
 ARRAY['Bird Dog','Dead Bug','Side-Lying Clamshell','Terminal Knee Extension (TKE)',
       'Glute Bridge','Pallof Press'],
 ARRAY['3×10 each 5s hold RPE 4','3×10 each RPE 4','3×20 RPE 3',
       '3×15 each RPE 4','3×15 RPE 4','3×12 each RPE 5'],
 'Restore core stability and quad activation without disc flexion load. TKE rebuilds quad VMO without deep knee flexion — critical for L3–L4.',
 'Quad strength 4/5+ (able to do single-leg hold); no medial knee numbness; pain < 3/10 with walking', 4),

('LUMB_L3L4_RTF', 'LUMB_L3L4', 'return_to_function',
 ARRAY['Leg Press (limited range)','Romanian Deadlift','Step-Up',
       'Goblet Squat (to 90°)','Anti-Rotation Press','Cable Pull-Through'],
 ARRAY['3×12 to 90° RPE 5','3×10 RPE 6','3×10 each RPE 5',
       '3×12 RPE 5','3×12 each RPE 5','3×15 RPE 5'],
 'Restore quad and posterior chain strength under load. Leg press with limited ROM avoids deep flexion loading on L3–L4.',
 'Step-up single-leg pain-free; quad strength 5/5; no patellar reflex asymmetry', 4),

('LUMB_L3L4_RTS', 'LUMB_L3L4', 'return_to_sport',
 ARRAY['Barbell Back Squat','Barbell Deadlift','Bulgarian Split Squat',
       'Barbell Row','Jump Squat (advanced)','Farmers Carry'],
 ARRAY['4×5 RPE 7','4×5 RPE 7','3×8 each RPE 6',
       '4×8 RPE 7','3×5 RPE 7','3×30m RPE 6'],
 'Return to full lower body loading including bilateral and unilateral compound work. Confirm patellar reflex bilaterally before loading quad-dominant patterns.',
 'Bilateral squat and deadlift at pre-injury loads; equal quad output bilaterally; pain-free for 3+ sessions', 4),

-- ============================================================
-- SACR_S3S5 — Coccyx / pelvic floor (MD required)
-- Upper body and isometric focus throughout. No lower body loading.
-- ============================================================
('SACR_S3S5_ACUTE', 'SACR_S3S5', 'acute',
 ARRAY['Diaphragmatic Breathing (90-90 position)','Pelvic Floor Relaxation',
       'Supine Knee-to-Chest Stretch','Gentle Rocking on Hands and Knees',
       'Upper Body Range of Motion'],
 ARRAY['5×5 breath cycles RPE 1','3×60s RPE 1','3×30s RPE 1',
       '3×60s gentle oscillation RPE 1','2×10 each RPE 2'],
 'Reduce coccyx compression: no sitting on hard surfaces, no lower body loading. Diaphragmatic breathing to restore pelvic floor resting tone without contraction. Physician clearance required.',
 'Able to sit on cushion 10 min without pain escalation; no worsening bladder urgency', 2),

('SACR_S3S5_SUB', 'SACR_S3S5', 'subacute',
 ARRAY['Seated Upper Body Exercise (cushioned)','Chest Press (dumbbell, reclined)',
       'Dumbbell Row (supported on bench)','Lateral Raise','Face Pull (band)',
       'Pelvic Floor Activation (gentle)'],
 ARRAY['3×12 RPE 4','3×12 RPE 4','3×12 each RPE 4',
       '3×15 RPE 4','3×15 RPE 4','3×10 hold 5s RPE 2'],
 'Upper body strength work in positions that avoid coccyx compression. Supported bench work sidesteps sitting load.',
 'Coccyx pain < 3/10 with supported bench exercises; pelvic floor activation pain-free', 4),

('SACR_S3S5_RTF', 'SACR_S3S5', 'return_to_function',
 ARRAY['Standing Overhead Press','Pull-Down (cable)','Plank (on elbows)',
       'Pallof Press','Standing Cable Row','Side Plank'],
 ARRAY['3×10 RPE 5','3×12 RPE 5','3×45s RPE 5',
       '3×12 each RPE 5','3×12 RPE 5','3×30s each RPE 5'],
 'Standing and prone-isometric upper body loading. Avoid any exercise requiring sitting on hard surface or spinal compression through the sacrum.',
 'Standing compound upper body movements pain-free; plank 45s without pelvic floor discomfort', 4),

('SACR_S3S5_RTS', 'SACR_S3S5', 'return_to_sport',
 ARRAY['Barbell Press','Pull-Up / Chin-Up','Trap Bar Deadlift (pain-free only)',
       'Single-Leg Romanian Deadlift','Farmers Carry','Box Step-Up'],
 ARRAY['4×6 RPE 7','3×8 RPE 7','3×8 RPE 6',
       '3×10 each RPE 6','3×30m RPE 6','3×10 each RPE 6'],
 'Return to full compound loading with physician clearance. Coccyx loading via sitting permitted. Monitor for perineal symptoms.',
 'Pain-free sitting 60+ min; full lower body loading without pelvic floor symptoms; physician cleared', 4),

-- ============================================================
-- HAND_PAIN — Hand pain / carpal tunnel / wrist pain
-- ============================================================
('HAND_PAIN_ACUTE', 'HAND_PAIN', 'acute',
 ARRAY['Median Nerve Gliding','Wrist Tendon Gliding','Finger Extension Stretch',
       'Diaphragmatic Breathing (reduce thoracic outlet tension)','Wrist Neutral Resting Splint Use'],
 ARRAY['3×10 each position RPE 2','3×10 sequences RPE 2','3×30s RPE 2',
       '3×5 min','As needed during rest'],
 'Restore median nerve mobility. Wrist tendon gliding restores flexor/extensor independence. Avoid any wrist flexion or extension loading.',
 'Thumb/finger paresthesia improving; Phalen test negative; grip strength > 50% contralateral', 2),

('HAND_PAIN_SUB', 'HAND_PAIN', 'subacute',
 ARRAY['Wrist Flexion Stretch','Wrist Extension Stretch','Putty Grip Squeeze',
       'Wrist Radial/Ulnar Deviation','Forearm Supination/Pronation',
       'Median Nerve Flossing'],
 ARRAY['3×30s each direction RPE 2','3×30s RPE 2','3×10 full grip RPE 3',
       '3×15 each direction RPE 3','3×15 each RPE 3','3×10 oscillations RPE 2'],
 'Restore wrist ROM and tendon gliding. Putty grip rebuilds grip strength without wrist compression.',
 'Grip dynamometer > 70% contralateral; wrist ROM within 80% of contralateral; no night paresthesia', 4),

('HAND_PAIN_RTF', 'HAND_PAIN', 'return_to_function',
 ARRAY['Dead Hang (passive grip loading)','Wrist Curl (light)','Reverse Wrist Curl',
       'Towel Pull-Up (grip focus)','Farmers Carry (light)','Plate Pinch'],
 ARRAY['3×15s RPE 4','3×15 light RPE 4','3×15 RPE 4',
       '3×5 RPE 5','3×30m RPE 5','3×30s each RPE 5'],
 'Introduce grip loading progressively. Farmer carry and dead hang build functional grip endurance without wrist joint compression.',
 'Grip strength ≥ 85% contralateral; dead hang 15s pain-free; no night symptoms for 2 weeks', 4),

('HAND_PAIN_RTS', 'HAND_PAIN', 'return_to_sport',
 ARRAY['Barbell Row','Pull-Up / Chin-Up','Barbell Bench Press',
       'Deadlift (double overhand)','Olympic Lifting (hook grip)','Farmers Carry (heavy)'],
 ARRAY['4×8 RPE 7','3×8 RPE 7','4×8 RPE 7',
       '4×5 RPE 7','3×5 RPE 7','3×30m RPE 7'],
 'Return to full grip-loaded compound movements. Monitor for thenar atrophy or nocturnal paresthesia as signs of carpal tunnel recurrence.',
 'Grip strength equal bilaterally; full barbell pull work pain-free for 3+ sessions; no paresthesia', 4),

-- ============================================================
-- HIP_FRACTURE — Hip / femoral neck fracture (MD required, non-weight-bearing until cleared)
-- Physician clearance is mandatory. Upper body only until cleared.
-- ============================================================
('HIP_FRACTURE_ACUTE', 'HIP_FRACTURE', 'acute',
 ARRAY['Seated Upper Body Exercise','Chest Press (dumbbell, seated)','Shoulder Press (seated)',
       'Lat Pull-Down (seated)','Bicep Curl','Tricep Extension',
       'Diaphragmatic Breathing'],
 ARRAY['3×12 RPE 4','3×12 RPE 4','3×12 RPE 4',
       '3×12 RPE 4','3×12 RPE 4','3×12 RPE 4','3×5 min'],
 'Non-weight-bearing upper body only. Physician clearance required before any lower body loading. Maintain upper body strength and cardiovascular baseline during recovery.',
 'Physician x-ray confirmation of fracture healing; cleared for weight-bearing', 6),

('HIP_FRACTURE_SUB', 'HIP_FRACTURE', 'subacute',
 ARRAY['Partial Weight-Bearing Gait (physio-guided)','Standing Hip Abduction (wall support)',
       'Seated Knee Extension','Upper Body Cable Row','Chest Press (machine)',
       'Shoulder Press (machine)'],
 ARRAY['Physio-guided gait program','3×15 each RPE 3','3×15 RPE 4',
       '3×12 RPE 5','3×12 RPE 5','3×12 RPE 5'],
 'Progressive weight-bearing guided by physician/physio. Upper body strength continues. Introduce non-impact hip muscle activation to prevent atrophy.',
 'Full weight-bearing without assistive device; hip abductor strength 3/5+ bilaterally', 4),

('HIP_FRACTURE_RTF', 'HIP_FRACTURE', 'return_to_function',
 ARRAY['Step-Up (low step)','Mini Squat (partial ROM)','Hip Abduction Machine',
       'Glute Bridge','Romanian Deadlift (light)','Leg Press (low load, limited ROM)'],
 ARRAY['3×10 each RPE 5','3×12 to 60° RPE 5','3×20 RPE 4',
       '3×15 RPE 4','3×10 RPE 5','3×12 to 90° RPE 5'],
 'Progressive lower body loading under physician clearance. Build glute and quad strength to restore functional gait and single-leg stability.',
 'Single-leg stand 10s; step-up pain-free; Trendelenburg test negative', 4),

('HIP_FRACTURE_RTS', 'HIP_FRACTURE', 'return_to_sport',
 ARRAY['Barbell Back Squat','Barbell Deadlift','Bulgarian Split Squat',
       'Lateral Lunge','Box Jump (advanced, physician cleared)','Farmers Carry'],
 ARRAY['4×5 RPE 7','4×5 RPE 7','3×8 each RPE 7',
       '3×10 each RPE 6','3×5 RPE 7','3×30m RPE 7'],
 'Return to full bilateral and unilateral lower body loading with physician clearance. Bone density monitoring recommended for stress fracture history.',
 'Compound lower body lifts at 90%+ pre-injury loads; DEXA scan cleared; pain-free for 4+ weeks', 6),

-- ============================================================
-- FOOT_FRACTURE — Metatarsal / foot fracture (MD required, non-weight-bearing)
-- Upper body only until physician-cleared for weight-bearing.
-- ============================================================
('FOOT_FRACTURE_ACUTE', 'FOOT_FRACTURE', 'acute',
 ARRAY['Seated Upper Body Exercise','Chest Press (dumbbell, seated)','Lat Pull-Down (seated)',
       'Shoulder Press (seated)','Bicep Curl','Tricep Extension','Ankle Pump (non-weight-bearing)'],
 ARRAY['3×12 RPE 4','3×12 RPE 4','3×12 RPE 4',
       '3×12 RPE 4','3×12 RPE 4','3×12 RPE 4','3×30s RPE 1'],
 'Complete non-weight-bearing. Upper body strength maintenance only. Ankle pumps prevent DVT and maintain calf muscle tone.',
 'Physician clearance for partial weight-bearing; imaging confirms fracture healing', 4),

('FOOT_FRACTURE_SUB', 'FOOT_FRACTURE', 'subacute',
 ARRAY['Partial Weight-Bearing Gait (physio-guided)','Ankle Dorsiflexion/Plantarflexion',
       'Towel Toe Curls','Calf Raise (seated, no impact)','Upper Body Cable Work','Chest Press (machine)'],
 ARRAY['Physio-guided program','3×15 each direction RPE 2','3×20 RPE 2',
       '3×15 RPE 3','3×12 RPE 5','3×12 RPE 5'],
 'Restore foot intrinsic muscle strength and ankle ROM with minimal ground-reaction force. Seated calf raise rebuilds Achilles load capacity.',
 'Full weight-bearing in supportive footwear; toe dorsiflexion ≥ 70% contralateral; no point tenderness on palpation', 4),

('FOOT_FRACTURE_RTF', 'FOOT_FRACTURE', 'return_to_function',
 ARRAY['Double-Leg Calf Raise','Step-Up (low step)','Goblet Squat (heels elevated)',
       'Romanian Deadlift','Lateral Band Walk','Balance Board Single-Leg Hold'],
 ARRAY['3×15 RPE 4','3×10 each RPE 5','3×12 RPE 5',
       '3×10 RPE 5','3×20 each RPE 4','3×30s each RPE 4'],
 'Restore lower extremity loading tolerance progressively. Heels-elevated squat reduces metatarsal dorsiflexion demand. Balance training restores proprioception.',
 'Double-leg calf raise 3×15 pain-free; single-leg balance 30s; stair descent pain-free', 4),

('FOOT_FRACTURE_RTS', 'FOOT_FRACTURE', 'return_to_sport',
 ARRAY['Barbell Back Squat','Barbell Deadlift','Single-Leg Calf Raise',
       'Box Jump','Sprint / Agility (sport-specific)','Farmers Carry'],
 ARRAY['4×5 RPE 7','4×5 RPE 7','3×12 RPE 6',
       '3×5 RPE 7','Progressive distance/speed','3×30m RPE 7'],
 'Return to full impact loading. Single-leg calf raise must be pain-free before jumping. Gradual return to running via walk-run protocol.',
 'Single-leg calf raise 3×12 pain-free; 5-minute continuous run pain-free; compound lifts at pre-injury loads', 4),

-- ============================================================
('NECK_TENSION_ACUTE', 'NECK_TENSION', 'acute',
 ARRAY['Diaphragmatic Breathing','Upper Trap Stretch','Levator Scapulae Stretch',
       'Chin Tuck (Cervical Retraction)','Cervical Side-Bend Stretch',
       'Suboccipital Release (Self-Massage)'],
 ARRAY['5×5 breath cycles RPE 1','3×30s each side RPE 2','3×30s each side RPE 2',
       '3×10 hold 5s RPE 2','3×30s each side RPE 2','5 min RPE 1'],
 'Calm hyperactive upper traps and levator scapulae. Restore normal breathing pattern to reduce accessory muscle overuse. No loading of cervical spine.',
 'Pain ≤3/10 at rest, able to hold chin tuck 10s without shaking, full passive cervical ROM', 2),

('NECK_TENSION_SUB', 'NECK_TENSION', 'subacute',
 ARRAY['Chin Tuck with Nod','Deep Cervical Flexor Endurance Hold',
       'Scapular Retraction','Band Pull-Apart','Serratus Wall Slide',
       'Thoracic Extension Over Foam Roller','Dead Bug'],
 ARRAY['3×10 hold 8s RPE 3','3×60s RPE 3','3×15 hold 3s RPE 3',
       '3×15 RPE 3','3×10 RPE 3','3×60s RPE 2','3×10 each RPE 3'],
 'Activate deep cervical flexors to offload upper traps. Build scapular stability and thoracic mobility. No axial loading.',
 'DCF hold 60s without tremor, scapular retraction 5s hold pain-free, pain ≤2/10 with exercise', 4),

('NECK_TENSION_RTF', 'NECK_TENSION', 'return_to_function',
 ARRAY['Isometric Neck Flexion','Isometric Neck Extension',
       'Isometric Lateral Neck Resistance','Face Pull (Band)','Prone Y-T-W',
       'Cable Row (Low)','Dumbbell Shrug (light — scapular control focus)'],
 ARRAY['3×10 hold 10s RPE 4','3×10 hold 10s RPE 4','3×10 hold 8s each side RPE 4',
       '3×15 RPE 4','3×12 each RPE 4','3×12 tempo 2-1-2-0 RPE 5',
       '3×12 full ROM slow RPE 4'],
 'Introduce controlled isometric cervical loading. Build posterior chain endurance (rhomboids, mid-trap, lower trap) to unload neck at rest. No axial compression.',
 'Isometric neck hold 10s × 10 reps pain-free, compound rows without neck recruitment, sustained posture 60 min without >3/10 tension', 4),

('NECK_TENSION_RTS', 'NECK_TENSION', 'return_to_sport',
 ARRAY['Barbell Romanian Deadlift (neck-neutral cue)','Cable Face Pull',
       'Dumbbell Row (neutral grip)','Overhead Press (if pain-free — strict form)',
       'Nordic Hamstring Curl','Farmer Carry (light — cervical endurance)'],
 ARRAY['4×6 tempo 3-1-1-0 RPE 6 — maintain neutral cervical spine throughout',
       '3×15 RPE 5','4×10 each RPE 6','3×10 RPE 6 — stop if neck tension recruits',
       '3×6 eccentric RPE 6','3×30m RPE 5 — head neutral, eyes forward'],
 'Return to full compound loading with cervical endurance and neutral spine maintained under load. Monitor for upper trap substitution patterns.',
 'Compound deadlift and row at pre-injury loads pain-free, no neck tension >2/10 during or 24h post-workout', 4)

ON CONFLICT (protocol_id) DO UPDATE SET
  exercise_names       = EXCLUDED.exercise_names,
  set_rep_prescription = EXCLUDED.set_rep_prescription,
  clinical_goals       = EXCLUDED.clinical_goals,
  progression_criteria = EXCLUDED.progression_criteria,
  weeks_typical        = EXCLUDED.weeks_typical;


-- ============================================================
-- VERIFY — run after migration to confirm coverage
-- ============================================================
SELECT
  ic.display_name,
  rp.rehab_phase,
  array_length(rp.exercise_names, 1)            AS exercises,
  array_length(rp.set_rep_prescription, 1)      AS prescriptions,
  rp.weeks_typical,
  rp.clinical_goals
FROM rehab_protocols rp
JOIN injury_catalog ic ON rp.catalog_id = ic.catalog_id
ORDER BY ic.body_region, rp.catalog_id, rp.rehab_phase;
