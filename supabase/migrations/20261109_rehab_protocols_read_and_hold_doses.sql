-- 1. rehab_protocols had row level security on with no policy, so the app's
--    anon key read zero rows and the diagnosis protocols never reached a
--    programme. Same read policy as Injuries, exercises and progressions.
create policy "public read" on public.rehab_protocols
  for select using (true);

-- 2. Four isometric rows double-counted their dose: "5 reps × 45 sec" with
--    default_sets = 5 reads as 25 holds (the Rio protocol is 5 × 45 s), and
--    the duration estimator priced a wall sit at 22 minutes, which crowded
--    the rest of a lower-body day out of the session. One number per row.
update public.exercises
set default_reps_or_duration = '45 sec'
where exercise_id in ('REHAB_KNEE_004', 'REHAB_ACH_004', 'REHAB_SHLDR_004')
  and default_reps_or_duration = '5 reps × 45 sec';

update public.exercises
set default_sets = 3
where exercise_id = 'REHAB_KNEE_001' and default_sets = 5;
