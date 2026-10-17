-- ============================================================
-- EVIDENCE-BASED CATALOG UPDATE (2026-09-22)
-- Run AFTER rehab_protocols.sql. Idempotent; no deletes.
--
-- Sources: Schoenfeld 2015/2016/2017/2021 (tempo, rest, load, volume);
-- Robinson 2024 (proximity to failure); Coleman 2024 (deloads);
-- Silbernagel 2007 / Smith 2017 (pain-monitoring model);
-- Malliaras 2013 / Beyer 2015 (heavy slow resistance for tendinopathy);
-- Rio 2015 (isometrics for tendon pain); Kjaer 2017 / Jull 2009
-- (cervical radiculopathy: strengthening + deep neck flexor training);
-- Cook & Purdam 2009 (tendinopathy continuum); Saragiotto 2016 /
-- Owen 2020 (LBP: general strengthening ≈ specific core work).
-- ============================================================

-- ------------------------------------------------------------
-- 1. Biomechanical scoring corrections
--    Loaded arms overhead compress the cervical spine and drive
--    cervical extension; scores were inconsistent (Arnold press = 1,
--    barbell OHP = 7). Normalise so injury caps actually fire.
-- ------------------------------------------------------------
UPDATE exercises SET cervical_load = 7, shoulder_load = 8, axial_compression = GREATEST(axial_compression, 6)
 WHERE movement_pattern = 'overhead_press' AND name !~* 'landmine';
UPDATE exercises SET cervical_load = 3, shoulder_load = 5, axial_compression = 4
 WHERE movement_pattern = 'overhead_press' AND name ~* 'landmine';
UPDATE exercises SET cervical_load = 8
 WHERE name ~* '(pike push|handstand)';
UPDATE exercises SET cervical_load = 5, shoulder_load = 7
 WHERE name ~* 'overhead tricep';
-- Vertical pulling: arms overhead + cervical extension under load
UPDATE exercises SET cervical_load = GREATEST(cervical_load, 4), shoulder_load = GREATEST(shoulder_load, 6)
 WHERE movement_pattern = 'pull'
   AND name ~* '(pull-up|pull up|chin-up|pulldown|pull-down|overhead reach|pull-apart overhead|scapular pull)';
UPDATE exercises SET cervical_load = 6, shoulder_load = 8 WHERE name ~* 'overhead squat';
UPDATE exercises SET cervical_load = 6, shoulder_load = 7 WHERE name ~* 'overhead carry';
-- Bar-on-traps / front-rack / heavy grip carries load the upper trap–cervical complex
UPDATE exercises SET cervical_load = GREATEST(cervical_load, 4) WHERE name ~* '^(front squat|good morning|zercher)';
UPDATE exercises SET cervical_load = GREATEST(cervical_load, 4)
 WHERE exercise_type = 'strength' AND movement_pattern = 'carry' AND name !~* 'overhead';
UPDATE exercises SET cervical_load = GREATEST(cervical_load, 5), shoulder_load = GREATEST(shoulder_load, 5)
 WHERE name ~* '(shrug|upright row)';
UPDATE exercises SET cervical_load = GREATEST(cervical_load, 4) WHERE name ~* '(crunch|sit-up|situp)';

-- ------------------------------------------------------------
-- 2. Deprecate tempo / paused / explosive clones (653 rows).
--    Rep tempo from ~0.5 s to 8 s produces equivalent hypertrophy
--    (Schoenfeld 2015); the clones only dilute the 150-name AI catalog
--    window and produce nonsense like "Kettlebell Swing – 3-1-3 Tempo".
--    Rows are kept (FKs from logs/contraindications); the app filters
--    on stage IS NULL.
-- ------------------------------------------------------------
UPDATE exercises SET stage = 'deprecated_variant'
 WHERE name ~ ' – ([0-9X]-[0-9]-[0-9X]( Tempo)?|Explosive|Paused.*)$'
   AND stage IS NULL;

-- ------------------------------------------------------------
-- 3. Rehab rows carried the wrong body_region (e.g. ankle → "abdominal")
-- ------------------------------------------------------------
UPDATE exercises SET body_region = CASE split_part(exercise_id, '_', 2)
   WHEN 'ANKLE' THEN 'ankle'       WHEN 'FOOT' THEN 'foot'          WHEN 'ACH' THEN 'achilles'
   WHEN 'LUMBAR' THEN 'lower_back' WHEN 'LUMB' THEN 'lower_back'
   WHEN 'QUADRICEP' THEN 'knee'    WHEN 'KNEE' THEN 'knee'          WHEN 'HAMSTRING' THEN 'hamstring'
   WHEN 'HIP' THEN 'hip'           WHEN 'CERVICAL' THEN 'cervical'  WHEN 'CERV' THEN 'cervical'
   WHEN 'NECK' THEN 'cervical'     WHEN 'THORACIC' THEN 'thoracic'  WHEN 'SHOULDER' THEN 'shoulder'
   WHEN 'SHLDR' THEN 'shoulder'    WHEN 'BICEP' THEN 'elbow'        WHEN 'ELBOW' THEN 'elbow'
   WHEN 'FOREARM' THEN 'elbow'     WHEN 'WRIST' THEN 'wrist'        WHEN 'ABDOMEN' THEN 'abdominal'
   ELSE body_region END
 WHERE exercise_id LIKE 'REHAB_%';

-- ------------------------------------------------------------
-- 4. Evidence-based default prescriptions for the 878 rows without one
-- ------------------------------------------------------------
UPDATE exercises SET
  default_sets = CASE WHEN exercise_type = 'plyometric' THEN 4 WHEN exercise_type = 'mobility' THEN 2 ELSE 3 END,
  default_reps_or_duration = CASE
    WHEN exercise_type = 'strength' AND movement_pattern IN ('squat','hinge','push','pull','lunge','overhead_press') THEN '6-10 (1-3 RIR)'
    WHEN exercise_type = 'strength' AND movement_pattern = 'carry' THEN '30-40 m'
    WHEN exercise_type = 'strength' AND movement_pattern IN ('rotation','anti_rotation') THEN '10-12 each side'
    WHEN exercise_type = 'strength' THEN '8-15 (0-2 RIR)'
    WHEN exercise_type = 'isometric' THEN '30-45 s'
    WHEN exercise_type = 'plyometric' THEN '5 (full recovery)'
    WHEN exercise_type = 'mobility' THEN '10 slow reps'
    ELSE '10-15 (pain ≤3/10)' END
 WHERE default_sets IS NULL OR default_reps_or_duration IS NULL;

-- ------------------------------------------------------------
-- 5. Injury catalog restrictions
--    Cervical radiculopathy: rows/pressing below shoulder height are
--    therapeutic (Kjaer 2017); only overhead loading, heavy carries
--    (trap/cervical compression) are blocked. Patellar/PFP: loaded
--    squatting IS the treatment (Cook & Purdam); block running only.
-- ------------------------------------------------------------
UPDATE injury_catalog SET
  blocked_movement_patterns = ARRAY['overhead_press','carry'],
  safe_movement_patterns    = ARRAY['lower_body','isometric_stability','mobility','pull','push']
 WHERE catalog_id IN ('CERV_C3C4','CERV_C5','CERV_C6','CERV_C7','CERV_C8');
UPDATE injury_catalog SET
  blocked_movement_patterns = ARRAY['gait_locomotion'],
  safe_movement_patterns    = ARRAY['upper_body','isometric_stability','anti_rotation','squat','hinge']
 WHERE catalog_id IN ('KNEE_PATELLA','KNEE_PAIN');
UPDATE injury_catalog SET
  blocked_movement_patterns = ARRAY['overhead_press'],
  safe_movement_patterns    = ARRAY['lower_body','isometric_stability','anti_rotation','pull']
 WHERE catalog_id IN ('SHLDR_IMPINGE','SHOULDER_PAIN','SHLDR_RC');
UPDATE "Injuries" SET restricted_movements = 'overhead_press|carry' WHERE injury_id IN ('INJ242','INJ243');

-- ------------------------------------------------------------
-- 6. Recovery windows & progression rules
--    Muscles recover in 48–72 h; ≥2×/week frequency per muscle
--    (Schoenfeld 2016). Deep neck flexor work tolerates 3×/week (Jull).
-- ------------------------------------------------------------
UPDATE muscle_recovery_windows SET min_recovery_hours = 48, optimal_frequency_per_week = 2 WHERE muscle IN ('quadriceps','hamstrings','glutes');
UPDATE muscle_recovery_windows SET min_recovery_hours = 72, optimal_frequency_per_week = 2 WHERE muscle = 'lower_back';
UPDATE muscle_recovery_windows SET min_recovery_hours = 48, optimal_frequency_per_week = 3 WHERE muscle = 'neck';
UPDATE progression_rules SET max_pain_during = 5, max_pain_after_24h = 3 WHERE rehab_phase = 'return_to_function' AND severity = 'mild';
UPDATE progression_rules SET max_pain_during = 4, max_pain_after_24h = 3 WHERE rehab_phase = 'return_to_function' AND severity = 'moderate';
UPDATE progression_rules SET max_pain_during = 4 WHERE rehab_phase = 'return_to_sport' AND severity = 'mild';
UPDATE progression_rules SET rationale = COALESCE(rationale, '') ||
  ' Pain-monitoring model (Silbernagel 2007; Smith 2017): pain up to 5/10 during loading that returns to baseline within 24 h is acceptable in later phases.'
 WHERE rehab_phase IN ('return_to_function','return_to_sport') AND COALESCE(rationale,'') NOT LIKE '%Pain-monitoring model%';

-- ------------------------------------------------------------
-- 7. Rehab exercises referenced by protocols but absent from the catalog
-- ------------------------------------------------------------
INSERT INTO exercises (exercise_id, name, primary_muscle, movement_pattern, equipment, exercise_type, is_rehab, is_prehab,
  body_region, rehab_phase, split_focus, joint_load_score, stability_score, fatigue_index, max_weekly_frequency,
  cervical_load, lumbar_load, axial_compression, stability_demand, impact_load, shoulder_load, balance_complexity,
  default_sets, default_reps_or_duration, clinical_notes) VALUES
('REHAB_NEW_001','Median Nerve Flossing','median_nerve','mobility','Bodyweight','mobility',true,false,'cervical','acute','rehab',1,1,1,7,1,0,0,1,0,1,0,3,'10 slow oscillations','Neural mobilisation (slider, not tensioner): extend wrist/elbow while side-bending the neck toward the arm, then reverse. Never provoke tingling beyond a mild pull. Coppieters 2008.'),
('REHAB_NEW_002','Radial Nerve Flossing','radial_nerve','mobility','Bodyweight','mobility',true,false,'cervical','acute','rehab',1,1,1,7,1,0,0,1,0,1,0,3,'10 slow oscillations','Shoulder depressed, elbow extended, wrist flexed; side-bend neck away then toward. Slider technique for C7 radicular symptoms.'),
('REHAB_NEW_003','Ulnar Nerve Flossing','ulnar_nerve','mobility','Bodyweight','mobility',true,false,'cervical','acute','rehab',1,1,1,7,1,0,0,1,0,1,0,3,'10 slow oscillations','"OK-sign to face" slider with elbow flexion/extension. Used for C8 radiculopathy and cubital tunnel symptoms.'),
('REHAB_NEW_004','Sciatic Nerve Flossing','sciatic_nerve','mobility','Bodyweight','mobility',true,false,'lower_back','acute','rehab',1,1,1,7,0,1,0,1,0,0,0,3,'10 slow oscillations','Seated slump slider: extend knee + dorsiflex while looking up, flex while looking down. Reduces neural mechanosensitivity in radicular LBP.'),
('REHAB_NEW_005','Doorway Pec Stretch','pectoralis_major','mobility','Bodyweight','mobility',true,true,'shoulder','subacute','rehab',1,1,1,7,1,1,0,1,0,3,0,2,'30 s each side','Forearm on door frame at 90°, gentle lean. Keep scapula retracted. Stop at mild stretch — no anterior shoulder pinch.'),
('REHAB_NEW_006','Triceps Stretch','triceps','mobility','Bodyweight','mobility',true,true,'elbow','acute','rehab',1,1,1,7,2,0,0,1,0,3,0,2,'30 s each side','Overhead reach only to comfortable range; with cervical radiculopathy perform against a wall to avoid loading the neck.'),
('REHAB_NEW_007','Isometric Shoulder Adduction','pectoralis_major','isometric_stability','Bodyweight','isometric',true,false,'shoulder','acute','rehab',1,1,1,7,1,1,0,1,0,2,0,3,'10 × 5 s hold','Squeeze a folded towel between elbow and ribs at 30–50% effort. Pain-free analgesic isometric for pec/subscapularis (Rio 2015).'),
('REHAB_NEW_008','Supine Shoulder AROM','deltoids','mobility','Bodyweight','mobility',true,false,'shoulder','acute','rehab',1,1,1,7,1,1,0,1,0,2,0,3,'10 each direction','Gravity-assisted flexion/abduction lying supine, wand optional. Restores ROM without cuff load.'),
('REHAB_NEW_009','Elbow Flexion-Extension AROM','biceps_brachii','mobility','Bodyweight','mobility',true,false,'elbow','acute','rehab',1,1,1,7,0,0,0,1,0,1,0,3,'20 reps','Active pain-free bend/straighten. Prevents post-immobilisation stiffness.'),
('REHAB_NEW_010','Finger Extension (Band)','extensor_digitorum','isometric_stability','Resistance Band','rehab',true,true,'wrist','acute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'15 reps','Open the hand against a light band. Balances flexor dominance; hand intrinsic re-activation for C8/ulnar symptoms.'),
('REHAB_NEW_011','Finger Tendon Gliding','flexor_digitorum','mobility','Bodyweight','mobility',true,false,'wrist','acute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'10 each position','Straight → hook → fist → tabletop → straight-fist sequence. Maintains flexor tendon excursion after wrist/hand injury.'),
('REHAB_NEW_012','Grip Strengthening (Putty)','forearm_flexors','isometric_stability','Bodyweight','rehab',true,true,'wrist','subacute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'20 squeezes','Sub-maximal grip endurance. Progress putty resistance only when pain ≤3/10 during and after.'),
('REHAB_NEW_013','Wrist AROM Flexion-Extension','wrist_flexors','mobility','Bodyweight','mobility',true,false,'wrist','acute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'10 each direction','Active pain-free wrist motion, forearm supported. No load.'),
('REHAB_NEW_014','Wrist Circles','wrist_flexors','mobility','Bodyweight','mobility',true,false,'wrist','acute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'10 each direction','Gentle circumduction to restore multi-planar ROM.'),
('REHAB_NEW_015','Dumbbell Wrist Curl','wrist_flexors','pull','Dumbbell','rehab',true,true,'wrist','subacute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'15 reps (3 s lower)','Forearm supported on thigh/bench. Heavy-slow-resistance style loading for flexor tendinopathy (medial elbow).'),
('REHAB_NEW_016','Dumbbell Reverse Wrist Curl','wrist_extensors','pull','Dumbbell','rehab',true,true,'wrist','subacute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'15 reps (3 s lower)','Extensor loading for lateral epicondylalgia — progress load, not reps (Malliaras 2013).'),
('REHAB_NEW_017','Reverse Curl','brachioradialis','pull','Dumbbell','strength',false,true,'elbow','return_to_function','pull',1,1,2,3,1,1,0,2,0,2,0,3,'12 reps','Pronated-grip curl. Loads wrist extensors through the elbow — bridge from eccentric wrist work to full pulling.'),
('REHAB_NEW_018','Dumbbell Bicep Curl','biceps_brachii','pull','Dumbbell','strength',false,false,'elbow',NULL,'pull',1,1,2,3,1,1,0,2,0,2,0,3,'8-12','Standard supinated curl; full ROM, controlled eccentric.'),
('REHAB_NEW_019','Seated Calf Raise','soleus','squat','Machine','rehab',true,true,'ankle','acute','rehab',1,1,1,7,0,1,0,1,0,0,0,3,'15-20 reps','Bent-knee plantarflexion targets soleus (main force producer in running). Low impact, safe in acute calf/Achilles rehab.'),
('REHAB_NEW_020','Standing Calf Raise','gastrocnemius','squat','Bodyweight','rehab',true,true,'ankle','subacute','rehab',1,1,1,7,0,1,1,2,1,0,1,3,'15-20 reps','Bilateral heel raise, full ROM off a step. Progress to single-leg, then load.'),
('REHAB_NEW_021','Leg Press','quadriceps','squat','Machine','strength',false,false,'knee',NULL,'lower',2,1,3,2,1,4,2,2,1,1,0,3,'8-12','Supported bilateral knee/hip extension. Useful for graded quad loading when free-weight squats are not yet tolerated.'),
('REHAB_NEW_022','Single-Leg Leg Press','quadriceps','squat','Machine','rehab',true,true,'knee','return_to_function','rehab',2,1,3,3,1,4,2,3,1,1,0,3,'10-12 each','Unilateral quad loading to address limb-symmetry deficits after ACL/meniscus injury.'),
('REHAB_NEW_023','Jump Rope','gastrocnemius','gait_locomotion','Bodyweight','plyometric',false,true,'ankle','return_to_sport','rehab',2,2,2,3,1,2,1,3,6,1,3,3,'60 s','Low-amplitude reactive plyometric. Introduce impact at 2×/week once single-leg calf raise ≥25 reps pain-free.'),
('REHAB_NEW_024','Agility Ladder','quadriceps','gait_locomotion','Bodyweight','plyometric',false,true,'ankle','return_to_sport','rehab',2,2,2,3,1,2,1,4,5,1,5,4,'30 s','Multi-directional footwork at sub-maximal speed; build toward change-of-direction.'),
('REHAB_NEW_025','Change of Direction Drill','quadriceps','gait_locomotion','Bodyweight','plyometric',false,true,'knee','return_to_sport','rehab',3,3,3,2,1,3,2,5,7,1,6,4,'5 reps each','Planned 45–90° cuts at 70% → 100% speed. Clear only when hop-test LSI ≥ 90%.'),
('REHAB_NEW_026','Bosu Balance (Bilateral)','peroneals','isometric_stability','Bosu','rehab',true,true,'ankle','subacute','rehab',1,2,1,7,0,1,0,5,0,0,5,3,'60 s','Unstable-surface proprioception after ankle sprain. Eyes open → eyes closed progression.'),
('REHAB_NEW_027','Heel-to-Toe Walk','tibialis_anterior','gait_locomotion','Bodyweight','rehab',true,false,'ankle','subacute','rehab',1,2,1,7,0,1,0,4,1,0,4,3,'20 m','Tandem gait for ankle proprioception and balance.'),
('REHAB_NEW_028','Banded Ankle Four-Way','peroneals','isometric_stability','Resistance Band','rehab',true,true,'ankle','subacute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'15 each direction','Dorsiflexion, plantarflexion, inversion, eversion against band. Eversion is the priority after lateral sprain (peroneal ATFL synergist).'),
('REHAB_NEW_029','Banded Dorsiflexion','tibialis_anterior','isometric_stability','Resistance Band','rehab',true,true,'ankle','subacute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'20 reps','Anterior compartment strengthening for MTSS.'),
('REHAB_NEW_030','Isometric Plantarflexion','gastrocnemius','isometric_stability','Bodyweight','isometric',true,false,'ankle','acute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'10 × 5 s hold','Push into a wall/band without movement. Analgesic tendon isometric.'),
('REHAB_NEW_031','Isometric Ankle Eversion','peroneals','isometric_stability','Bodyweight','isometric',true,false,'ankle','acute','rehab',1,1,1,7,0,0,0,1,0,0,0,3,'10 × 5 s hold','Outer foot against a wall. Early peroneal activation post-sprain.'),
('REHAB_NEW_032','Scalene Stretch','scalenes','mobility','Bodyweight','mobility',true,true,'cervical','subacute','rehab',1,1,1,7,2,0,0,1,0,0,0,2,'30 s each side','Hand anchors clavicle, side-bend + slight rotation away. Gentle — never tension symptomatic nerve roots.'),
('REHAB_NEW_033','Towel Calf Stretch','gastrocnemius','mobility','Bodyweight','mobility',true,false,'ankle','acute','rehab',1,1,1,7,0,0,0,1,0,0,0,2,'30 s','Long-sitting, towel around forefoot, gentle pull. Pain-free only.'),
('REHAB_NEW_034','Foam Roll Calf','gastrocnemius','mobility','Foam Roller','mobility',true,true,'ankle','acute','rehab',1,1,1,7,0,1,0,1,0,0,0,1,'60 s each','Self-myofascial release; short-term ROM gain, no effect on performance (Wiewelhove 2019).'),
('REHAB_NEW_035','Wall Squat (0–30°)','vastus_medialis','squat','Bodyweight','rehab',true,true,'knee','subacute','rehab',1,1,1,7,0,2,0,2,0,0,0,3,'15 reps','Back on wall, slide to 30° only. Quadriceps loading with minimal patellofemoral stress.'),
('REHAB_NEW_036','Mini Squat','quadriceps','squat','Bodyweight','rehab',true,true,'knee','subacute','rehab',1,1,1,7,0,2,1,2,1,0,1,3,'15 reps','0–45/60° partial squat. First closed-chain quad loading after knee injury.'),
('REHAB_NEW_037','Decline Single-Leg Squat','quadriceps','squat','Bodyweight','rehab',true,true,'knee','return_to_function','rehab',2,2,2,3,0,3,1,4,2,0,3,3,'15 reps (3 s lower)','25° decline board, single leg, slow. Gold-standard patellar tendon loading (Purdam 2004; Kongsgaard 2009 HSR). Pain ≤5/10 acceptable.'),
('REHAB_NEW_038','Standing Band Chest Press','pectoralis_major','push','Resistance Band','rehab',true,true,'shoulder','return_to_function','rehab',1,1,1,3,1,1,0,2,0,3,0,3,'15 reps','Light horizontal pressing at shoulder height — first pressing load after pec/shoulder injury.'),
('REHAB_NEW_039','Cable Hip Extension','gluteus_maximus','hinge','Cable Machine','rehab',true,true,'hip','return_to_function','rehab',1,1,2,3,0,2,0,3,0,0,2,3,'15 each','Standing ankle-cuff extension; isolates glute max without spinal load.'),
('REHAB_NEW_040','Standing Hip Flexion (Band)','iliopsoas','lunge','Resistance Band','rehab',true,true,'hip','subacute','rehab',1,1,1,3,0,2,0,3,0,0,3,3,'15 each','Banded march. Progressive hip flexor loading after strain.'),
('REHAB_NEW_041','Abdominal Bracing (Supine)','transverse_abdominis','isometric_stability','Bodyweight','isometric',true,true,'abdominal','acute','rehab',1,1,1,7,0,1,0,2,0,0,0,3,'10 × 5 s','Stiffen the trunk 360° without drawing in or breath-holding. Foundation for McGill Big 3.'),
('REHAB_NEW_042','Medicine Ball Overhead Throw','latissimus_dorsi','overhead_press','Medicine Ball','plyometric',false,true,'shoulder','return_to_sport','rehab',2,2,2,2,5,3,3,4,3,7,3,3,'10 reps','Ballistic overhead pattern — final-phase shoulder RTS only, never with active cervical radiculopathy.'),
('REHAB_NEW_043','Hip Thrust','gluteus_maximus','hinge','Barbell','strength',false,false,'hip',NULL,'lower',2,1,3,2,1,3,1,2,1,1,0,3,'8-12','Bench-supported hip extension; highest glute max activation with low spinal load — rehab-friendly hinge.'),
('REHAB_NEW_044','Kettlebell Carry','forearm_flexors','carry','Kettlebell','strength',false,false,'core',NULL,'core',2,2,2,3,4,4,2,4,1,2,2,3,'30-40 m','Bilateral farmer-style carry. Cue chin tucked/eyes forward with cervical injuries.'),
('REHAB_NEW_045','Chin Tuck (Supine)','deep_cervical_flexors','isometric_stability','Bodyweight','rehab',true,true,'cervical','acute','rehab',1,1,1,7,2,0,0,1,0,0,0,3,'10 × 5 s hold','Supine cranio-cervical flexion: nod as if making a double chin, 5 s holds. Deep neck flexor retraining (Jull 2009) — daily in acute radiculopathy.'),
('REHAB_NEW_046','Cervical Retraction (Supine)','deep_cervical_flexors','mobility','Bodyweight','rehab',true,true,'cervical','acute','rehab',1,1,1,7,2,0,0,1,0,0,0,3,'10 reps','McKenzie retraction lying down; centralises radicular arm symptoms. Stop if symptoms peripheralise.'),
('REHAB_NEW_047','Prone T Raise','middle_trapezius','pull','Bodyweight','rehab',true,true,'shoulder','subacute','rehab',1,1,1,3,1,2,0,2,0,3,0,3,'12 reps','Arms abducted 90°, thumbs up; squeeze scapulae. Mid-trap/rhomboid activation for scapular control.'),
('REHAB_NEW_048','Prone W Raise','lower_trapezius','pull','Bodyweight','rehab',true,true,'shoulder','subacute','rehab',1,1,1,3,1,2,0,2,0,3,0,3,'12 reps','Elbows bent, externally rotate to a W; lower trap + infraspinatus with minimal deltoid.'),
('REHAB_NEW_049','Scapular Depression-Retraction','lower_trapezius','isometric_stability','Bodyweight','rehab',true,true,'cervical','acute','rehab',1,1,1,7,1,0,0,1,0,1,0,3,'15 reps (3 s hold)','"Shoulders down and back" setting drill. Off-loads upper trap and cervical spine in acute neck rehab.'),
('REHAB_NEW_050','Isometric Triceps Extension','triceps','isometric_stability','Bodyweight','isometric',true,false,'elbow','subacute','rehab',1,1,1,7,1,0,0,1,0,2,0,3,'10 × 5 s hold','Push down into a table with elbow at 90°, 40–60% effort. Reactivates triceps (C7 myotome) without overhead position.'),
('REHAB_NEW_051','Supine Knee Extension ROM','quadriceps','mobility','Bodyweight','mobility',true,false,'knee','acute','rehab',1,1,1,7,0,1,0,1,0,0,0,3,'10 slow reps','Heel slides / prop extension. Restore terminal knee extension early — the most important ACL/meniscus ROM goal.'),
('REHAB_NEW_052','Isometric Hip Flexion (Wall)','iliopsoas','isometric_stability','Bodyweight','isometric',true,false,'hip','acute','rehab',1,1,1,7,0,1,0,1,0,0,0,3,'10 × 5 s hold','Knee pressed into a wall/hand, 30–50% effort. Analgesic loading for hip flexor strain.'),
('REHAB_NEW_053','Femoral Nerve Flossing','femoral_nerve','mobility','Bodyweight','mobility',true,false,'lower_back','acute','rehab',1,1,1,7,0,1,0,1,0,0,0,3,'10 slow oscillations','Side-lying: flex the knee/extend the hip while flexing the neck, then reverse. Slider for L2–L4 anterior-thigh referral.'),
('REHAB_NEW_054','Dead Hang','forearm_flexors','pull','Pull-Up Bar','rehab',true,true,'wrist','return_to_function','rehab',1,1,1,3,4,1,0,2,0,6,0,3,'15-30 s','Passive grip endurance and shoulder decompression. Arms overhead — avoid with active cervical radiculopathy.'),
('REHAB_NEW_055','Plate Pinch','forearm_flexors','isometric_stability','Weight Plate','rehab',true,true,'wrist','return_to_function','rehab',1,1,1,3,0,0,0,1,0,0,0,3,'30 s each','Thumb-opposition grip strength for carpal/hand rehab.'),
('REHAB_NEW_056','Suboccipital Release (Self-Massage)','suboccipitals','mobility','Foam Roller','mobility',true,false,'cervical','acute','rehab',1,1,1,7,1,0,0,1,0,0,0,1,'5 min','Head resting on a ball/peanut at the skull base, gentle nodding. Tension-type headache and neck tension relief.'),
('REHAB_NEW_057','Dumbbell Shrug','upper_trapezius','pull','Dumbbell','strength',false,true,'cervical','return_to_function','pull',2,1,2,3,5,2,3,2,0,3,0,3,'12-15','Slow, full-ROM shrugs reduce trapezius myalgia pain (Andersen 2008). Contraindicated while cervical radiculopathy is active.')
ON CONFLICT (exercise_id) DO NOTHING;

-- ------------------------------------------------------------
-- 8. Protocol exercise names → exact catalog names
--    (edge function injects these verbatim and the app resolves by name;
--     unmatched names became unscored synthetic rows that bypassed the
--     injury filter)
-- ------------------------------------------------------------
CREATE TEMP TABLE name_map (old_name text, new_name text);
INSERT INTO name_map VALUES
('Cable Face Pull','Face Pull (Cable)'),('Dumbbell Row Single Arm','Dumbbell Single-Arm Row'),('Lunge Walking','Walking Lunge'),
('Overhead Dumbbell Press','Dumbbell Overhead Press'),('Overhead Press Dumbbell','Dumbbell Overhead Press'),
('Prone Press-Up','McKenzie Press-Up (Prone Extension)'),('Push-Up Plus','Push Up Plus'),('Single Arm Cable Row','Cable Single-Arm Row'),
('Single Leg Glute Bridge','Single-Leg Glute Bridge'),('Step Up','Step-Up'),('Supine Pelvic Tilt','Pelvic Tilt (Supine)'),
('Thoracic Extension Over Foam Roller','Thoracic Extension on Foam Roller'),('Hip Flexor Stretch Kneeling','Hip Flexor Stretch (Half-Kneeling)'),
('Hip Flexor Stretch','Hip Flexor Stretch (Half-Kneeling)'),('Hip Flexor Stretch Supine','Hip Flexor Stretch (3D)'),
('Isometric Wrist Extension','Wrist Extension Isometric Hold'),('Isometric Wrist Flexion','Wrist Flexion Isometric Hold'),
('Terminal Knee Extension Band','Terminal Knee Extension'),('Ankle Alphabet','Ankle Alphabet (AROM)'),('Ankle Pumps','Ankle Pumps (AROM)'),
('Pull-Up Assisted','Assisted Pull-Up (Band)'),('Eccentric Wrist Extension','Eccentric Wrist Extension Lowering'),
('Eccentric Wrist Extension Dumbbell','Eccentric Wrist Extension Lowering'),('Eccentric Wrist Flexion Dumbbell','Eccentric Wrist Flexion Lowering'),
('Forearm Pronation Supination','Forearm Pronation Supination Control'),('Side-Lying Hip Abduction','Side-Lying Hip Abduction (Zero Load)'),
('Monster Walk','Monster Walk (Band)'),('Upper Trapezius Stretch','Upper Trap Stretch'),('Anti-Rotation Press','Landmine Anti-Rotation Press'),
('Cable Pushdown','Tricep Pushdown (Cable)'),('Serratus Anterior Wall Slide','Serratus Wall Slide'),('Wrist Flexor Stretch','Wrist Flexor Eccentric Stretch'),
('Wrist Extensor Stretch','Wrist Extensor Eccentric'),('Pallof Press Heavy','Pallof Press'),('Piriformis Stretch','Piriformis Stretch (Figure-Four)'),
('Serratus Anterior Punch','Serratus Punch'),('Tibialis Anterior Raise','Tibialis Raise'),('Cervical Rotation ROM','Cervical Rotation Mobility (Pain-Free ROM)'),
('Dumbbell Lateral Raise','Lateral Raise'),('Barbell Row','Bent-Over Barbell Row'),('Chin Tuck Supine','Chin Tuck (Supine)'),
('Cervical Retraction Supine','Cervical Retraction (Supine)'),('Dumbbell Press Flat','Dumbbell Bench Press'),('Mini Squat 0-60°','Mini Squat'),
('Decline Single Leg Squat','Decline Single-Leg Squat'),('Cable Chest Fly Low to High','Cable Chest Fly'),('Cable Woodchop','Woodchop (High-to-Low)'),
('Leg Press Single Leg','Single-Leg Leg Press'),('Leg Press Full Range','Leg Press'),('Leg Press Calf','Seated Calf Raise'),('Calf Raise Seated','Seated Calf Raise'),
('Calf Raise','Standing Calf Raise'),('Standing Calf Raise Eccentric','Alfredson Eccentric Calf Raise (Straight Knee)'),
('Single Leg Calf Raise Heavy','Single-Leg Calf Raise'),('Single Leg Calf Raise','Single-Leg Calf Raise'),
('Wrist Extension','Wrist Extension Isometric Hold'),('Wrist Curl','Dumbbell Wrist Curl'),('Wrist Curl Dumbbell','Dumbbell Wrist Curl'),
('Reverse Wrist Curl','Dumbbell Reverse Wrist Curl'),('Reverse Wrist Curl Dumbbell','Dumbbell Reverse Wrist Curl'),
('Step Down','Step Down (Eccentric)'),('Box Step Down','Step Down (Eccentric)'),('Hip Abduction Standing','Hip Abduction (Cable)'),
('Prone Y Exercise','Prone Y Raise'),('Prone T Exercise','Prone T Raise'),('Prone W Exercise','Prone W Raise'),
('Resistance Band Ankle Eversion','Banded Ankle Eversion'),('Resistance Band Ankle Eversion Heavy','Banded Ankle Eversion'),
('Ankle Four-Way AROM','Ankle Alphabet (AROM)'),('Ankle Four-Way Resistance Band','Banded Ankle Four-Way'),('Resistance Band Dorsiflexion','Banded Dorsiflexion'),
('Isometric Quad Contraction at 60°','Quad Set Isometric'),('VMO Quad Set','Quad Set Isometric'),('VMO Squat Wall Slide','Wall Squat (0–30°)'),
('Gentle Knee to Chest','Knee to Chest Stretch (Single + Double)'),('Cat Cow','Cat-Cow (Spinal Segmental Mobility)'),
('Side-Lying Clamshell','Banded Clamshell'),('Codman Circles','Codman Pendulum Exercise'),('Shoulder Pendulum','Codman Pendulum Exercise'),
('Shoulder AROM Supine','Supine Shoulder AROM'),('Transverse Abdominis Activation','Abdominal Bracing (Supine)'),
('Isometric Core Bracing Supine','Abdominal Bracing (Supine)'),('Single Leg Hop','Single Leg Hop To Stick'),
('Single Leg Squat','Single-Leg Box Squat'),('Mini-Squat Single Leg','Single-Leg Box Squat'),('Dumbbell Chest Press Incline','Incline Dumbbell Press'),
('Seated Calf Raise','Seated Calf Raise'),('Isometric Plantarflexion','Isometric Plantarflexion'),
('Dumbbell External Rotation Standing','External Rotation (Cable)'),('Foam Roll Calf','Foam Roll Calf'),('Towel Calf Stretch Gentle','Towel Calf Stretch'),
('Heel-to-Toe Walk','Heel-to-Toe Walk'),('Band Press','Standing Band Chest Press'),('Scapular Depression Retraction','Scapular Depression-Retraction'),
('Pec Stretch Gentle','Doorway Pec Stretch'),('Tricep Stretch Gentle','Triceps Stretch'),('Deep Squat Piriformis Mobilization','90-90 Hip Stretch'),
('Bosu Balance Bilateral','Bosu Balance (Bilateral)'),('Supine Knee Extension ROM','Supine Knee Extension ROM'),
('Isometric Tricep Extension','Isometric Triceps Extension'),('Isometric Hip Flexion Wall','Isometric Hip Flexion (Wall)'),
('Cable Hip Flexion','Standing Hip Flexion (Band)'),('Standing Hip Flexion','Standing Hip Flexion (Band)'),
('Elbow Flexion Extension ROM','Elbow Flexion-Extension AROM'),('Rib Mobilization Breathing','Diaphragmatic Breathing'),
('Isometric Cervical Flexion','Chin Tuck Isometric'),('Finger Extension Exercise','Finger Extension (Band)'),
('Grip Strengthening Putty','Grip Strengthening (Putty)'),('Wrist AROM Flexion Extension','Wrist AROM Flexion-Extension'),('Gentle Wrist Circles','Wrist Circles'),
('Jump Rope Low Intensity','Jump Rope'),('Isometric Shoulder Adduction','Isometric Shoulder Adduction'),
('Grip Relaxation Exercise','Forearm Pronation Supination Control'),('Cold Therapy Education','Diaphragmatic Breathing'),('SIJ Belt Bracing Education','Abdominal Bracing (Supine)'),
-- qualifier-style names from the LUMB_L1L2 / L3L4 / SACR_S3S5 / HAND_PAIN / fracture / NECK_TENSION protocols
('Supine Knee-to-Chest Stretch','Knee to Chest Stretch (Single + Double)'),('Prone Press-Up (gentle)','McKenzie Press-Up (Prone Extension)'),
('Pelvic Floor Activation','Pelvic Floor Contraction (Kegel)'),('Pelvic Floor Activation (gentle)','Pelvic Floor Contraction (Kegel)'),('Pelvic Floor Relaxation','Diaphragmatic Breathing'),
('Supine Hip Flexor Stretch','Hip Flexor Stretch (3D)'),('Standing Hip Flexion (light)','Standing Hip Flexion (Band)'),('Goblet Squat (to 90°)','Goblet Squat'),
('Cable Row (standing)','Seated Cable Row'),('Standing Cable Row','Seated Cable Row'),('Cable Row (Low)','Seated Cable Row'),('Upper Body Cable Row','Seated Cable Row'),('Upper Body Cable Work','Seated Cable Row'),
('Hip Flexor Stretch with Load','Hip Flexor Stretch (Half-Kneeling)'),('Barbell Back Squat','Back Squat'),('Barbell Deadlift','Conventional Deadlift'),('Deadlift (double overhand)','Conventional Deadlift'),
('Farmers Carry','Farmer''s Carry'),('Farmers Carry (light)','Farmer''s Carry'),('Farmers Carry (heavy)','Farmer''s Carry'),('Weighted Lunge','Dumbbell Forward Lunge'),
('Power Clean (intermediate+)','Trap Bar Deadlift'),('Olympic Lifting (hook grip)','Trap Bar Deadlift'),('Jump Squat (advanced)','Box Jump'),('Box Jump (advanced, physician cleared)','Box Jump'),
('Leg Press (limited range)','Leg Press'),('Leg Press (low load, limited ROM)','Leg Press'),('Terminal Knee Extension (TKE)','Terminal Knee Extension (TKE)'),
('Diaphragmatic Breathing (90-90 position)','Diaphragmatic Breathing'),('Diaphragmatic Breathing (reduce thoracic outlet tension)','Diaphragmatic Breathing'),
('Gentle Rocking on Hands and Knees','Cat-Cow (Spinal Segmental Mobility)'),('Upper Body Range of Motion','Supine Shoulder AROM'),
('Seated Upper Body Exercise','Seated Cable Row'),('Seated Upper Body Exercise (cushioned)','Seated Cable Row'),
('Chest Press (dumbbell, seated)','Dumbbell Bench Press'),('Chest Press (dumbbell, reclined)','Dumbbell Bench Press'),('Chest Press (machine)','Dumbbell Bench Press'),
('Dumbbell Row (supported on bench)','Chest-Supported Dumbbell Row'),('Dumbbell Row (neutral grip)','Dumbbell Single-Arm Row'),('Face Pull (band)','Face Pull'),('Face Pull (Band)','Face Pull'),
('Standing Overhead Press','Overhead Press (Barbell)'),('Pull-Down (cable)','Lat Pulldown'),('Lat Pull-Down (seated)','Lat Pulldown'),('Plank (on elbows)','Plank'),
('Barbell Press','Barbell Bench Press'),('Pull-Up / Chin-Up','Neutral-Grip Pull-Up'),('Towel Pull-Up (grip focus)','Neutral-Grip Pull-Up'),('Trap Bar Deadlift (pain-free only)','Trap Bar Deadlift'),('Box Step-Up','Step-Up'),
('Median Nerve Gliding','Median Nerve Flossing'),('Wrist Tendon Gliding','Finger Tendon Gliding'),('Finger Extension Stretch','Wrist Flexor Eccentric Stretch'),('Wrist Neutral Resting Splint Use','Wrist AROM Flexion-Extension'),
('Wrist Flexion Stretch','Wrist Flexor Eccentric Stretch'),('Wrist Extension Stretch','Wrist Extensor Eccentric'),('Putty Grip Squeeze','Grip Strengthening (Putty)'),
('Wrist Radial/Ulnar Deviation','Radial Deviation Strengthening'),('Forearm Supination/Pronation','Forearm Pronation Supination Control'),
('Dead Hang (passive grip loading)','Dead Hang'),('Wrist Curl (light)','Dumbbell Wrist Curl'),('Shoulder Press (seated)','Seated Dumbbell Press'),('Shoulder Press (machine)','Seated Dumbbell Press'),
('Bicep Curl','Dumbbell Bicep Curl'),('Tricep Extension','Tricep Pushdown (Cable)'),('Ankle Pump (non-weight-bearing)','Ankle Pumps (AROM)'),('Ankle Dorsiflexion/Plantarflexion','Ankle Pumps (AROM)'),
('Partial Weight-Bearing Gait (physio-guided)','Heel-to-Toe Walk'),('Standing Hip Abduction (wall support)','Hip Abduction (Cable)'),('Seated Knee Extension','Terminal Knee Extension'),
('Step-Up (low step)','Step-Up'),('Mini Squat (partial ROM)','Mini Squat'),('Hip Abduction Machine','Seated Hip Abduction (Machine)'),('Romanian Deadlift (light)','Romanian Deadlift'),
('Towel Toe Curls','Towel Scrunches'),('Calf Raise (seated, no impact)','Seated Calf Raise'),('Double-Leg Calf Raise','Standing Calf Raise'),('Goblet Squat (heels elevated)','Heel-Elevated Goblet Squat'),
('Balance Board Single-Leg Hold','Single Leg Balance'),('Sprint / Agility (sport-specific)','Agility Ladder'),
('Chin Tuck (Cervical Retraction)','Chin Tuck'),('Cervical Side-Bend Stretch','Cervical Lateral Flexion Stretch'),('Chin Tuck with Nod','Chin Tuck (Supine)'),('Scapular Retraction','Scapular Setting'),
('Isometric Neck Flexion','Isometric Neck Resistance (4 Directions)'),('Isometric Neck Extension','Isometric Neck Resistance (4 Directions)'),('Isometric Lateral Neck Resistance','Isometric Neck Resistance (4 Directions)'),
('Prone Y-T-W','Prone YTW'),('Dumbbell Shrug (light — scapular control focus)','Dumbbell Shrug'),('Barbell Romanian Deadlift (neck-neutral cue)','Romanian Deadlift'),
('Overhead Press (if pain-free — strict form)','Landmine Press'),('Farmer Carry (light — cervical endurance)','Farmer Carry with Chin Tuck');

UPDATE rehab_protocols p SET exercise_names = (
  SELECT array_agg(COALESCE(m.new_name, n.name) ORDER BY n.ord)
  FROM unnest(p.exercise_names) WITH ORDINALITY n(name, ord)
  LEFT JOIN name_map m ON m.old_name = n.name
);

-- ------------------------------------------------------------
-- 9. Cervical radiculopathy protocols must not reintroduce overhead
--    loading while the injury is active (user requirement + clinical
--    consensus: overhead/axial loading peripheralises radicular symptoms)
-- ------------------------------------------------------------
UPDATE rehab_protocols SET
  exercise_names = ARRAY['TRX Row','Tricep Pushdown (Cable)','Skull Crusher','Pallof Press with Neutral Neck','Dumbbell Single-Arm Row','Face Pull (Cable)'],
  set_rep_prescription = ARRAY['4×12 RPE 6','3×15 RPE 6','3×12 RPE 6 (elbows vertical, no overhead reach)','3×12 each RPE 5','4×12 RPE 6','4×15 RPE 6'],
  clinical_goals = 'Restore full triceps (C7 myotome) and pressing capacity below shoulder height. No overhead loading until symptom-free 4+ weeks.'
 WHERE protocol_id = 'CERV_C7_RTF';
UPDATE rehab_protocols SET
  exercise_names = ARRAY['Landmine Press','Cable Lateral Raise','Chest-Supported Dumbbell Row','Cable Single-Arm Row','Farmer Carry with Chin Tuck','Push Up Plus'],
  set_rep_prescription = ARRAY['4×8-10 RPE 7 (press ends below eye level)','3×15 RPE 7','4×10 RPE 7','4×12 each RPE 7','3×30 m RPE 6 (chin tucked)','3×15 RPE 6'],
  clinical_goals = 'Graded return to pressing and loaded carries with the cervical spine neutral. Overhead pressing is reintroduced only after the injury is marked resolved (Kjaer 2017).'
 WHERE protocol_id = 'CERV_C5_RTS';

-- ------------------------------------------------------------
-- 10. Missing phases — authored
-- ------------------------------------------------------------
INSERT INTO rehab_protocols (protocol_id, catalog_id, rehab_phase, exercise_names, set_rep_prescription, clinical_goals, progression_criteria, weeks_typical) VALUES
('CERV_C6_RTS','CERV_C6','return_to_sport',
 ARRAY['Landmine Press','Chest-Supported Dumbbell Row','Incline Dumbbell Curl','Dumbbell Wrist Curl','Farmer Carry with Chin Tuck','Pallof Press with Neutral Neck'],
 ARRAY['4×8-10 RPE 7','4×10 RPE 7','3×12 RPE 7','3×15 RPE 6','3×30 m RPE 6','3×12 each RPE 6'],
 'Full upper-limb strength through the C6 myotome (biceps, wrist extensors) with cervical spine neutral. No overhead or heavy barbell pulling while symptomatic.',
 'Grip and biceps strength ≥90% of contralateral side, no thumb/index paraesthesia during or 24 h after loading', 4),
('CERV_C7_RTS','CERV_C7','return_to_sport',
 ARRAY['Landmine Press','Close-Grip Bench Press','Chest-Supported Dumbbell Row','Tricep Dip','Farmer Carry with Chin Tuck','Pallof Press with Neutral Neck'],
 ARRAY['4×8-10 RPE 7','4×6-8 RPE 7','4×10 RPE 7','3×8-12 RPE 7','3×30 m RPE 6','3×12 each RPE 6'],
 'Restore triceps and horizontal pressing to pre-injury loads. Overhead pressing, shrugs and barbell deadlifts stay out until the injury is resolved.',
 'Triceps strength ≥90% contralateral, no middle-finger paraesthesia, pain ≤2/10 for 2 consecutive weeks', 4),
('CERV_C8_RTF','CERV_C8','return_to_function',
 ARRAY['TRX Row','Dumbbell Wrist Curl','Dumbbell Reverse Wrist Curl','Grip Strengthening (Putty)','Cable Single-Arm Row','Pallof Press with Neutral Neck'],
 ARRAY['4×12 RPE 6','3×15 RPE 6','3×15 RPE 6','3×20 RPE 5','4×12 each RPE 6','3×12 each RPE 5'],
 'Progressive grip and hand-intrinsic loading (C8 myotome) with scapular control.',
 'Grip ≥85% contralateral, no ring/little-finger numbness during loading', 4),
('CERV_C8_RTS','CERV_C8','return_to_sport',
 ARRAY['Landmine Press','Chest-Supported Dumbbell Row','Farmer Carry with Chin Tuck','Hammer Curl','Kettlebell Carry','Pallof Press with Neutral Neck'],
 ARRAY['4×8-10 RPE 7','4×10 RPE 7','3×30 m RPE 6','3×12 RPE 7','3×30 m RPE 7','3×12 each RPE 6'],
 'Heavy grip-dependent loading tolerated with neutral cervical spine.',
 'Grip ≥90% contralateral, carries at bodyweight/2 per hand pain-free', 4),
('CERV_C1C2_RTF','CERV_C1C2','return_to_function',
 ARRAY['Chin Tuck Isometric','Isometric Neck Resistance (4 Directions)','Band Row with Chin Tuck','Prone T Raise','Pallof Press with Neutral Neck','Goblet Squat'],
 ARRAY['3×10 × 10 s RPE 3','3×5 × 5 s each RPE 3','3×15 RPE 4','3×12 RPE 4','3×12 each RPE 4','3×10 RPE 5'],
 'Physician-cleared only. Cervical endurance and light upper-body loading with zero axial compression.',
 'Pain-free cervical AROM, DNF endurance ≥30 s, physician clearance for progression', 4),
('CERV_C1C2_RTS','CERV_C1C2','return_to_sport',
 ARRAY['Landmine Press','Chest-Supported Dumbbell Row','Split Squat','Romanian Deadlift','Farmer Carry with Chin Tuck','Pallof Press with Neutral Neck'],
 ARRAY['3×10 RPE 6','4×10 RPE 6','3×10 each RPE 6','3×8 RPE 6 (light)','3×20 m RPE 5','3×12 each RPE 5'],
 'Graded compound loading with physician oversight; no contact, no axial loading of the head.',
 'Physician clearance; no headache or neurological signs for 4 weeks', 6),
('CERV_C3C4_RTF','CERV_C3C4','return_to_function',
 ARRAY['Band Row with Chin Tuck','Prone T Raise','Face Pull (Cable)','Push Up Plus','Goblet Squat','Pallof Press with Neutral Neck'],
 ARRAY['3×15 RPE 4','3×12 RPE 4','4×15 RPE 5','3×12 RPE 5','3×10 RPE 5','3×12 each RPE 5'],
 'Scapular and cervical endurance with light compound loading.',
 'Pain ≤2/10, full cervical rotation, no radiating symptoms', 4),
('CERV_C3C4_RTS','CERV_C3C4','return_to_sport',
 ARRAY['Landmine Press','Chest-Supported Dumbbell Row','Split Squat','Romanian Deadlift','Farmer Carry with Chin Tuck','Cable Single-Arm Row'],
 ARRAY['4×8 RPE 7','4×10 RPE 7','3×10 each RPE 6','3×8 RPE 6','3×30 m RPE 6','4×12 each RPE 7'],
 'Return to full training with cervical spine neutral; overhead work last.',
 'Two symptom-free weeks at full compound loading', 4),
('NECK_TRAP_RTS','NECK_TRAP','return_to_sport',
 ARRAY['Romanian Deadlift','Face Pull (Cable)','Dumbbell Single-Arm Row','Landmine Press','Nordic Hamstring Curl','Farmer''s Carry'],
 ARRAY['4×6 RPE 6 (neck neutral)','3×15 RPE 5','4×10 each RPE 6','3×10 RPE 6','3×6 RPE 6','3×30 m RPE 5 (eyes forward)'],
 'Full compound loading with upper-trap endurance and neutral cervical posture.',
 'No neck tension >2/10 during or 24 h after loading', 3),
('SHLDR_IMPINGE_ACUTE','SHLDR_IMPINGE','acute',
 ARRAY['Codman Pendulum Exercise','Scapular Setting','Side-Lying External Rotation (Zero Load)','Isometric Shoulder External Rotation (Wall)','Posterior Capsule Stretch'],
 ARRAY['3×1 min RPE 1','3×15 RPE 2','3×15 RPE 3','5×10 s RPE 3','30 s each RPE 1'],
 'Reduce subacromial irritation: no overhead reaching, restore pain-free AROM below 90°, begin cuff isometrics.',
 'Painful arc reduced, AROM to 90° pain-free', 2),
('SHLDR_IMPINGE_RTS','SHLDR_IMPINGE','return_to_sport',
 ARRAY['Landmine Press','Seated Dumbbell Press','Neutral-Grip Pull-Up','Cable Face Pull with External Rotation','Push-Up','Overhead Carry'],
 ARRAY['4×8 RPE 7','3×10 RPE 7 (pain-free arc)','3×8 RPE 7','3×15 RPE 6','3×15 RPE 6','3×20 m RPE 6'],
 'Graded return to overhead loading: landmine → dumbbell → carry. Overhead pain must stay ≤3/10 and settle within 24 h.',
 'Full pain-free overhead ROM, ER:IR ratio ≥66%', 4),
('SHLDR_INSTAB_RTS','SHLDR_INSTAB','return_to_sport',
 ARRAY['Landmine Press','Push-Up','Cable Face Pull with External Rotation','Neutral-Grip Pull-Up','Bottoms-Up Kettlebell Carry','External Rotation (Cable)'],
 ARRAY['4×8 RPE 7','3×15 RPE 6','3×15 RPE 6','3×8 RPE 7','3×20 m RPE 6','3×15 RPE 6'],
 'Dynamic stability at end-range under load; avoid apprehension positions until strength symmetrical.',
 'No apprehension at 90/90, cuff strength ≥90% contralateral', 6),
('KNEE_PATELLA_RTS','KNEE_PATELLA','return_to_sport',
 ARRAY['Decline Single-Leg Squat','Bulgarian Split Squat','Box Jump','Single Leg Hop To Stick','Nordic Hamstring Curl','Lateral Bound'],
 ARRAY['4×8 RPE 8 (3 s lower)','4×8 each RPE 8','4×5 RPE 7','4×5 each RPE 7','3×6 RPE 7','3×5 each RPE 7'],
 'Energy-storage loading for the patellar tendon (Malliaras 2015 stage 3–4). Heavy slow resistance maintained 2×/week.',
 'Single-leg decline squat 4×8 pain ≤3/10, hop LSI ≥90%', 4),
('KNEE_MENISCUS_RTS','KNEE_MENISCUS','return_to_sport',
 ARRAY['Box Jump','Single Leg Hop To Stick','Bulgarian Split Squat','Nordic Hamstring Curl','Lateral Bound','Change of Direction Drill'],
 ARRAY['4×5 RPE 7','4×5 each RPE 7','4×8 each RPE 7','3×6 RPE 7','3×5 each RPE 7','5 reps each RPE 7'],
 'Reactive and rotational loading once full flexion is pain-free and effusion-free.',
 'Hop LSI ≥90%, no effusion after plyometric session', 4),
('CALF_STRAIN_RTS','CALF_STRAIN','return_to_sport',
 ARRAY['Single-Leg Calf Raise','Jump Rope','Single Leg Pogo Hop','Lateral Bound','Agility Ladder','Change of Direction Drill'],
 ARRAY['4×15 RPE 7 (loaded)','3×60 s RPE 6','3×20 each RPE 6','3×5 each RPE 7','4×30 s RPE 7','5 reps each RPE 7'],
 'Return to running and sprinting; calf capacity ≥25 single-leg raises before plyometrics.',
 'Single-leg calf raise ≥25 reps, symmetrical pogo hop', 3),
('SHIN_SPLINTS_RTS','SHIN_SPLINTS','return_to_sport',
 ARRAY['Single-Leg Calf Raise','Tibialis Raise','Jump Rope','Single Leg Pogo Hop','Lateral Bound','Agility Ladder'],
 ARRAY['4×15 RPE 7 (loaded)','3×25 RPE 6','3×60 s RPE 6','3×20 each RPE 6','3×5 each RPE 7','4×30 s RPE 7'],
 'Progressive impact reintroduction (10% weekly running volume rule).',
 'Pain-free hop test 10 reps, running 20 min pain-free', 3),
('CORE_STRAIN_RTS','CORE_STRAIN','return_to_sport',
 ARRAY['Romanian Deadlift','Front Squat','Woodchop (High-to-Low)','Medicine Ball Rotational Throw','Copenhagen Plank','Suitcase Carry'],
 ARRAY['4×6 RPE 7','3×6 RPE 7','3×10 each RPE 7','3×8 each RPE 7','3×30 s each RPE 6','3×40 m each RPE 6'],
 'High intra-abdominal-pressure loading and rotational power.',
 'Full-speed rotation pain-free, brace under 80% 1RM lifts', 3),
('PEC_STRAIN_RTS','PEC_STRAIN','return_to_sport',
 ARRAY['Barbell Bench Press','Dumbbell Chest Fly','Push-Up','Landmine Press','Face Pull (Cable)','Medicine Ball Rotational Throw'],
 ARRAY['4×6 RPE 7 (paused, no bounce)','3×12 RPE 6 (limited stretch)','3×15 RPE 6','3×10 RPE 7','3×15 RPE 5','3×8 each RPE 7'],
 'Return to heavy horizontal pressing; end-range stretch under load last.',
 'Bench press ≥85% pre-injury load pain-free', 4),
('ELBOW_LAT_RTS','ELBOW_LAT','return_to_sport',
 ARRAY['Dumbbell Reverse Wrist Curl','Hammer Curl','Farmer''s Carry','Neutral-Grip Pull-Up','Inverted Row','Reverse Curl'],
 ARRAY['3×12 RPE 7 (heavy slow)','3×10 RPE 7','3×40 m RPE 7','3×8 RPE 7','3×12 RPE 7','3×12 RPE 7'],
 'Heavy grip and pulling tolerated; maintain heavy-slow-resistance extensor work 2×/week for 3 months.',
 'Pain-free grip ≥90% contralateral', 4),
('ELBOW_MED_RTS','ELBOW_MED','return_to_sport',
 ARRAY['Dumbbell Wrist Curl','Hammer Curl','Farmer''s Carry','Chin-Up','Seated Cable Row','Zottman Curl'],
 ARRAY['3×12 RPE 7 (heavy slow)','3×10 RPE 7','3×40 m RPE 7','3×8 RPE 7','4×10 RPE 7','3×10 RPE 7'],
 'Heavy flexor-pronator loading and full pulling capacity.',
 'Pain-free grip ≥90% contralateral', 4),
('ELBOW_MED_ACUTE','ELBOW_MED','acute',
 ARRAY['Wrist Flexor Eccentric Stretch','Forearm Pronation Supination Control','Wrist Flexion Isometric Hold','Elbow Flexion-Extension AROM','Cervical Retraction (Supine)'],
 ARRAY['3×30 s RPE 1','3×20 RPE 2','5×10 s RPE 3','3×20 RPE 2','3×10 RPE 2'],
 'Off-load flexor-pronator origin; isometrics for analgesia. Screen cervical contribution.',
 'Pain ≤3/10 with grip, full elbow AROM', 1),
('FOREARM_PAIN_ACUTE','FOREARM_PAIN','acute',
 ARRAY['Forearm Pronation Supination Control','Wrist Extensor Eccentric','Wrist Flexor Eccentric Stretch','Median Nerve Flossing','Wrist AROM Flexion-Extension'],
 ARRAY['3×20 RPE 2','3×30 s RPE 1','3×30 s RPE 1','3×10 RPE 2','3×10 RPE 2'],
 'Restore pain-free forearm motion and rule out neural contribution.',
 'Pain ≤3/10 with light grip', 1),
('FOREARM_PAIN_RTS','FOREARM_PAIN','return_to_sport',
 ARRAY['Farmer''s Carry','Dumbbell Wrist Curl','Dumbbell Reverse Wrist Curl','Hammer Curl','Neutral-Grip Pull-Up','Kettlebell Carry'],
 ARRAY['3×40 m RPE 7','3×12 RPE 7','3×12 RPE 7','3×10 RPE 7','3×8 RPE 7','3×30 m RPE 7'],
 'Heavy grip endurance and pulling.',
 'Grip ≥90% contralateral', 3),
('GLUTE_PAIN_ACUTE','GLUTE_PAIN','acute',
 ARRAY['Piriformis Stretch (Figure-Four)','Glute Bridge','Diaphragmatic Breathing','Side-Lying Hip Abduction (Zero Load)','Pelvic Tilt (Supine)'],
 ARRAY['30 s each RPE 1','3×15 RPE 3','3×5 min','3×15 RPE 3','3×15 RPE 2'],
 'Reduce gluteal/piriformis guarding; low-load glute activation. Avoid prolonged sitting and deep hip flexion stretching under load.',
 'Sitting tolerance 30 min, pain ≤3/10 walking', 1),
('GLUTE_PAIN_RTS','GLUTE_PAIN','return_to_sport',
 ARRAY['Hip Thrust','Bulgarian Split Squat','Trap Bar Deadlift','Lateral Bound','Box Jump','Copenhagen Plank'],
 ARRAY['4×8 RPE 8','4×8 each RPE 7','4×5 RPE 8','3×5 each RPE 7','4×5 RPE 7','3×30 s each RPE 6'],
 'Full posterior-chain power and lateral loading.',
 'Single-leg hop LSI ≥90%, hip thrust ≥1.5× bodyweight', 3),
('HIP_FLEX_RTS','HIP_FLEX','return_to_sport',
 ARRAY['Trap Bar Deadlift','Walking Lunge','Standing Hip Flexion (Band)','Box Jump','Lateral Bound','Copenhagen Plank'],
 ARRAY['4×5 RPE 8','3×12 each RPE 7','3×15 each RPE 7 (heavy band)','4×5 RPE 7','3×5 each RPE 7','3×30 s each RPE 6'],
 'Sprint and kicking readiness: explosive hip flexion and full-length hip extension.',
 'Pain-free acceleration sprints, hip flexor strength ≥90% contralateral', 3),
('LUMB_L1L3_RTS','LUMB_L1L3','return_to_sport',
 ARRAY['Trap Bar Deadlift','Front Squat','Farmer''s Carry','Pallof Press','Nordic Hamstring Curl','Box Jump'],
 ARRAY['4×5 RPE 8','4×6 RPE 8','4×40 m RPE 7','4×12 each RPE 7','3×6 RPE 7','4×5 RPE 8'],
 'Return to full loaded compound movement and impact (Saragiotto 2016: general strengthening is as effective as core-specific work).',
 'Deadlift ≥1.25× bodyweight pain-free, no radicular symptoms 4 weeks', 4),
('LUMB_L5S1_RTS','LUMB_L5S1','return_to_sport',
 ARRAY['Trap Bar Deadlift','Back Squat','Single-Leg Calf Raise','Farmer''s Carry','Nordic Hamstring Curl','Box Jump'],
 ARRAY['4×5 RPE 8','4×6-8 RPE 8','4×15 RPE 7','4×40 m RPE 7','3×6 RPE 7','4×5 RPE 8'],
 'Return to full loaded compound movement; calf strength reflects S1 myotome recovery.',
 'Single-leg calf raise ≥25 reps symmetrical, no radicular symptoms 4 weeks', 4),
('SACR_PAIN_RTS','SACR_PAIN','return_to_sport',
 ARRAY['Hip Thrust','Trap Bar Deadlift','Bulgarian Split Squat','Farmer''s Carry','Box Jump','Copenhagen Plank'],
 ARRAY['4×8 RPE 8','4×5 RPE 8','4×8 each RPE 7','4×40 m RPE 7','4×5 RPE 7','3×30 s each RPE 6'],
 'Full loading with maintained SIJ force closure (glute max/adductor co-contraction).',
 'Single-leg stance 60 s stable, pain-free running 20 min', 3),
('THOR_T1T4_ACUTE','THOR_T1T4','acute',
 ARRAY['Diaphragmatic Breathing','Cat-Cow (Spinal Segmental Mobility)','Chin Tuck (Supine)','Scapular Depression-Retraction','Open Book Rotation'],
 ARRAY['3×5 min','3×10 RPE 2','3×10 × 5 s RPE 2','3×15 RPE 2','3×10 each RPE 2'],
 'Restore pain-free thoracic mobility and breathing mechanics.',
 'Pain ≤3/10 with deep breath and rotation', 1),
('THOR_T1T4_RTS','THOR_T1T4','return_to_sport',
 ARRAY['Bent-Over Barbell Row','Landmine Press','Trap Bar Deadlift','Pallof Press','Farmer''s Carry','Neutral-Grip Pull-Up'],
 ARRAY['4×8 RPE 7','4×8 RPE 7','4×5 RPE 8','4×12 each RPE 7','4×40 m RPE 7','3×8 RPE 7'],
 'Full postural and pulling strength under load.',
 'Pain-free rowing at pre-injury load', 3),
('THOR_T5T8_ACUTE','THOR_T5T8','acute',
 ARRAY['Diaphragmatic Breathing','Cat-Cow (Spinal Segmental Mobility)','Open Book Rotation','Thoracic Extension on Foam Roller','Dead Bug'],
 ARRAY['3×5 min','3×10 RPE 2','3×10 each RPE 2','2×8 × 5 s RPE 2','3×8 each RPE 3'],
 'Restore mid-thoracic mobility and breathing; no loaded rotation.',
 'Pain ≤3/10 with rotation', 1),
('THOR_T5T8_RTS','THOR_T5T8','return_to_sport',
 ARRAY['Trap Bar Deadlift','Seated Cable Row','Woodchop (High-to-Low)','Medicine Ball Rotational Throw','Landmine Rotation','Farmer''s Carry'],
 ARRAY['4×5 RPE 8','4×10 RPE 7','3×10 each RPE 7','3×8 each RPE 7','3×10 each RPE 7','4×40 m RPE 7'],
 'Rotational power and loaded extension.',
 'Full-speed rotation pain-free', 3),
('WRIST_PAIN_RTS','WRIST_PAIN','return_to_sport',
 ARRAY['Push-Up','Farmer''s Carry','Dumbbell Wrist Curl','Dumbbell Reverse Wrist Curl','Front Squat','Neutral-Grip Pull-Up'],
 ARRAY['3×15 RPE 6','3×40 m RPE 7','3×12 RPE 7','3×12 RPE 7','3×6 RPE 7 (front rack tolerance)','3×8 RPE 7'],
 'Full weight-bearing through the wrist and heavy grip.',
 'Push-up 15 reps pain-free, grip ≥90% contralateral', 3)
ON CONFLICT (protocol_id) DO NOTHING;

-- ------------------------------------------------------------
-- 11. Missing catalogs — clone the clinically equivalent protocol set
-- ------------------------------------------------------------
INSERT INTO rehab_protocols (protocol_id, catalog_id, rehab_phase, exercise_names, set_rep_prescription, clinical_goals, progression_criteria, weeks_typical)
SELECT replace(p.protocol_id, m.src, m.dst), m.dst, p.rehab_phase, p.exercise_names, p.set_rep_prescription, p.clinical_goals, p.progression_criteria, p.weeks_typical
FROM rehab_protocols p
JOIN (VALUES
  ('SHLDR_INSTAB','SHOULDER_DISLO'), ('KNEE_ACL','KNEE_DISLO'), ('SHLDR_IMPINGE','SHOULDER_PAIN'), ('KNEE_PATELLA','KNEE_PAIN'),
  ('HIP_FLEX','HIP_PAIN'), ('HIP_FLEX','HIP_TIGHTNESS'), ('GLUTE_PAIN','GLUTE_INJURY'), ('ELBOW_LAT','ELBOW_PAIN'),
  ('PEC_STRAIN','PEC_INJURY'), ('SHIN_SPLINTS','SHIN_PAIN'), ('CORE_STRAIN','ABD_INJURY'),
  ('THOR_T1T4','THOR_T1T2'), ('THOR_T5T8','THOR_T3T5'), ('THOR_T5T8','THOR_T6T8'), ('SACR_PAIN','SACR_S1S2'),
  ('HAND_PAIN','WRIST_FRACTURE'), ('HAND_PAIN','ELBOW_FRACTURE')
) AS m(src, dst) ON p.catalog_id = m.src
WHERE EXISTS (SELECT 1 FROM injury_catalog c WHERE c.catalog_id = m.dst)
ON CONFLICT (protocol_id) DO NOTHING;

-- Acute phases borrowed from the nearest region-matched acute protocol
INSERT INTO rehab_protocols (protocol_id, catalog_id, rehab_phase, exercise_names, set_rep_prescription, clinical_goals, progression_criteria, weeks_typical)
SELECT m.dst || '_ACUTE', m.dst, 'acute', p.exercise_names, p.set_rep_prescription, p.clinical_goals, p.progression_criteria, p.weeks_typical
FROM rehab_protocols p
JOIN (VALUES ('NECK_TENSION_ACUTE','NECK_TRAP')) AS m(src_id, dst) ON p.protocol_id = m.src_id
ON CONFLICT (protocol_id) DO NOTHING;

-- Fractures require physician clearance before any loading
UPDATE rehab_protocols SET clinical_goals = 'PHYSICIAN CLEARANCE REQUIRED before loading. ' || clinical_goals
 WHERE catalog_id IN ('WRIST_FRACTURE','ELBOW_FRACTURE','HIP_FRACTURE','FOOT_FRACTURE')
   AND clinical_goals NOT LIKE 'PHYSICIAN CLEARANCE%';

DROP TABLE name_map;

-- Final spelling alignments found after verification
UPDATE rehab_protocols SET exercise_names = array_replace(array_replace(array_replace(exercise_names,
  'Deep Cervical Flexor Endurance Hold','Deep Neck Flexor Endurance Hold'),
  'Short Arc Quad','Short Arc Quad (SAQ)'),
  'Single-Leg Romanian Deadlift','Single Leg Romanian Deadlift');
