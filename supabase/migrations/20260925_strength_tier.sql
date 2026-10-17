-- Applied to project lesgyzngwjihqtpzlvla on 2026-09-25 via Supabase MCP
-- (migration: exercises_strength_tier).
--
-- strength_tier drives selection order on strength days:
--   1 primary compound   barbell / trap-bar multi-joint lifts
--   2 secondary compound DB / KB / machine / cable / landmine multi-joint, loaded unilateral
--   3 accessory          loaded isolation, carries, anti-rotation, bodyweight compounds
--   4 regression         bodyweight / band-only regressions and activation drills
--   NULL                 not strength work (rehab, prehab, mobility)
-- The selector fills compound slots tier-first (after the contraindication
-- guard), so a Rehab + Full Strength day leads with the heaviest lifts that
-- are still safe for the injury, and only reaches tier 4 when nothing else fits.

alter table public.exercises add column if not exists strength_tier smallint
  check (strength_tier between 1 and 4);

-- Hip thrust: bar on the hips, not the spine.
update public.exercises set axial_compression = 3 where stage is null and name ilike '%hip thrust%';

-- (tier assignment: see the CASE in the applied migration; explicit tier-1 and
--  tier-2 name lists, tier-4 regression list, everything else tier 3)
