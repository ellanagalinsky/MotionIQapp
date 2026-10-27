-- Bridge between the app's injuries and the clinical rule tables.
--
-- The 12,119 contraindication rows, 458 modifications and 458 progressions are
-- keyed by "Injuries".injury_id (INJ001…INJ255). The app only knows a body
-- region, a side, a severity and, when the user picked a diagnosis, a catalog
-- id such as KNEE_ACL. Nothing could match an INJ id, so none of those rules
-- ever applied. These three columns make the match possible:
--
--   region_key     the app's own region vocabulary (knee, lower_back, neck …)
--   severity_level 1 mild / 2 moderate / 3 severe when the diagnosis name
--                  implies one (Grade 2, (Mild), Post-op <6mo …); null = any
--   catalog_id     the injury_catalog diagnosis this row describes, when clear
--
-- Side stays in the existing `side` column (left / right / bilateral).

alter table "Injuries"
  add column if not exists region_key text,
  add column if not exists severity_level smallint;

comment on column "Injuries".region_key is
  'App region key: neck, upper_back, lower_back, core, shoulder, elbow, wrist, hip, hamstring, knee, ankle';
comment on column "Injuries".severity_level is
  '1 mild, 2 moderate, 3 severe when the diagnosis name implies one; null applies at any severity';

-- Region: spine rows are split by vertebral level into the app's three spine keys.
update "Injuries" set region_key = case
  when body_region = 'spine' and injury_name ~ 'Disc C'          then 'neck'
  when body_region = 'spine' and injury_name ~ 'Disc T(6|8|10)-' then 'upper_back'
  when body_region = 'spine'                                      then 'lower_back'   -- L levels and T12-L1
  when body_region = 'cervical'                                   then 'neck'
  when body_region = 'foot_ankle'                                 then 'ankle'
  when body_region = 'abdominal'                                  then 'core'
  else body_region                                                                    -- knee, hip, shoulder, elbow, wrist, hamstring
end;

-- Severity implied by the diagnosis name. First match wins.
update "Injuries" set severity_level = case
  when injury_name ~* '\(Mild\)|Grade 1|Post-op >8wk'                                     then 1
  when injury_name ~* '\(Moderate\)|Grade 2|Partial|6-12mo'                               then 2
  when injury_name ~* '\(Severe\)|Grade 3|\(Full\)|Rupture|Fracture|<6mo|<8wk|Dislocation|Avascular|Stenosis' then 3
  else null
end;

-- Diagnosis link to injury_catalog, where the name makes it unambiguous.
update "Injuries" set catalog_id = case
  -- lumbar / thoracic / cervical discs
  when injury_name ~ 'Disc L4-L5'              then 'LUMB_L4L5'
  when injury_name ~ 'Disc L5-S1'              then 'LUMB_L5S1'
  when injury_name ~ 'Disc L3-L4'              then 'LUMB_L3L4'
  when injury_name ~ 'Disc (L1-L2|T12-L1)'     then 'LUMB_L1L2'
  when injury_name ~ 'Disc T(6|8|10)-'         then 'THOR_T6T8'
  when injury_name ~ 'Disc C4-C5'              then 'CERV_C5'
  when injury_name ~ 'Disc C5-C6'              then 'CERV_C6'
  when injury_name ~ 'Disc C6-C7'              then 'CERV_C7'
  when injury_name ~ 'Disc C7-T1'              then 'CERV_C8'
  -- neck
  when injury_name ~ 'Radiculopathy C5-C6'     then 'CERV_C6'
  when injury_name ~ 'Radiculopathy C6-C7'     then 'CERV_C7'
  when body_region = 'cervical'                then 'NECK_TENSION'
  -- knee
  when injury_name ~ 'ACL'                                         then 'KNEE_ACL'
  when injury_name ~ 'Meniscus'                                    then 'KNEE_MENISCUS'
  when injury_name ~ 'Patellar Tendinopathy|Patellofemoral'        then 'KNEE_PATELLA'
  when injury_name ~ 'LCL|MCL|PCL|Patellar Fracture|Quadriceps Tendon' then 'KNEE_DISLO'
  when injury_name ~ 'Knee OA|IT Band'                             then 'KNEE_PAIN'
  -- shoulder
  when injury_name ~ 'Rotator Cuff'                                then 'SHLDR_RC'
  when injury_name ~ 'Impingement'                                 then 'SHLDR_IMPINGE'
  when injury_name ~ 'Dislocation|Instability'                     then 'SHLDR_INSTAB'
  when body_region = 'shoulder'                                    then 'SHOULDER_PAIN'
  -- hip
  when injury_name ~ 'Hip Flexor|Iliopsoas'                        then 'HIP_FLEX'
  when injury_name ~ 'Piriformis|Trochanteric'                     then 'GLUTE_PAIN'
  when injury_name ~ 'Stress Fracture|Avascular'                   then 'HIP_FRACTURE'
  when injury_name ~ 'Snapping'                                    then 'HIP_TIGHTNESS'
  when body_region = 'hip'                                         then 'HIP_PAIN'
  -- foot and ankle
  when injury_name ~ 'Sprained Ankle|High Ankle'                   then 'ANKLE_SPRAIN'
  when injury_name ~ 'Achilles'                                    then 'CALF_STRAIN'
  when injury_name ~ 'Foot Fracture'                               then 'FOOT_FRACTURE'
  -- elbow
  when injury_name ~ 'Lateral Epicondylitis'                       then 'ELBOW_LAT'
  when injury_name ~ 'Medial Epicondylitis'                        then 'ELBOW_MED'
  when injury_name ~ 'Radial Head Fracture'                        then 'ELBOW_FRACTURE'
  when body_region = 'elbow'                                       then 'ELBOW_PAIN'
  -- wrist
  when injury_name ~ 'Distal Radius Fracture'                      then 'WRIST_FRACTURE'
  when body_region = 'wrist'                                       then 'WRIST_PAIN'
  -- abdominal
  when injury_name ~ 'Abdominal Strain'                            then 'CORE_STRAIN'
  when body_region = 'abdominal'                                   then 'ABD_INJURY'
  else null                                                                           -- hamstring, plantar, Morton's… stay region-level
end
where catalog_id is null;

create index if not exists injuries_region_key_idx on "Injuries" (region_key);
