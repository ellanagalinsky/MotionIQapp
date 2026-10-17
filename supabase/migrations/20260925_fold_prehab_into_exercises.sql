-- Applied to project lesgyzngwjihqtpzlvla on 2026-09-25 via Supabase MCP
-- (migration: fold_prehab_exercises_into_exercises).
--
-- Prehab and rehab keep separate roles (is_prehab / is_rehab flags) but now
-- share one catalog table. The 50 prehab rows already existed in `exercises`
-- as PRE001–PRE050; this carries over the one column only prehab_exercises
-- had, backfills defaults, and retires the standalone table (renamed, not
-- dropped). The app's prehab fetch reads
--   exercises where is_prehab and stage is null and exercise_id like 'PRE%'.

alter table public.exercises add column if not exists target_structure text;

update public.exercises e
set target_structure        = coalesce(e.target_structure, p.target_structure),
    injury_prevention_focus = coalesce(e.injury_prevention_focus, p.injury_prevention_focus),
    linked_injury_ids       = coalesce(e.linked_injury_ids, p.linked_injury_ids),
    default_sets            = coalesce(e.default_sets, p.sets),
    default_reps_or_duration= coalesce(e.default_reps_or_duration, p.reps_or_duration),
    frequency               = coalesce(e.frequency, p.frequency),
    clinical_notes          = coalesce(e.clinical_notes, p.clinical_notes),
    is_prehab               = true
from public.prehab_exercises p
where e.exercise_id = p.prehab_id;

insert into public.exercises (exercise_id, name, movement_pattern, equipment, primary_muscle, is_prehab, is_rehab,
    target_structure, injury_prevention_focus, linked_injury_ids, default_sets, default_reps_or_duration, frequency, clinical_notes)
select p.prehab_id, p.name, 'mobility', 'bodyweight', coalesce(p.target_structure, 'core'), true, false,
    p.target_structure, p.injury_prevention_focus, p.linked_injury_ids, p.sets, p.reps_or_duration, p.frequency, p.clinical_notes
from public.prehab_exercises p
where not exists (select 1 from public.exercises e where e.exercise_id = p.prehab_id);

alter table public.prehab_exercises rename to prehab_exercises_legacy;
