# Program algorithm review (2026-10-19)

Scope: the on-device program builder (`ProgramBuilderViewModel` → `WorkoutGenerator`
and its helper services), the catalog it reads from Supabase, and the week-to-week
progression in `AppState.completeWorkout`. The AI path (`ProgramAlgorithmService`)
is off and was reviewed only for what it would add.

Evidence: full read of the generator code, SQL profiling of the live catalog
(500 unstaged exercises, 12,119 contraindication rows, 458 modifications,
458 progressions, 255 `Injuries` rows), and programs generated in the simulator.

---

## 1. Rules the algorithm believes it applies but cannot (silent failures)

These are the highest-value fixes. Each one is a data-shape mismatch, so the code
runs without error and the rule simply never fires.

**Phase 1 status (2026-10-20): items 1–5 and 7 are fixed; see "Phase 1 changes"
at the end. Item 6 is Phase 3.**

1. **Contraindications table is effectively unused.** `contraindications.injury_id`
   holds catalog ids (`INJ001`…`INJ255`). The filter compares them with the app's
   region keys (`knee`, `lower_back`…), which never match, and falls back to
   searching `clinical_reasoning` for the region word. 8,899 of 12,119 rows mention
   no region word at all, and the spine rows (9,648, 80% of the table) never match
   because the app's key is `lower_back` and the prose never says "lower back".
   Net effect: a back injury gets zero protection from this table.
   `ExerciseClassifier` gate 3 has the same mismatch (`"INJ001".contains("knee")`).
   Files: `ExerciseFilterService.swift` (filterWithSubstitutions, step 2),
   `ExerciseClassifier.swift`, `ModificationService.isContraindicated`.
   *Found while fixing:* the app fetched the table with `select=*`, and the REST
   API caps a response at 1,000 rows, so even the matching logic only ever saw
   the first 1,000 of 12,119 rows (all for the first four spine diagnoses).

2. **Modifications can never substitute.** The app treats `modifications` as an
   exercise-to-exercise swap table, but the rows are *descriptions* of how to
   modify the base lift ("Back Squat – Seated Variant", load_change −1) with no
   target exercise. `AppState` sets `modifiedExerciseId = mod_id`, which is then
   looked up as an exercise UUID. Result: substitutions are always empty, and
   `FlareGuard.rewrite` always drops instead of swapping.

3. **Progressions never load.** `SupabaseProgression` requires `id`,
   `target_exercise_id` and `direction`; the table has `prog_id`, `type`, `name`.
   Decoding fails, the catalog is empty, and `ProgressionSelector.regressIfNeeded`
   is a no-op. Even decoded, the rows name variants that do not exist as exercises
   (0 of 458 names match an exercise), so the "regress to an easier variant" idea
   needs a different data source.

4. **Clinical tolerances (`Injuries.load_tolerance`) mostly ignored.**
   `InjuryToleranceBuilder` matches rows on `body_region == app region key`.
   The DB uses `spine`, `foot_ankle`, `abdominal`, `cervical`; the app uses
   `lower_back`, `ankle`, `core`, `neck`. Only knee, hip, shoulder, elbow, wrist
   and hamstring line up.

5. **Catalog prescriptions and types are fetched, then discarded.**
   `exercise_type` (`isometric` 71 rows, `plyometric` 17) and
   `default_sets` / `default_reps_or_duration` ("10 × 5 s", "15 reps, 3 s lower",
   "45s") are decoded and never used. `Exercise.isIsometric` depends on a movement
   tag that `toExercise()` never sets, so every hold gets a rep range (a plank is
   prescribed "8-15 reps"), eccentric protocols lose their tempo, and plyometric
   rows are caught only by their impact score.

6. **Clinical tables the app never reads.** `rehab_protocols` (216 rows:
   diagnosis × phase with exercise lists and typical weeks), `muscle_recovery_windows`
   (per-muscle recovery hours and weekly frequency) and `injury_catalog` (54
   diagnoses; the app ships 30 of them hard-coded). Meanwhile `WorkoutGenerator`
   carries its own hard-coded PT lists (3 knee, 3 shoulder… exercises) created with
   fresh UUIDs, which is what forced the name-based exclusion workaround for flares.

7. **Dead filters.** `WorkoutEngine.filterExercises` keys on `injuryTags` and
   `Injury.isSafe` on `Exercise.contraindications`; both arrays are always empty for
   catalog rows. `DBTables.rehabExercises` names a table that does not exist (the
   fetch correctly reads `exercises` instead).

### Catalog gaps surfaced by Phase 1 (data work, not code)

- **No bodyweight pulling exercises.** Of the 173 strength rows, the bodyweight
  ones are 11 hinge, 6 lunge, 6 squat, 6 push and 0 pull. A person who owns no
  equipment gets a Pull day made of rehab rows and a 2-exercise Push day. Add
  inverted rows (table, towel, doorframe), towel rows and similar, or treat a
  pull-up bar as the minimum kit for pulling.
- **Modifications and progressions cover four regions only.** All 458 rows of each
  table are written for neck (166), lower back (138), upper back (81) and hip (73)
  diagnoses. Knee, shoulder, ankle, elbow and wrist injuries get no coaching
  notes until rows are authored for them.
- **A mild disc diagnosis blocks every squat.** `INJ001` "Herniated Disc L5-S1
  (Mild)" carries 138 severity-3 rows, including goblet and box squats. The app now
  honours that, so a mild back injury loses most of the lower-body strength pool.
  Worth a clinician's review of whether those rows should be severity 2 (keep with
  a modification) rather than 3.
- **9 diagnoses are not linked to a catalog entry** (hamstring strains and
  tendinopathies, plantar fasciitis, Morton's neuroma, turf toe, peroneal
  tendinopathy): they match by region only.

## 2. Program structure

8. **Pull day ships with 2 exercises** (verified in the simulator: Push 6, Pull 2,
   Legs 8, Upper 6, Lower 8). `selectBalanced` allows at most 2 exercises per
   movement pattern, and almost everything in the pull pool *is* the pull pattern.
   The same cap is why push days fill up with isometric and anti-rotation rows.
   Nothing computes weekly sets per muscle, so there is no volume target to fill.

9. **One fixed 5-day template per goal.** No days-per-week or session-length
   input reaches the builder (`ProgramAlgorithmInput` has both, but that path is
   off). Beginners get five sessions a week.

10. **Week 1 is copied verbatim to every week.** Only sets and RPE change. The
    scheme is labelled "Undulating" for most goals but nothing undulates. Deload
    runs on week 6 and the final week, so an 8-week program deloads in weeks 6 and 8
    with one normal week between.

11. **Every workout says "~50 min".** `estimatedDuration` is hard-coded when the
    AI is off; a one-exercise mobility day shows 50 minutes. `WorkoutEngine.
    estimateDuration` exists and is unused.

12. **Calisthenics and Hyrox are generic strength programs with new names.**
    Their day names ("Push Skill", "Run Intervals", "Station Circuit") fall through
    `exercisesForSplit`'s default case to the whole pool, nothing restricts
    calisthenics to bodyweight, and a "Run Intervals" day contains no running.
    "Return to Working Out" has no three-phase ramp; it is the rehab-strength
    prescription over the full pool.

13. **Equipment is never considered.** `User.equipment` exists; the builder ignores
    it. A bodyweight-only user gets barbell lifts. `WorkoutEngine.filterByEquipment`
    exists and is unused.

14. **A missed session freezes the program.** `currentWeek` advances only when
    every workout in the week is completed.

15. **Non-determinism.** Pools are shuffled at several stages, so regenerating gives
    an unrelated program and the same lift is not guaranteed to recur on the two
    upper days, which weakens double progression.

## 3. Injury logic

16. **Rehab phase is computed twice with different inputs.** The builder derives the
    phase from check-in pain; `selectBalanced` recomputes it from severity alone
    (severe ⇒ pain 7 ⇒ acute, forever). In acute, `isometricSlotCount` returns 999
    and the whole strength day becomes isometrics, regardless of how old the injury
    is or what the last check-in said.

17. **Seven overlapping safety layers with three vocabularies.** Region keys
    (`lower_back`), DB regions (`spine`), restriction tokens (`heavy_pull`), and
    movement patterns are matched across `ExerciseFilterService`,
    `ExerciseClassifier`, `InjuryTolerance`, `BodyRegionImpactMap`,
    `InjuryContraindicationGuard`, `WorkoutEngine.injuryRules` and `Injury.isSafe`.
    They disagree on exemptions and some are dead (see 7). Hard to reason about,
    hard to test.

18. **Region synonym gaps.** 56 rehab rows tagged `general` are excluded for every
    injury. `foot` and `achilles` are only partly covered.

19. **Flare guard treats mobility rows as strength.** Stretches whose pattern is
    `mobility` but are not flagged rehab/prehab get removed for the flared muscle.

20. **Near-duplicates in one session.** "Clamshell with Band" and "Banded
    Clamshell" appeared together; the catalog has 37 exact duplicate names and
    more near-duplicates. Dedupe is exact-name only.

## 4. Progression and loads

21. Double progression (`ProgressiveOverloadService`) is sound: fill the range,
    then +2.5% upper / +5% lower, rounded to plate steps. Two refinements: a single
    set below the range drops the load 5% immediately (usual practice is after two
    sessions), and RPE is never captured so effort cannot inform the decision.

22. Starting loads come only from history, which is right. Rehab loads are held,
    which is right.

---

## Recommended order

**Phase 1, data wiring (largest effect, lowest risk, no UI change)**
- Add a `region_key` to `Injuries` (or a mapping table) and match contraindications
  through it with severity; drop the prose fallback.
- Treat modifications as coaching notes on the base lift; stop pretending they are
  swaps. Fix or delete the progression decoder.
- Use `exercise_type` and `default_sets` / `default_reps_or_duration` for rehab,
  prehab, isometric and eccentric rows; set the isometric tag from `exercise_type`.
- Apply the user's equipment. Add `general` (and `foot`, `achilles`) to region
  synonyms. Compute `estimatedDuration`.

**Phase 2, structure**
- Replace "max 2 per pattern" with a per-day pattern plan and a weekly set budget
  per muscle (10 to 20 sets, beginners about 10), using `muscle_recovery_windows`
  for frequency. Keep the primary lift per pattern fixed across the week.
- Ask for days per week and session length; generate 3, 4 or 5-day templates.
- Rotate accessories per block and make the deload schedule one per block.
- Real templates for Calisthenics (bodyweight pool, skill ladders), Hyrox (running
  and station days) and Return to Working Out (three phases).
- Advance weeks by calendar or when the next week is started.

**Phase 3, clinical**
- One safety engine with one vocabulary, fed by the catalog tables; the others
  deleted. One phase computation shared by the builder and the generator.
- Use `rehab_protocols` (diagnosis × phase) as the rehab block source instead of
  hard-coded lists.
- Tests: generate every program × injury × equipment combination from a fixture
  catalog and assert day sizes, pattern balance, no contraindicated lifts, no
  duplicates, and durations.

---

## Phase 1 changes (2026-10-20)

- **Injury → rule bridge.** Migration `20261020_injury_rule_bridge.sql` adds
  `region_key` (the app's vocabulary) and `severity_level` (1–3 from the diagnosis
  name, null = any) to `Injuries`, and links 228 of 255 rows to an
  `injury_catalog` diagnosis. `Services/InjuryRuleIndex.swift` resolves each of
  the person's injuries to the matching clinical rows: same region and side, the
  picked diagnosis when one is linked, the person's severity grade. Its verdict
  for a set of contraindication rows is: severe → block; moderate → keep only with
  a modification note (for a mild, region-only match it just ranks lower); mild →
  rank lower.
- **Contraindications are fetched per injury, paged.** `fetchContraindications(
  injuryIDs:)` asks for the resolved ids only and pages 1,000 at a time (a mild
  lower-back injury pulls ~1,400 rows; the whole back region ~4,200). The old
  `select=*` was silently capped at 1,000. `AppState.refreshContraindications`
  reloads when the resolved id set changes.
- **Modifications are coaching notes.** `ModificationService.note` returns the
  catalog instruction ("Seated variant: perform seated to reduce axial load…")
  for the person's diagnosis, else for the same region and side at or below the
  severity. The filter and classifier keep such lifts with the note; without one,
  a moderate row removes the lift. Notes show as "Modified for your lower back: …".
- **Progressions decode and apply as notes.** `SupabaseProgression` now matches the
  real columns; `ProgressionSelector.regressionNote` attaches "Easier version while
  this heals: …" for a severe injury on a lift that loads it (or a demanding lift
  on a moderate one).
- **Clinical tolerances match.** `SupabaseInjury.resolvedRegionKey` maps `spine`,
  `cervical`, `foot_ankle`, `abdominal` to the app's keys.
- **Catalog types and doses are used.** `exercise_type` sets the isometric and
  plyometric tags; `default_sets` / `default_reps_or_duration` drive rehab,
  prehab, isometric and Block A prescriptions ("3 × 45 sec", "15 reps, 3 s lower"),
  one set fewer for a severe injury. `Exercise.isTherapeutic` replaces the four
  scattered rehab/prehab/mobility checks.
- **Equipment applies.** `Services/EquipmentAvailability.swift` keeps only
  exercises the person's kit allows (bodyweight and household items always pass;
  the pool is kept whole if gating leaves fewer than 25 rows).
- **Durations are computed** from sets, reps or hold time, rest and change-over
  (`WorkoutEngine.estimateDuration`), rounded to 5 minutes, for week 1 and every
  expanded week.
- **Rehab region synonyms** now include `general`, `foot`, `plantar`, `achilles`,
  `calf`, and the hamstring and shin regions; the whole rehab catalog is loaded so
  matching happens on device.
- **Flare guard** treats mobility rows as therapeutic, and its contraindication
  test resolves through the rule index. With no swap target in the catalog, an
  excluded exercise is dropped for the rest period (as before in practice).
- Removed: the exercise-swap substitution path, the dead `rawModifications` /
  `rawContraindications` plumbing, a pull-up-bar keyword that matched every
  barbell exercise, and the schema constants for tables that do not exist.
- **Generator safety fallback fixed.** When the week's no-repeat rule plus the
  injury filter emptied a day's pool, `WorkoutGenerator` fell back to the
  unfiltered pool, re-admitting contraindicated lifts. It now relaxes only the
  no-repeat rule; the injury filter is never relaxed.
- **Catalog corrections** (migration `20261027_exercise_catalog_corrections.sql`):
  9 rows that needed a band, cable, foam roller or pull-up bar were labelled
  bodyweight; 23 upper-body rehab rows (curls, wrist eccentrics, rotator-cuff
  rotations, prone Y raise, battle ropes) carried a hinge or gait pattern and so
  landed on leg days. Patterns, equipment and two split tags corrected.

### Verified in the simulator (2026-10-27)

- Bodyweight-only person, severe left ACL: every exercise in the Strength
  program is bodyweight; no squat, lunge, sled or step-up appears; catalog doses
  show as written ("3 × 20 reps/side", "2 × 60 sec"); durations 15–70 min by day.
- Full equipment, moderate lower-back pain, no diagnosis picked: resolves to 5
  clinical rows, fetches 1,390 contraindication rows in two pages, blocks every
  deadlift, squat and bent row, keeps seal rows and face pulls, and attaches
  catalog notes such as "Resistance band only: replace free weights with band…"
  to the lifts it kept with a modification.

---

## Phase 2 changes (2026-10-29 → 10-30)

The week is now planned from an explicit template instead of a name-matched
pool and a "two per pattern" cap. Files: `Services/ProgramTemplates.swift`
(templates), `Services/ProgramPlanner.swift` (slot filling, volume, expansion),
`Services/SyntheticExercises.swift` (run blocks), `Views/Programs/
SchedulePickerView.swift` (the new builder step).

- **Schedule.** The builder asks for days per week (3, 4, 5) and session length
  (30 to 75 min) after the goal; defaults follow experience level. A program
  remembers both. Onboarding's first program uses the defaults.
- **Templates per goal and day count.** Strength: full body ×3, upper/lower ×4,
  push/pull/legs/upper/lower ×5 (2 and 6 days also covered). Each day lists
  pattern slots with a role: primary, secondary or accessory. Rehab + Strength
  wraps the same days in a rehab opener and gives up one accessory; Rehab is
  two or three PT sessions plus mobility; Return to Working Out runs three
  phases (Re-establish: full body, 2 sets, RPE 5; Foundation: up to 4 days,
  RPE 6; Progression: the full split); Calisthenics has push, pull, lower and
  core skill days on a bodyweight pool with ladders; Hyrox has run intervals,
  a strength day, a compromised run, a station circuit and a long run.
- **Fixed primaries, rotating accessories.** The primary lift for each pattern
  is chosen once (coach's preferred lifts first: back squat, deadlift, bench,
  overhead press, barbell row, pull-up; specialised variants such as Z-press or
  snatch-grip go to secondary slots) and reused on every day and in every
  block. Accessories are re-picked each 4-week block, avoiding last block's.
- **Weekly volume per muscle.** A ledger credits primary movers a full set and
  secondary half; the target is 10 (beginner), 14, 17 or 20 (elite) sets a week,
  halved for conditioning. After the slots are filled, a top-up adds at most two
  accessories per day for the most under-served muscles, one per muscle, while
  the session stays inside its length; a trim takes sets off accessories for
  muscles far over the band. The Pull day now has five to seven exercises.
- **Session length is enforced** with the duration estimator: primaries always
  fit, everything else only while the estimate stays within the chosen minutes.
- **Blocks and deloads.** Four-week blocks: sets +1 from week 3, effort 7 → 8
  (strength), a deload (half sets, RPE 6) in the last week of each block for
  programs of 8 weeks or more. Calisthenics progresses reps (+2 a week) and moves
  one rung up the ladder per block. Rehab and Return-to-Working-Out never deload.
- **Day of week.** `Workout.dayNumber` is now the weekday the plan placed the
  session on, so Home's "today" matches the split. Programs carry
  `plannerVersion = 2`; the name-based split repair and the render-time split
  filter leave them alone.
- **Calendar weeks.** A program records `startedAt` when it becomes active and
  `AppState.syncProgramWeeks` moves `currentWeek` forward with the calendar on
  launch and foreground, so a missed session no longer freezes the program.
  Finishing a week early still advances it.
- **Catalog fixes along the way.** Overhead-press, row and press patterns now
  count as compounds (a pike push-up was filling isolation slots); rehab rows
  that carry a strength tier (calf raises, leg curls) are usable as accessories;
  near-duplicate names ("Banded Clamshell" / "Clamshell with Band") collapse.
- **Removed.** The per-goal 7-day switch, `exercisesForSplit`, `expandWeeks`,
  `qualifiesAsStrength` and the AI-first branch in the builder (the AI service
  stays for later; the switch is still off).

### Verified in the simulator (2026-10-30)

- Strength, 8 weeks, 4 days, 60 min, intermediate, no injury: Upper A / Lower A
  / Upper B / Lower B on Mon/Tue/Thu/Fri, 5 to 7 exercises a day at 60 to 65
  min, the same primaries in block 2 with different accessories.
- Hyrox, 8 weeks, 5 days: run intervals (4 × 1 km with a pacing note), a
  strength day, a compromised run with stations, a station circuit, a long run.
- Calisthenics, 8 weeks, 3 days: push, pull and lower skill days from a
  bodyweight pool; block 2 moved each ladder up a rung.
- Return to Working Out, 8 weeks, 4 days, moderate ACL: Re-establish full-body
  weeks 1–2 with the knee opener, Foundation weeks 3–5 as upper/lower, then
  Progression; upper days untouched by the knee, lower days restricted to
  goblet squats, hip thrusts and calf work.
- Rehab + Strength, 4 weeks, 3 days, moderate ACL: upper day at full strength,
  lower and full days opening with clamshell, single-leg balance, terminal knee
  extension and wall sit.

### Seen during Phase 2 verification, left for Phase 3

- A moderate knee injury blocks every hinge (deadlift, RDL) through the knee's
  axial-compression cap, so lower days get two lifts. The caps are a proxy for
  loaded squatting and should not apply to hinges; the single safety engine in
  Phase 3 should use pattern tokens for that.
- The Rehab goal can be picked without an active injury in the builder's goal
  list (the Programs grid gates it); the resulting day is a grab-bag.
- The catalog has no non-rehab calf raise and no bodyweight pulling exercise;
  the planner works around the first, not the second.

### Seen during verification, left for the next phases

- A Push day took three face-pull variants because rear deltoids count as a push
  muscle in `exercisesForSplit`; the per-day pattern plan (Phase 2) replaces
  that muscle-list matching.
- Lifts the classifier keeps "with a modification" are still removed by the
  generator's own muscle and biomechanical filters, so the note rarely reaches a
  leg day for a back injury. The two layers disagree; Phase 3 merges them.
- With a back injury, leg days fill from region-agnostic rehab rows (plantar
  fascia stretches, ankle alphabet). Phase 2's day plan should ask for
  lower-body rehab that matches the injury or the day's muscles.
- Modification rows are generated content of uneven fit ("TRX assisted" on a
  cable internal rotation); a clinician should review them before they are
  shown prominently.

---

## Phase 3 changes (2026-11-09): one safety engine, clinical protocols, coaching corrections

Full pass over the planner, the generator, the safety layers, the progression
engine and the catalog, as coach and clinician. What changed and why.

### Safety: one engine, judged on the right joint

- **`Services/InjurySafetyEngine.swift`** is now the only place that decides
  whether an exercise is safe. Four gates in a fixed order: restriction tokens
  for the region and diagnosis (overhead for a shoulder, hinge for a sore
  back), the lift's compression and shear on the injured joint itself, the
  whole-body caps (cervical and axial load for a neck, lumbar for a back,
  impact and balance for a knee, ankle or hip), then the diagnosis's clinical
  rows. A catalog modification keeps the lift with its note at any gate. The
  builder's strength pools, rehab days and openers all call it;
  `ExerciseClassifier` is a thin wrapper over it. The classifier's own caps
  gate, the guard's token gate and the filter's joint gate no longer run as
  three separate opinions.
- **A knee no longer blocks deadlifts.** The knee caps capped axial
  compression (a spinal score; a deadlift scores 8) and stability demand (a
  standing curl scores 6), which removed every hinge and most standing
  upper-body work for a sore knee. Knee, ankle and hip caps now cover impact
  and balance only; loaded squatting is handled by the joint-specific caps,
  which judge a knee on knee load. Joint thresholds moved to mild ≥9/≥8,
  moderate ≥7/≥6, severe ≥5/≥4 (compression/shear), so a mild injury loses
  only the heaviest loading of that joint and a moderate knee keeps lunges
  and step-ups while losing loaded squats.
- **Muscle names map correctly.** `MuscleGroup.from` filed "peroneus longus",
  "extensor carpi radialis longus" and "abductor pollicis longus" under
  *neck* through the bare "longus" token, "pronator teres" under the rotator
  cuff, and "posterior shoulder", "lower leg" and "supinator" nowhere. A neck
  injury was therefore excluding ankle and elbow rehab rows. Specific names
  now precede the short tokens.

### Clinical protocols drive rehab

- The `rehab_protocols` table (216 rows: 54 diagnoses × 4 phases, with
  doses) was never read. Every one of its 1,247 exercise names matches a
  catalog row. The app now fetches it (`SupabaseService.fetchRehabProtocols`),
  and when an injury is linked to a diagnosis, the rehab day opens with up to
  four exercises from the protocol for the person's current phase, dosed as
  the protocol writes them ("3×10 RPE 2" → 3 × 10 at RPE 2), and a hybrid
  day's opener takes up to two. The generic tiers fill the rest. Injuries
  without a diagnosis behave as before.
- Rehab days are capped at six exercises, mobility days at five, and the
  prehab activation pair rotates through the week instead of repeating the
  same two moves every day.

### Coaching corrections

- **Beginners start on the right implements.** Primary and secondary lifts
  for a beginner prefer goblet squat, leg press and box squat; trap-bar and
  Romanian deadlift; dumbbell bench and push-ups; dumbbell overhead and
  landmine press; chest-supported, cable and dumbbell rows; pulldowns and
  assisted pull-ups. The barbell tiebreak is off for beginners. Beginners on
  a strength goal lift 3 × 6–10 on compounds instead of 8–12.
- **Secondary compounds in a strength block work at 6–8**, not 3–6: the
  second lift in a family builds the muscle behind the main lift rather than
  peaking it.
- **Deload never falls on the programme's last week.** A 16-week programme
  deloads in weeks 4, 8 and 12 and finishes on a full week.
- **Runs progress by distance, not sets.** Interval sessions add one effort
  from week 3 of a block; a continuous run adds a kilometre (four minutes on
  a machine) a week from week 3; a deload halves the efforts or takes a
  third off the distance. Runs carry their own effort (RPE 8 for intervals
  and compromised runs, 5 for long and easy). Before this, the set bump
  turned "6 km easy" into "2 × 6 km easy".
- **Load drops on the second miss, not the first.** Double progression held
  or raised correctly but cut the load 5% the first time one set fell below
  the range. One bad session is noise (sleep, stress, a long day). The record
  now keeps a short-session streak; the first miss holds with a warning, the
  second in a row drops the load.
- **Rehab goals need an active injury.** The builder's goal list now greys
  out Rehab and Strength & Rehab until an injury is active, and Hyrox until
  intermediate experience, with the reason shown under the description. The
  Programs grid already did this; the builder did not.

### Catalog

- Migration `20261109_catalog_vocabulary_cleanup.sql`: equipment is one
  lowercase snake_case token per implement (eleven spellings collapsed, 29
  NULLs set to bodyweight); 23 single-leg, single-arm and split-squat rows
  that had no unilateral flag now carry it; twenty specialty variants
  (paused, deficit, pin, Zercher, Z-press, push press, good morning,
  overhead squat, and the machine and close-grip variants) moved from tier 1
  to tier 2, leaving seventeen true main lifts in tier 1.
- Six rows added through `tools/catalog/import_exercises.py`: Doorway Towel
  Row and Table Inverted Row (the first bodyweight pulling exercises in the
  catalog), and four loaded calf raises (dumbbell standing, barbell standing,
  dumbbell seated, single-leg dumbbell), so a bodyweight-only Pull day and
  the calf accessory slot have real strength rows to draw from.
- Equipment shows as "Cable Machine" rather than "cable_machine" on the
  exercise screen; band and bodyweight rows no longer ask for a load.

### Tests (`MotionIQTests/ProgramPlannerTests.swift`)

Programmes are generated from a snapshot of the live catalog
(`MotionIQTests/Fixtures/`, 506 exercises, 255 injury rows, 216 protocols) and
checked rather than eyeballed. The matrix test builds every goal × 3/4/5 days ×
beginner/intermediate × no injury / moderate ACL / mild lower back (8 weeks,
60 min, full gym) and asserts: every week has its sessions, no day is empty,
no lift repeats in a session, every session is within 15 minutes of the chosen
length, and with an injury nothing the safety engine blocks appears anywhere.
Focused tests cover the fixed primaries, the knee-keeps-hinges rule, beginner
implements and rep ranges, calisthenics kit, run progression, protocol openers,
the two-strike load rule, the muscle mapper, protocol dose parsing and the
joint-specific gates. All 13 pass (2026-11-09). Run them with:

    xcodebuild test -project MotionIQ/MotionIQ.xcodeproj -scheme MotionIQ \
      -destination 'platform=iOS Simulator,id=<UDID>' -only-testing:MotionIQTests -skipMacroValidation

The first run found two more defects, both fixed: a mild lower-back injury
banned running through an impact cap meant for jumping (caps rewritten per
severity), and weeks 3 and 4 ran 20 minutes over the chosen length because
every lift gained a set; the extra set now comes back off accessories, then
secondaries, until the session fits.

### Verified in the simulator (2026-11-09)

Strength, 4 weeks, 4 days, 60 min, intermediate, moderate left ACL, full gym:
Upper A = bench, bent-over row, dumbbell overhead press 6–8, assisted pull-up
6–8, triceps and chest accessories; Upper B = barbell overhead press and
pull-up as primaries, close-grip bench and Pendlay row at 6–8; Lower A opens
with the band walk and clamshell, then two subacute-protocol items (terminal
knee extension, mini squat), then trap-bar deadlift, walking lunge, sliding
leg curl and a calf raise; Lower B the same opener, conventional deadlift,
reverse lunge, lunge and calf accessories. 60–65 minutes a day. Before Phase 3
the same profile got two lifts on each lower day.

### Left for later

- The `contraindications`, `modifications` and `progressions` tables still
  cover four regions well and knee, shoulder, ankle, elbow and wrist thinly;
  the joint caps and protocols carry those regions for now.
- A moderate knee still has no loaded squat at all (every squat profile
  scores ≥7 on knee compression). Partial-range leg press or box squat to a
  high box would be the clinical middle ground; the catalog has no such row.
- The live "generate a workout" path on the Body tab still goes through
  `ExerciseFilterService` and the generator's own muscle filters; it should
  call the safety engine as the builder does.

## Phase 4 changes (2026-11-10 → 11-12): the walkthrough defects, a plan that follows the injury, rehab that suits the phase

An 8-week strength programme was run in the simulator on 2026-11-10 (4 days,
60 min, intermediate, moderate left ACL, kilograms) and read as a coach
would. It showed six defects. All six are fixed. The wider tests written to
prove the fixes found five more, also fixed.

### The six from the walkthrough

1. **Arm work is back on upper days.** Phase 3 added "an accessory slot skips
   a pattern the session already has twice". Triceps and biceps isolation is
   filed under push and pull, so on a day with two presses and two pulls both
   arm slots found nothing. The rule now covers only what it was written
   for: a third squat, lunge or hinge (`ProgramPlanner.isPatternSaturated`).
2. **One movement, once a session.** Lower B held Barbell Reverse Lunge and
   Reverse Lunge. `Exercise.movementKey` strips the implement from the name
   ("barbell", "dumbbell", "banded", "with band", "(Dumbbell)" and so on), and
   a slot or a top-up never takes a movement the session already has, the
   rehab opener included.
3. **Three notes, three fields.** The planner's advice ("Subacute protocol
   for your left knee", a catalog modification) lived in `notes`, the same
   field the load recommendation and the person's own note were written to,
   so logging a weight erased the injury advice. `WorkoutExercise` now has
   `coachNote` (the planner's, read-only on the card), `loadNote` (why the
   recommended load is what it is) and `notes` (the person's own, editable).
   `Program.plannerVersion` 3 marks programmes built this way.
4. **Kilogram lifters get kilogram steps.** Double progression rounded in
   pounds and converted, so 60 kg became 61 kg and the note read in pounds.
   The arithmetic now runs in the person's unit: 2.5 kg steps (1 kg for
   upper-body loads under 20 kg), 5 lb lower and 2.5 lb upper. 60 kg × 8 on
   a 6–8 lift recommends 62.5 kg, and `WeightUnit.format` shows halves.
   A session is also counted once, not once per set.
5. **The programme follows the injury.** A programme was planned once and
   never again: the opener stayed on the first day's protocol phase and the
   restrictions never eased or tightened. Now:
   - **The gates follow the rehab phase** (`InjurySafetyEngine.gatingSeverity`):
     one step stricter while acute, as reported through subacute, one step
     milder at return to function, mild at return to sport. A moderate knee
     loses lunges as well as squats while acute and gets loaded squats back
     at return to function.
   - **Planning is repeatable.** The catalog order for a programme comes from
     its id (`ProgramBuilderViewModel.stableOrder`) instead of a shuffle, so
     planning the same programme again gives the same plan, and after an
     injury change only what the change requires is different.
   - **`ProgramReplanner`** watches a signature of the active injuries (id,
     region, side, severity, diagnosis, phase). When it changes (a check-in
     moves the phase, a severity edit, a new or resolved injury) the sessions
     not yet done are planned again and merged: completed and past workouts
     and custom ones stay; a lift still in the plan keeps its logged load,
     its load note and the person's own note. Home shows a "Program updated"
     banner saying what changed. The check runs when injuries change, when
     the app comes to the foreground and after the catalogs load.
6. **Sessions fit their length, and the opener rotates.** Week 3 ran 70
   minutes on a 60-minute setting. Every week of every day kind is now
   fitted to the chosen length plus five minutes (`ProgramPlanner.expand`):
   what the week added gives way first, accessories before main lifts; a
   run gives back distance or efforts; rehab days take fewer rows (never
   fewer than three). The opener's activation picks rotate from one day to
   the next and scale with the session (two and two for an hour, one
   activation and two rehab for 45 minutes, one of each for 30).

### Found by the wider tests

- **78 rehab exercises shared 8 ids.** `SupabaseService.stableUUID` copied
  the first 16 characters of the catalog id, so `REHAB_QUADRICEP_004` and
  `REHAB_QUADRICEP_006` were one exercise to everything keyed by id (pain
  reports, strength records, exclusions). Ids longer than 16 characters are
  now hashed; shorter ids keep the UUID they always had.
- **Hops and jumps reached injured knees.** Rehab and prehab rows skipped
  every gate, and the catalog files pogo hops, bounding, box jumps and jump
  rope as prehab, so a subacute ACL got single-leg pogo hops on a mobility
  day. In the app's own clinical protocols those are return-to-sport work.
  Therapeutic rows now have to suit the phase (`InjurySafetyEngine.
  phaseViolation`): impact above 4 waits for return to function and above 6
  for return to sport, for injuries of the spine and lower limb; a loaded
  row (catalog joint-load score 2 or more) that works the injured joint
  waits until the acute phase has passed; and a rehab row waits for the
  phase the rehab catalog files it under. A row the diagnosis protocol
  prescribes for the current phase is exempt for that injury (a calf
  strain's protocol brings bounding back at return to function).
- **Rehab rows lost their scores.** Every rehab catalog row is also a main
  catalog row with the same id. Converted on its own it lost the joint-load
  score and the plyometric type, so a split squat read as gentle. The
  builder now merges the two (`ProgramBuilderViewModel.rehabRow`).
- **Rehab and mobility days**: power and impact drills are never filler on
  either (they arrive only through the protocol), and a row is not repeated
  under the rehab catalog's copy of it.
- **The bike or rower that stands in for running** was filed as gait, so a
  severe or acute knee, hip or ankle blocked it as well and it was planned
  anyway. It is now filed as seated cardio, the engine passes it, and while
  the injury is acute the stand-in is steady work rather than hard
  intervals.
- **Saving a rehab check-in closed the app.** `ProfileView` wrote
  `currentUser?.injuries` while reading the same property on the right-hand
  side, an overlapping access that stops the app. Found when the re-plan was
  exercised in the simulator; it happened on every check-in save and is not
  new. The handler now reads, changes and writes back.

### Tests

26 planner tests, all passing (2026-11-12; there were 13). New: session lengths (30, 45 and 75
minutes × five goals × beginner, intermediate and elite × with and without a
knee injury, every week within five minutes of the setting), arm and leg
accessories, movement keys, unique ids, kilogram progression, separate
notes, a repeatable plan per programme id, phase gates, the re-plan merge,
rehab rows by phase, the cardio stand-in, the opener rotation and session
counting. The fixtures gained the prehab and rehab catalogs
(`Fixtures/prehab.json`, `Fixtures/rehab.json`).

### Verified in the simulator (2026-11-12)

Guest, intermediate, full gym, moderate left ACL (subacute), kilograms.
Strength, 8 weeks, 4 days, 60 min:

- Upper A ends with a triceps pushdown, a chest fly and a curl; Upper B with
  a face pull and a push-up variant. 60–65 minutes each.
- Lower A opens with clamshell and single-leg balance, Lower B with band walk
  and clamshell (the pool holds three activation moves, so two days share
  one). Both follow with the subacute protocol (terminal knee extension,
  mini squat), a deadlift, a lunge, and hamstring, glute and calf work. No
  movement appears twice.
- Trap bar deadlift logged at 60 kg × 8 for four sets: next week's card
  reads "Recommended load: 62.5 kg", "Up from 60 kg — every set hit 8+ reps.
  Aim for 6 reps at 62.5 kg", with the injury advice still above it.
- Rehab check-in, all five milestones ticked, advanced to Return to
  Function: 16 lower-body sessions were re-planned and the upper days left
  alone. The opener now carries the return-to-function protocol (single-leg
  leg press, Romanian deadlift), a loaded squat is back (safety bar squat,
  goblet squat), and Home shows "Program updated. Left ACL Sprain / Tear is
  now in the Return to Function phase. The sessions you have not done yet
  were re-planned to match."

### Left for later

- **Signed-in programmes are saved once.** `user_programs.payload` is
  written when the programme is created and never updated, and
  `program_workouts` rows are written but never read back, so a signed-in
  person's completed sessions, logged loads and re-plans do not survive a
  relaunch. Guests are unaffected only because their programmes live in
  memory. This needs fixing before launch.
- **Injury onset is not asked.** A new injury counts as acute for its first
  two weeks from the day it is entered, whatever its real age, until a
  rehab check-in says otherwise. Asking "when did it start?" in the injury
  flow would set the phase correctly from the first plan.
- **Mobility days are mostly holds and activation**, not range-of-motion
  work, although the catalog has 54 mobility rows. They are safe now; they
  are not yet what the name promises.
- **Prehab rows in the main catalog have no phase label.** The load score
  stands in for one, and it files a slow Nordic curl as gentle. Labelling
  the therapeutic rows with the earliest phase they suit would let the
  engine drop the proxy.
- **Short Hyrox sessions**: at 30 minutes a compromised run has no room for
  its stations and the long run never grows. The station list is also thin
  without sleds and ergs (two step-up variants in one circuit).

## Phase 5 changes (2026-11-13 → 11-16): the three items Phase 4 left open

### Signed-in programmes are saved

What was wrong, all of it for signed-in people only (a guest's programmes
live in memory and the app says so):

- `user_programs.payload` was inserted once, when a programme was created.
  Completed workouts, logged loads, the current week, re-plans, cancelled
  and deleted programmes were all gone on the next launch.
- The per-workout rows meant to carry those changes never landed:
  `program_workouts.program_id` is a foreign key to the table's own
  surrogate id and the app sent the programme's id, so every write was
  rejected (the table has never held a row). Nothing read it either.
- Finishing a workout waited for the network before working out the next
  loads, so with a weak signal the recommendations and the week arrived
  late or not at all.

What happens now:

- **Every change is saved.** `AppState.programs` saves on change: to the
  device at once (`ProgramStore`, one file per programme under Application
  Support) and to the server half a second later as an upsert on
  `program_id` (`SupabaseService.saveUserProgram`). Leaving the app sends
  at once, with a background task so the save can finish.
- **No signal is fine.** What could not be sent is remembered as unsent and
  goes out on the next foreground or launch. At launch the device's copy is
  on screen first; then the two copies are reconciled
  (`ProgramSync.reconcile`): a programme with unsent changes keeps the
  device's version, every other takes the server's, and one deleted
  elsewhere disappears.
- **Deletes reach the server** (`deleteUserProgram`), and a delete made
  offline stays deleted until the server has been told.
- **Signing out** sends what is still owed first; when all of it arrives
  nothing of the account stays on the phone (`ProgramHandover`).
- Finishing a workout now does everything local first (completion, next
  loads, the week) and the network calls after.
- `program_workouts` is no longer written. The table can be dropped or
  repurposed; nothing depends on it.

Found on the way, same accounts-only theme:

- **Two-sided injuries were never saved.** The table allows `bilateral`;
  the app sent `both`, which the side check rejected. The body map files
  the lower back as both sides, so this was common. Mapped in both
  directions now.
- **An injury edit could be undone by a race.** Every profile change
  fetched the server's injuries, so an edit (save, then profile update)
  raced its own save and could put the old injury back. The fetch now
  happens at sign-in and after the rehab rules run.
- A cleared diagnosis or note is sent as null instead of being left out.

### "When did it start?"

- `InjuryOnset`: in the last 2 weeks, 2 to 6 weeks ago, 6 weeks to 3
  months ago, more than 3 months ago, cut at the phase engine's own
  thresholds. The answer sets `Injury.dateReported`, so the first plan
  uses the right phase: a knee that has been sore for a year is no longer
  held to acute rules for a fortnight.
- For an account the starting phase goes to the server with the new injury
  (the insert trigger used to file every injury under its diagnosis's
  default phase), and from there the server's rehab rules move it. The app
  holds the phase on the injury (`AppState.withPhaseHeld`) so it does not
  drift ahead of the server as the weeks pass. A guest's phase keeps
  following age and pain on the device.
- **One injury sheet.** `InjuryEntrySheet` now adds and edits, from
  first-run setup, the Body tab and the Profile. The Body tab and Profile
  used a floating panel built for a desktop window (480 × 600 points): on a
  phone its Save and Cancel sat off the right edge, so an injury could not
  be added or changed after setup. It also rebuilt the injury from scratch
  on save and dropped the diagnosis, symptoms, side and history. The panel
  is gone (`InjuryDetailSheet.swift`, in the Trash). The type picker that
  precedes the sheet on the Body tab now scrolls with Continue pinned; the
  button used to fall off the half-height sheet.

### Mobility days are mobility

- `MobilityPlanner` fills a mobility day from the rows the catalog files as
  range of motion (68 of them): the injured area's own work first (up to
  two rows, at most half the day), then one row per body area in rotation,
  so two mobility days in a week differ. Four of the five rows are range of
  motion and one is gentle activation (two on the calisthenics week's
  "Mobility & Prehab"). Nothing loaded: joint-load score 1 only.
- Rows that are rehab for one condition (nerve flossing, tendon gliding)
  reach only the person with that condition.
- A subacute ACL's "Mobility & Recovery" was: split squat, bear reach,
  hamstring heel dig, single-leg RDL, Spanish squat hold. It is now: knee
  extension range, straight-leg march, groin stretch, wall angel and an
  inchworm; the week's second mobility day swaps in a calf stretch and a
  band walk.

### Tests and verification

33 planner tests, all passing (2026-11-16). New: onset and phase, the
injury row sent to the server, the programme payload round trip (and a bad
row not hiding the others), reconciliation, the device store, mobility
days, and `signedInProgrammesPersist`, which drives the real `AppState`
against a stand-in server through build, complete, relaunch, offline,
relaunch with a stale server copy, cancel, delete, offline delete and
sign-out.

The database side was checked against the live project in a transaction
that was rolled back: the upsert replaces instead of duplicating, another
user cannot see the row, the delete removes it, `bilateral` is accepted and
`both` is not, and a starting phase sent with a new injury is kept.

In the simulator, as a guest: adding an injury from the Body tab, editing
and removing one from the Profile, the phase following the onset answer
(and the programme re-planning to match), and the new mobility days.

**Not done: a run with a real account in the running app.** It needs a
sign-in, which is the owner's to do. Sign in, build a programme, finish a
workout with a logged weight, close and reopen the app: the workout should
still be done and the load still recommended.

### Left for later

- **Two devices at once**: the last device to save wins, for the whole
  programme. Fine for one phone; a merge per workout is the next step if
  people use two.
- **Prehab rows in the main catalog have no phase label** (carried over).
- **Short Hyrox sessions** and the thin station list (carried over).
- The Body tab's two-step add (type picker, then the sheet) could be one
  step: the sheet already asks what the injury is.
