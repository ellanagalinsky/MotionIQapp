-- Applied to project lesgyzngwjihqtpzlvla on 2026-09-25 via Supabase MCP.
-- Fills exercises.secondary_muscles (comma-separated, same snake_case
-- vocabulary as primary_muscle) for every active row. Main-table rows are
-- authored individually; prehab/rehab rows get a pattern+primary rule with
-- name-based overrides. Anatomy per NSCA Essentials / Schoenfeld; synergists
-- and stabilisers only, never the primary mover.

-- ── 1. Main strength catalog (EX0001–EX0225): explicit ─────────────────────
with m(id, sec) as (values
('EX0001','glutes, hamstrings, adductors, erector_spinae, core'),
('EX0002','glutes, adductors, erector_spinae, upper_back, core'),
('EX0003','glutes, adductors, core, upper_back'),
('EX0004','glutes, hamstrings, erector_spinae, core'),
('EX0005','glutes, adductors, erector_spinae, core'),
('EX0006','glutes, erector_spinae, upper_back, biceps, core'),
('EX0007','glutes, hamstrings, adductors, core'),
('EX0008','glutes, hamstrings, core'),
('EX0009','glutes, adductors, core'),
('EX0010','glutes, hamstrings, erector_spinae, upper_back, core'),
('EX0011','glutes, calves, core'),
('EX0012','hip_flexors, calves, core'),
('EX0013','glutes, core, upper_back'),
('EX0014','quadriceps, glutes, hamstrings, core'),
('EX0015','quadriceps, glutes, hamstrings, core'),
('EX0016','glutes, hamstrings, core'),
('EX0017','glutes, gluteus_medius, core'),
('EX0018','glutes, hamstrings, calves, core'),
('EX0019','glutes, hamstrings, erector_spinae, core'),
('EX0020','glutes, hamstrings, calves'),
('EX0021','glutes, core'),
('EX0022','glutes, shoulders, upper_back, erector_spinae, core'),
('EX0023','glutes, hamstrings, adductors, core'),
('EX0024','glutes, adductors, core'),
('EX0025','glutes, hamstrings, calves, core'),
('EX0026','glutes, gluteus_medius, adductors, core'),
('EX0027','glutes, hamstrings, core'),
('EX0028','glutes, gluteus_medius, core'),
('EX0029','glutes, gluteus_medius, hamstrings, core'),
('EX0030','glutes, hamstrings, core'),
('EX0031','glutes, erector_spinae, quadriceps, upper_back, forearm_flexors, core'),
('EX0032','glutes, erector_spinae, upper_back, forearm_flexors, core'),
('EX0033','glutes, gluteus_medius, erector_spinae, core'),
('EX0034','glutes, quadriceps, erector_spinae, upper_back, forearm_flexors'),
('EX0035','glutes, quadriceps, adductors, erector_spinae, upper_back'),
('EX0036','glutes, erector_spinae, shoulders, core, forearm_flexors'),
('EX0037','glutes, erector_spinae, core'),
('EX0038','glutes, erector_spinae, core'),
('EX0039','hamstrings, erector_spinae, core'),
('EX0040','hamstrings, erector_spinae, core'),
('EX0041','hamstrings, quadriceps, erector_spinae, core'),
('EX0042','hamstrings, gluteus_medius, core'),
('EX0043','glutes, calves, core'),
('EX0044','hamstrings, gluteus_medius, core'),
('EX0045','glutes, quadriceps, erector_spinae, forearm_flexors'),
('EX0046','glutes, erector_spinae, core'),
('EX0047','glutes, upper_back, erector_spinae, forearm_flexors, upper_trapezius'),
('EX0048','glutes, erector_spinae, core'),
('EX0049','glutes, erector_spinae, core'),
('EX0050','glutes, erector_spinae, upper_back, forearm_flexors'),
('EX0051','glutes, erector_spinae, upper_trapezius, forearm_flexors'),
('EX0052','glutes, erector_spinae, core'),
('EX0053','glutes, erector_spinae, core'),
('EX0054','gastrocnemius'),
('EX0055','glutes, gastrocnemius'),
('EX0056','glutes, core'),
('EX0057','hamstrings, quadriceps, core'),
('EX0058','hamstrings, adductors'),
('EX0059','hamstrings, erector_spinae, core'),
('EX0060','glutes, erector_spinae'),
('EX0061','triceps, anterior_deltoid'),
('EX0062','triceps, anterior_deltoid, core'),
('EX0063','triceps, anterior_deltoid'),
('EX0064','triceps, anterior_deltoid, core'),
('EX0065','triceps, anterior_deltoid'),
('EX0066','triceps, anterior_deltoid, serratus_anterior, core'),
('EX0067','anterior_deltoid, triceps, core'),
('EX0068','chest, anterior_deltoid, core'),
('EX0069','triceps, upper_trapezius, serratus_anterior, core'),
('EX0070','triceps, upper_trapezius, serratus_anterior, core'),
('EX0071','triceps, upper_trapezius, serratus_anterior, core'),
('EX0072','triceps, upper_trapezius, chest'),
('EX0073','triceps, upper_pectorals, serratus_anterior, core'),
('EX0074','anterior_deltoid, biceps'),
('EX0075','anterior_deltoid, biceps'),
('EX0076','chest, anterior_deltoid'),
('EX0077','chest, anterior_deltoid'),
('EX0078','forearm_flexors'),
('EX0079','shoulders, core'),
('EX0080','forearm_flexors'),
('EX0081','triceps, upper_trapezius'),
('EX0082','triceps, upper_trapezius, core, erector_spinae'),
('EX0083','triceps, quadriceps, glutes, core'),
('EX0084','triceps, anterior_deltoid, core'),
('EX0085','triceps, anterior_deltoid, core'),
('EX0086','upper_trapezius, supraspinatus'),
('EX0087','upper_pectorals, upper_trapezius'),
('EX0088','upper_trapezius, supraspinatus'),
('EX0089','triceps, upper_trapezius, core'),
('EX0090','triceps, anterior_deltoid'),
('EX0091','biceps, rhomboids, lower_trapezius, forearm_flexors, core'),
('EX0092','lats, rhomboids, forearm_flexors, core'),
('EX0093','biceps, rhomboids, lower_trapezius, forearm_flexors'),
('EX0094','lats, rhomboids, biceps, rear_deltoids'),
('EX0095','lats, biceps, rear_deltoids, erector_spinae, forearm_flexors'),
('EX0096','upper_back, biceps, rear_deltoids, core'),
('EX0097','lats, biceps, rear_deltoids, core'),
('EX0098','lats, biceps, rear_deltoids, core'),
('EX0099','rotator_cuff, middle_trapezius, rhomboids'),
('EX0100','rhomboids, middle_trapezius, rotator_cuff'),
('EX0101','lats, biceps, rear_deltoids, erector_spinae'),
('EX0102','upper_back, biceps, rear_deltoids, erector_spinae'),
('EX0103','lats, biceps, rear_deltoids'),
('EX0104','rotator_cuff, middle_trapezius, rhomboids'),
('EX0105','triceps, rear_deltoids, core'),
('EX0106','lats, biceps, rear_deltoids, core'),
('EX0107','upper_back, biceps, rear_deltoids, core'),
('EX0108','lats, biceps, rear_deltoids'),
('EX0109','rhomboids, lower_trapezius, rotator_cuff'),
('EX0110','brachialis, brachioradialis, forearm_flexors'),
('EX0111','brachialis, forearm_flexors, anterior_deltoid'),
('EX0112','brachialis, forearm_flexors'),
('EX0113','brachialis, forearm_flexors'),
('EX0114','brachialis, forearm_flexors'),
('EX0115','brachioradialis, wrist_extensors, forearm_flexors'),
('EX0116','biceps, brachialis, rhomboids, forearm_flexors'),
('EX0117','biceps, rhomboids, lower_trapezius, forearm_flexors'),
('EX0118','lats, biceps, rear_deltoids, core'),
('EX0119','lats, biceps, core, obliques, shoulders'),
('EX0120','lower_trapezius, rhomboids, forearm_flexors'),
('EX0121','glutes, hamstrings, core'),
('EX0122','glutes, hamstrings, core'),
('EX0123','glutes, hamstrings, calves, core'),
('EX0124','quadriceps, glutes, gluteus_medius'),
('EX0125','gluteus_medius, quadriceps, adductors'),
('EX0126','glutes, hamstrings, core'),
('EX0127','glutes, hamstrings, erector_spinae, core'),
('EX0128','glutes, hamstrings, core'),
('EX0129','quadriceps, glutes, gluteus_medius, core'),
('EX0130','glutes, hamstrings, core'),
('EX0131','glutes, hamstrings, gluteus_medius, core'),
('EX0132','glutes, hamstrings, adductors, core'),
('EX0133','glutes, hamstrings, core'),
('EX0134','glutes, adductors, gluteus_medius, core'),
('EX0135','glutes, hamstrings, core, upper_back'),
('EX0136','transverse_abdominis, gluteus_medius, shoulders'),
('EX0137','transverse_abdominis, shoulders, lats, glutes'),
('EX0138','transverse_abdominis, shoulders, glutes, quadriceps'),
('EX0139','rectus_abdominis, hip_flexors'),
('EX0140','transverse_abdominis, shoulders, glutes'),
('EX0141','transverse_abdominis, glutes, shoulders, lats'),
('EX0142','transverse_abdominis, shoulders, glutes'),
('EX0143','transverse_abdominis, erector_spinae'),
('EX0144','obliques, gluteus_medius, shoulders'),
('EX0145','gluteus_medius, quadratus_lumborum, shoulders'),
('EX0146','gluteus_medius, quadratus_lumborum, shoulders'),
('EX0147','quadratus_lumborum, forearm_flexors, upper_trapezius, gluteus_medius'),
('EX0148','forearm_flexors, core, erector_spinae, gluteus_medius'),
('EX0149','rotator_cuff, triceps, core, upper_trapezius'),
('EX0150','quadratus_lumborum, forearm_flexors, gluteus_medius, upper_trapezius'),
('EX0151','rotator_cuff, forearm_flexors, core'),
('EX0152','transverse_abdominis, anterior_deltoid, serratus_anterior'),
('EX0153','glutes, multifidus, transverse_abdominis, shoulders'),
('EX0154','hip_flexors, obliques, rectus_abdominis'),
('EX0155','transverse_abdominis, gluteus_medius, shoulders'),
('EX0156','rectus_abdominis, obliques, shoulders, glutes'),
('EX0157','gluteus_medius, quadratus_lumborum, shoulders'),
('EX0158','rectus_abdominis, obliques, glutes, lats'),
('EX0159','rectus_abdominis, hip_flexors, quadriceps'),
('EX0160','glutes, hamstrings, rear_deltoids, lower_trapezius'),
('EX0161','glutes, calves'),
('EX0162','rectus_abdominis, quadriceps'),
('EX0163','glutes, calves, core'),
('EX0164','triceps, anterior_deltoid, core'),
('EX0165','rectus_abdominis, quadriceps'),
('EX0166','hamstrings, erector_spinae'),
('EX0167','obliques, gluteus_medius'),
('EX0168','rear_deltoids, rhomboids'),
('EX0169','chest, anterior_deltoid'),
('EX0170','peroneals'),
('EX0171','soleus'),
('EX0172','core, serratus_anterior, triceps'),
('EX0173','forearm_flexors, core, erector_spinae'),
('EX0174','quadratus_lumborum, glutes, forearm_flexors'),
('EX0175','peroneals, tibialis_anterior, gluteus_medius'),
('EX0176','glutes, calves, hamstrings, core'),
('EX0177','glutes, upper_back, core'),
('EX0178','vastus_medialis, glutes, calves'),
('EX0179','core, forearm_flexors, upper_back'),
('EX0180','core, lats, glutes, quadriceps'),
('EX0181','glutes, hamstrings, calves'),
('EX0182','glutes, hamstrings, calves'),
('EX0183','glutes, gluteus_medius, calves, adductors'),
('EX0184','calves, quadriceps, glutes'),
('EX0185','quadriceps, core, calves'),
('EX0186','gluteus_medius, quadriceps, core'),
('EX0187','peroneals'),
('EX0188','soleus, intrinsic_foot_muscles'),
('EX0189','gluteus_medius, quadriceps, calves'),
('EX0190','quadriceps, calves, glutes'),
('EX0191','hamstrings, erector_spinae, core'),
('EX0192','gluteus_medius, obliques, calves'),
('EX0193','calves, tibialis_anterior'),
('EX0194','shoulders, core, calves'),
('EX0195','quadriceps, shoulders, triceps'),
('EX0196','glutes, hamstrings'),
('EX0197','hamstrings, erector_spinae'),
('EX0198','glutes, hamstrings'),
('EX0199','gluteus_maximus, hip_external_rotators'),
('EX0200','gluteus_maximus, core'),
('EX0201','tensor_fasciae_latae, core'),
('EX0202','gracilis, core'),
('EX0203','rectus_abdominis, quadriceps'),
('EX0204','tensor_fasciae_latae'),
('EX0205','gluteus_maximus, tensor_fasciae_latae, quadriceps'),
('EX0206','lower_trapezius, rear_deltoids, rhomboids'),
('EX0207','rear_deltoids'),
('EX0208','chest, anterior_deltoid'),
('EX0209','lower_trapezius, rear_deltoids, rhomboids'),
('EX0210','anterior_deltoid, upper_pectorals'),
('EX0211','rhomboids, rear_deltoids, biceps'),
('EX0212','lower_trapezius, serratus_anterior'),
('EX0213','posterior_capsule'),
('EX0214','rear_deltoids, lower_trapezius, rhomboids'),
('EX0215','lower_trapezius, serratus_anterior, shoulders'),
('EX0216','lats, rectus_abdominis, shoulders'),
('EX0217','rectus_abdominis, hip_flexors, lats'),
('EX0218','rectus_abdominis, triceps, quadriceps'),
('EX0219','rectus_abdominis, lats, forearm_flexors'),
('EX0220','rectus_abdominis, forearm_flexors'),
('EX0221','obliques, hip_flexors'),
('EX0222','rectus_abdominis, obliques, shoulders'),
('EX0223','lats, rectus_abdominis, shoulders'),
('EX0224','transverse_abdominis, gluteus_medius, shoulders'),
('EX0225','shoulders, rotator_cuff, glutes, hamstrings, adductors')
)
update public.exercises e set secondary_muscles = m.sec from m where e.exercise_id = m.id;

-- ── 2. Prehab + rehab rows: rule by primary/pattern, then name overrides ───
update public.exercises e
set secondary_muscles = case
  -- name-driven first (most specific)
  when e.name ilike '%farmer%carry%' or e.name ilike '%loaded carry%' then 'forearm_flexors, upper_trapezius, core, erector_spinae'
  when e.name ilike '%suitcase%' or e.name ilike '%single arm farmer%' then 'quadratus_lumborum, forearm_flexors, gluteus_medius'
  when e.name ilike '%bottom%up%carry%' or e.name ilike '%overhead carry%' then 'rotator_cuff, forearm_flexors, core, upper_trapezius'
  when e.name ilike '%kettlebell carry%' or e.name ilike '%band resisted carry%' then 'upper_trapezius, core, biceps'
  when e.name ilike '%pallof%' or e.name ilike '%anti rotation press%' or e.name ilike '%cable lift%' then 'transverse_abdominis, gluteus_medius, shoulders'
  when e.name ilike '%bird dog%' then 'glutes, erector_spinae, transverse_abdominis, shoulders'
  when e.name ilike '%dead bug%' then 'hip_flexors, obliques, rectus_abdominis'
  when e.name ilike '%side plank%' then 'gluteus_medius, quadratus_lumborum, shoulders'
  when e.name ilike '%curl up%' or e.name ilike '%curl-up%' then 'obliques, transverse_abdominis'
  when e.name ilike '%bracing%' or e.name ilike '%hollowing%' or e.name ilike '%pelvic tilt%' then 'obliques, multifidus, pelvic_floor'
  when e.name ilike '%bear%' then 'quadriceps, shoulders, serratus_anterior, triceps'
  when e.name ilike '%plank%' then 'rectus_abdominis, obliques, shoulders, glutes'
  when e.name ilike '%copenhagen%' then 'obliques, gluteus_medius'
  when e.name ilike '%clamshell%' or e.name ilike '%clam%' then 'gluteus_maximus, hip_external_rotators'
  when e.name ilike '%band walk%' or e.name ilike '%monster%' then 'gluteus_maximus, tensor_fasciae_latae, quadriceps'
  when e.name ilike '%glute med%' or e.name ilike '%hip abduction%' then 'gluteus_maximus, tensor_fasciae_latae, obliques'
  when e.name ilike '%hip thrust%' or e.name ilike '%bridge%' then 'hamstrings, erector_spinae, core'
  when e.name ilike '%hip extension%' or e.name ilike '%prone hip%' then 'hamstrings, erector_spinae'
  when e.name ilike '%hip hinge%' or e.name ilike '%romanian%' or e.name ilike '%rdl%' then 'glutes, erector_spinae, core'
  when e.name ilike '%nordic%' and e.name not ilike '%reverse%' then 'glutes, calves, core'
  when e.name ilike '%reverse nordic%' then 'hip_flexors, core'
  when e.name ilike '%hamstring%' then 'glutes, gastrocnemius'
  when e.name ilike '%split squat%' or e.name ilike '%step up%' or e.name ilike '%step-up%' or e.name ilike '%step down%' or e.name ilike '%sit to stand%' then 'glutes, hamstrings, gluteus_medius, core'
  when e.name ilike '%leg press%' then 'glutes, hamstrings, adductors'
  when e.name ilike '%squat%' or e.name ilike '%wall sit%' or e.name ilike '%quad set%' or e.name ilike '%straight leg raise%' or e.name ilike '%short arc%' or e.name ilike '%terminal knee%' or e.name ilike '%tke%' then 'glutes, hamstrings, core'
  when e.name ilike '%hop%' or e.name ilike '%pogo%' or e.name ilike '%bound%' or e.name ilike '%jump%' or e.name ilike '%agility%' or e.name ilike '%change of direction%' then 'glutes, quadriceps, calves, core'
  when e.name ilike '%calf%' or e.name ilike '%heel drop%' or e.name ilike '%heel raise%' or e.name ilike '%plantarflex%' or e.name ilike '%alfredson%' then 'soleus, tibialis_posterior, intrinsic_foot_muscles'
  when e.name ilike '%soleus%' then 'gastrocnemius, tibialis_posterior'
  when e.name ilike '%balance%' or e.name ilike '%bosu%' or e.name ilike '%star excursion%' or e.name ilike '%arch control%' then 'gluteus_medius, tibialis_anterior, intrinsic_foot_muscles, core'
  when e.name ilike '%tibialis%' or e.name ilike '%dorsiflex%' or e.name ilike '%heel%walk%' or e.name ilike '%heel-to-toe%' then 'peroneals, intrinsic_foot_muscles'
  when e.name ilike '%eversion%' or e.name ilike '%peroneal%' or e.name ilike '%four-way%' then 'tibialis_anterior, intrinsic_foot_muscles'
  when e.name ilike '%short foot%' or e.name ilike '%toe%' or e.name ilike '%towel scrunch%' or e.name ilike '%plantar%' then 'tibialis_posterior, calves'
  when e.name ilike '%ankle%' then 'tibialis_anterior, peroneals, calves'
  when e.name ilike '%chin tuck%' or e.name ilike '%cervical retraction%' or e.name ilike '%neck flexor%' or e.name ilike '%cranio%' or e.name ilike '%nod%' then 'longus_colli, longus_capitis, sternocleidomastoid'
  when e.name ilike '%neck resistance%' or e.name ilike '%cervical side bend%' or e.name ilike '%cervical stabil%' then 'deep_neck_flexors, scalenes, upper_trapezius'
  when e.name ilike '%cervical rotation%' or e.name ilike '%scalene%' or e.name ilike '%suboccipital%' or e.name ilike '%upper trap stretch%' or e.name ilike '%levator%' then 'upper_trapezius, levator_scapulae, deep_neck_flexors'
  when e.name ilike '%shrug%' then 'levator_scapulae, rhomboids, forearm_flexors'
  when e.name ilike '%wall angel%' or e.name ilike '%wall slide%' then 'lower_trapezius, serratus_anterior, rotator_cuff'
  when e.name ilike '%push up plus%' or e.name ilike '%push-up plus%' or e.name ilike '%scapular push%' or e.name ilike '%serratus%' then 'anterior_deltoid, upper_pectorals, triceps'
  when e.name ilike '%face pull%' or e.name ilike '%pull apart%' or e.name ilike '%pull-apart%' then 'rhomboids, middle_trapezius, rotator_cuff'
  when e.name ilike '%prone y%' or e.name ilike '%prone t%' or e.name ilike '%prone w%' or e.name ilike '%ytw%' or e.name ilike '%horizontal abduction%' or e.name ilike '%scapular setting%' or e.name ilike '%scapular depression%' then 'rear_deltoids, rhomboids, middle_trapezius, rotator_cuff'
  when e.name ilike '%row%' then 'lats, biceps, rear_deltoids, rhomboids'
  when e.name ilike '%external rotation%' or e.name ilike '%(er)%' then 'teres_minor, rear_deltoids'
  when e.name ilike '%internal rotation%' and e.name ilike '%shoulder%' then 'subscapularis, chest'
  when e.name ilike '%sleeper%' or e.name ilike '%posterior capsule%' or e.name ilike '%cross-body%' then 'rotator_cuff, rear_deltoids'
  when e.name ilike '%pendulum%' or e.name ilike '%shoulder arom%' then 'deltoids, rotator_cuff'
  when e.name ilike '%landmine press%' or e.name ilike '%overhead throw%' or e.name ilike '%chest press%' then 'triceps, chest, serratus_anterior, core'
  when e.name ilike '%pec stretch%' or e.name ilike '%shoulder adduction%' then 'anterior_deltoid, biceps'
  when e.name ilike '%chin up%' or e.name ilike '%dead hang%' then 'lats, forearm_flexors, rhomboids'
  when e.name ilike '%curl%' and e.name not ilike '%wrist%' then 'brachialis, brachioradialis, forearm_flexors'
  when e.name ilike '%tricep%' or e.name ilike '%elbow load%' then 'anconeus, anterior_deltoid'
  when e.name ilike '%elbow flexion%' then 'triceps, brachialis'
  when e.name ilike '%wrist%' or e.name ilike '%flexbar%' or e.name ilike '%tyler%' or e.name ilike '%radial deviation%' then 'forearm_flexors, wrist_extensors, brachioradialis'
  when e.name ilike '%pronation%' or e.name ilike '%supination%' or e.name ilike '%hammer rotation%' then 'brachioradialis, biceps_brachii, wrist_flexors'
  when e.name ilike '%grip%' or e.name ilike '%plate pinch%' or e.name ilike '%putty%' or e.name ilike '%finger%' or e.name ilike '%thumb%' then 'wrist_flexors, wrist_extensors, brachioradialis'
  when e.name ilike '%nerve%' then 'none'
  when e.name ilike '%thoracic%' or e.name ilike '%open book%' or e.name ilike '%thread the needle%' or e.name ilike '%cat%' then 'erector_spinae, obliques, multifidus, lats'
  when e.name ilike '%press-up%' or e.name ilike '%press up%' or e.name ilike '%cobra%' then 'erector_spinae, multifidus, triceps'
  when e.name ilike '%knee to chest%' or e.name ilike '%child%' then 'glutes, lats'
  when e.name ilike '%hip flexor%' or e.name ilike '%hip flexion%' or e.name ilike '%march%' or e.name ilike '%a-skip%' then 'rectus_femoris, quadriceps, core'
  when e.name ilike '%90-90%' or e.name ilike '%pigeon%' or e.name ilike '%piriformis%' or e.name ilike '%figure%' or e.name ilike '%hip internal rotation%' then 'glutes, hip_external_rotators, adductors'
  when e.name ilike '%groin%' or e.name ilike '%adductor%' then 'gracilis, hamstrings'
  when e.name ilike '%breathing%' or e.name ilike '%diaphragm%' then 'transverse_abdominis, pelvic_floor, intercostals'
  when e.name ilike '%kegel%' or e.name ilike '%pelvic floor%' then 'transverse_abdominis, diaphragm'
  when e.name ilike '%jump rope%' then 'soleus, quadriceps, shoulders'
  -- pattern/primary fallback
  when e.primary_muscle in ('quadriceps','vastus_medialis','rectus_femoris') then 'glutes, hamstrings, core'
  when e.primary_muscle in ('hamstrings') then 'glutes, erector_spinae, gastrocnemius'
  when e.primary_muscle in ('glutes','gluteus_maximus') then 'hamstrings, erector_spinae, core'
  when e.primary_muscle in ('gluteus_medius') then 'gluteus_maximus, tensor_fasciae_latae, core'
  when e.primary_muscle in ('adductors') then 'gracilis, hamstrings, core'
  when e.primary_muscle in ('hip_flexors','iliopsoas') then 'rectus_femoris, core'
  when e.primary_muscle in ('gastrocnemius','soleus','calves','gastrocnemius_soleus') then 'tibialis_posterior, intrinsic_foot_muscles'
  when e.primary_muscle in ('tibialis_anterior','peroneals','peroneus_longus','ankle_complex','tibialis_posterior','lower_leg','lower_extremity') then 'calves, intrinsic_foot_muscles, gluteus_medius'
  when e.primary_muscle in ('intrinsic_foot_muscles','plantar_fascia','flexor_digitorum_brevis') then 'tibialis_posterior, calves'
  when e.primary_muscle in ('obliques','quadratus_lumborum') then 'transverse_abdominis, gluteus_medius'
  when e.primary_muscle in ('transverse_abdominis','rectus_abdominis','multifidus','pelvic_floor','diaphragm') then 'obliques, erector_spinae'
  when e.primary_muscle in ('erector_spinae','lower_back','lumbar_extensors') then 'glutes, multifidus, hamstrings'
  when e.primary_muscle in ('thoracic_extensors','thoracic_rotators') then 'erector_spinae, obliques, lower_trapezius'
  when e.primary_muscle in ('deep_neck_flexors','deep_cervical_flexors','longus_colli','longus_capitis','cervical_stabilizers') then 'sternocleidomastoid, scalenes'
  when e.primary_muscle in ('sternocleidomastoid','scalenes','suboccipitals','upper_trapezius','levator_scapulae') then 'deep_neck_flexors, levator_scapulae'
  when e.primary_muscle in ('lower_trapezius','middle_trapezius','rhomboids','trapezius') then 'rear_deltoids, rotator_cuff, serratus_anterior'
  when e.primary_muscle in ('serratus_anterior') then 'anterior_deltoid, upper_pectorals, triceps'
  when e.primary_muscle in ('rotator_cuff','infraspinatus','posterior_capsule','posterior_shoulder','posterior_deltoid','rear_deltoids') then 'rear_deltoids, rhomboids, lower_trapezius'
  when e.primary_muscle in ('shoulders','deltoids','anterior_deltoid') then 'triceps, upper_trapezius, serratus_anterior'
  when e.primary_muscle in ('chest','pectorals','pectoralis_major','upper_pectorals','lower_pectorals') then 'triceps, anterior_deltoid'
  when e.primary_muscle in ('lats','latissimus_dorsi','upper_back') then 'biceps, rhomboids, rear_deltoids'
  when e.primary_muscle in ('biceps','biceps_brachii','brachialis','brachioradialis') then 'forearm_flexors, anterior_deltoid'
  when e.primary_muscle in ('triceps') then 'anconeus, anterior_deltoid'
  when e.primary_muscle in ('wrist_flexors','wrist_extensors','forearm_flexors','forearm_rotators','pronator_teres','supinator','extensor_carpi_radialis_longus','abductor_pollicis_longus','flexor_digitorum','extensor_digitorum') then 'brachioradialis, forearm_flexors, wrist_extensors'
  when e.primary_muscle in ('hip_capsule','piriformis','hip_external_rotators') then 'glutes, adductors'
  else 'core'
end
where e.stage is null
  and (e.secondary_muscles is null or e.secondary_muscles = '');

-- Nerve-glide drills have no muscular target.
update public.exercises set secondary_muscles = null where secondary_muscles = 'none';

-- Never repeat the primary mover inside the secondary list.
update public.exercises e
set secondary_muscles = nullif(array_to_string(array_remove(string_to_array(replace(secondary_muscles, ', ', ','), ','), e.primary_muscle), ', '), '')
where stage is null and secondary_muscles is not null;
