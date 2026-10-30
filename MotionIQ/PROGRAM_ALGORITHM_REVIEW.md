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
