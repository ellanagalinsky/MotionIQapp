# Adding your own exercises

Programs are generated from the `exercises` table in Supabase. To add exercises:

1. Copy `exercises_template.csv`, open it in Numbers or Excel, one exercise per row.
   `examples.csv` has one finished row of each kind to copy from.
2. Check it (nothing is written):

   ```bash
   python3 tools/catalog/import_exercises.py my_exercises.csv
   ```

   The script reads the live catalog, validates every value against the vocabulary
   below, assigns ids, fills defaults, and prints what it would write. Fix anything
   marked ✗ and run again.
3. Write it:

   ```bash
   python3 tools/catalog/import_exercises.py my_exercises.csv --apply
   ```

   The app downloads the catalog on launch, so new rows appear the next time it opens.

Credentials: `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` in `tools/catalog/.env`
(see `.env.example`) or in `tools/exercise-videos/.env`. Never commit either file.

## Updating a row

Put the row's id in `exercise_id` (find it in the Supabase Table Editor) and fill the
required columns plus the ones you want to change. On an update, a blank column keeps
the catalog's current value.

## Columns

Required: `name`, `primary_muscle`, `movement_pattern`, `equipment`, `exercise_type`.

| Column | Values |
|---|---|
| `exercise_id` | Leave blank and one is assigned: `EX1001`…, `PRE051`… for prehab, `REHAB_KNEE_006`… for rehab. Fill it only to update an existing row. |
| `name` | Unique. Near-duplicates of catalog names are rejected ("Banded X" and "X with band" count as the same). |
| `primary_muscle` | One muscle key, e.g. `quadriceps`, `glutes`, `gluteus_medius`, `lats`, `upper_back`, `chest`, `shoulders`, `rotator_cuff`, `core`, `obliques`. Must already exist in the catalog unless you pass `--allow-new-muscles`. |
| `secondary_muscles` | Comma list of muscle keys. |
| `movement_pattern` | `squat`, `hinge`, `lunge`, `push`, `pull`, `overhead_press`, `carry`, `rotation`, `anti_rotation`, `isometric_stability`, `mobility`, `gait_locomotion` |
| `equipment` | One token (a comma list is allowed): `bodyweight`, `barbell`, `dumbbell`, `kettlebell`, `cable_machine`, `machine`, `resistance_band`, `pull_up_bar`, `rings`, `landmine`, `trap_bar`, `ez_bar`, `trx_suspension`, `bench`, `box`, `rack`, `medicine_ball`, `stability_ball`, `bosu`, `foam_roller`, `sled`, `smith_machine`, `battle_rope`, `weight_plate`. The app hides a row from users who do not own the equipment. |
| `exercise_type` | `strength`, `rehab`, `prehab`, `isometric`, `mobility`, `plyometric` |
| `strength_tier` | Required for strength rows: `1` main lift (bench, squat, deadlift, overhead press, row, pull-up), `2` secondary compound, `3` loaded accessory, `4` bodyweight regression. A rehab or isometric row with a tier can also be picked as an accessory (calf raises, for example). |
| `split_focus` | `push`, `pull`, `lower`, `core`, `mobility`, `rehab`. Defaults from the pattern when blank. |
| `default_sets`, `default_reps_or_duration` | Required for rehab, prehab, isometric and mobility rows, e.g. `3` and `45 sec`, `12 reps`, `10 reps × 5 sec hold`. Strength rows get sets and reps from the program goal, so leave them blank or give a guide such as `6-10 (1-3 RIR)`. |
| `unilateral` | `true` or `false` |
| `body_region` | Required for rehab and prehab rows: `abdominal`, `achilles`, `ankle`, `cervical`, `core`, `elbow`, `foot`, `general`, `hamstring`, `hip`, `knee`, `lower_back`, `shoulder`, `thoracic`, `wrist` |
| `rehab_phase` | Required for rehab rows: `acute`, `subacute`, `return_to_function`, `return_to_sport`. The rehab generator only offers a row once the user's injury has reached its phase. |
| `clinical_notes` | Free text shown as coaching cues. |
| `cervical_load`, `lumbar_load`, `axial_compression`, `shoulder_load`, `impact_load`, `stability_demand`, `balance_complexity` | 0 to 10. The injury filter reads these to keep a lift away from a sore joint. Blank is allowed: the app then derives them from the pattern and equipment, which is coarser than a score you set. |

## What the planner does with a row

- Strength days fill pattern slots (squat, hinge, push, pull, …) from rows with a
  `strength_tier`, preferring tier 1 for main lifts and rotating tier 3 and 4 as
  accessories. A strength row without a tier is never chosen.
- Rehab days come from `is_rehab` rows matching the injury's `body_region` and phase.
- Prehab openers come from `is_prehab` rows whose id starts with `PRE`.
- The `contraindications` table (which exercises a diagnosis rules out) has no rows for a
  new exercise, so blocking by diagnosis does not apply to it; the load scores and the
  joint caps are what protect an injured user. Fill the scores for anything heavy.
