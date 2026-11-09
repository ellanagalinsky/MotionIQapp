-- Catalog vocabulary cleanup (2026-11-09)
--
-- 1. Equipment: one spelling per implement, lowercase snake_case, so the
--    importer's vocabulary and the app's token matching have a single form
--    ("Bodyweight"/"bodyweight", "Resistance Band"/"resistance_band",
--    "Cable Machine"/"cable_machine" were all present). Rows with no
--    equipment are bodyweight (the app already treated NULL that way).
-- 2. Unilateral flags: 23 single-leg / single-arm / split-squat rows were
--    NULL. The planner files a unilateral squat under the lunge slot and
--    prescribes it per side, so the flag matters.
-- 3. Strength tiers: tier 1 is the lift a block is built around. Specialty
--    variants (paused, deficit, pin, Zercher, Z-press, push press, good
--    morning, overhead squat) are secondary lifts; demote them to tier 2.
--    The app's name preferences already skipped them for primaries; the
--    data now says the same thing.

update public.exercises
set equipment = lower(regexp_replace(trim(equipment), '[\s\-]+', '_', 'g'))
where equipment is not null
  and equipment <> lower(regexp_replace(trim(equipment), '[\s\-]+', '_', 'g'));

update public.exercises set equipment = 'battle_rope' where equipment = 'battle_ropes';
update public.exercises set equipment = 'bodyweight' where equipment is null;

update public.exercises
set unilateral = true
where coalesce(unilateral, false) = false
  and (
       name ilike '%single-leg%' or name ilike '%single leg%'
    or name ilike '%single-arm%' or name ilike '%single arm%'
    or name ilike '%one-arm%'    or name ilike '%one arm%'
    or name ilike '%split squat%' or name ilike '%bulgarian%'
    or name ilike '%lunge%'
    or name ilike '%step-up%'    or name ilike '%step up%'
    or name ilike '%pistol%'     or name ilike '%suitcase%'
  )
  and name not ilike '%single + double%';

update public.exercises
set strength_tier = 2
where strength_tier = 1
  and name in (
    'Anderson Squat', 'Block Pull', 'Decline Barbell Press', 'Good Morning',
    'Hip Thrust with Pause', 'Overhead Squat', 'Pause Squat', 'Paused RDL',
    'Push Press', 'Rack Pull', 'Snatch-Grip Deadlift', 'Z-Press', 'Zercher Squat',
    'Barbell Reverse Lunge', 'Hex Bar Deadlift with High Handles',
    'Close-Grip Bench Press', 'Neutral-Grip Pull-Up', 'T-Bar Row', 'Seal Row', 'Hack Squat'
  );

-- A bodyweight hip thrust is an accessory, not a main hinge
update public.exercises
set strength_tier = 3
where name = 'Hip Thrust' and strength_tier = 1 and equipment = 'bodyweight';
