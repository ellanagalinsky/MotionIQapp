# MotionIQ Prompt History

> Changelog of major architectural decisions and feature implementations.
> Ordered chronologically by session.

---

## Session 1: Initial Commit

- Scaffolded SwiftUI project with MVVM architecture
- Created core models: `Exercise`, `Injury`, `User`, `Program`, `Workout`
- Built body map with tappable SVG regions for injury selection
- Implemented onboarding flow (Welcome, Name, Goals, Equipment, Injury, Complete)
- Added 4-tab navigation: Home, Train, Programs, Profile

---

## Session 2: Supabase Integration & Schema Fix

### Problem
SupabaseService.swift was written against an assumed schema that didn't match the actual Supabase database.

### Changes
- **Rewrote `SupabaseService.swift`** with DTOs matching actual DB columns:
  - `exercises` table: `exercise_id` (string "EX0001"), `primary_muscle` (singular), `equipment` (singular), `stability_score`, `joint_load_score`
  - `contraindications` table (not `exercise_contraindications`): `ci_id`, `exercise_id`, `injury_id`, `severity` (int), `clinical_reasoning`
  - `Injuries` table (capital I): `injury_id`, `injury_name`, `side`, `body_region`, `restricted_movements`, `load_tolerance`, `stability_tolerance`
  - `modifications` table: `mod_id`, `modification_name`, `base_exercise_id`, `injury_id`, `description`, `side`, `load_change`, `stability_change`, `applicable_movements`
- **Deterministic UUID**: `stableUUID(from:)` converts string IDs like "EX0001" to stable UUIDs so contraindication dict keys match Exercise.id
- **ContraindicationRow**: Changed from `bodyPart` to `injuryId` matching. Updated all references in `ExerciseFilterService` and `ModificationService`.
- **Verified all 4 tables** fetching correctly: exercises (1,000), contraindications (6,188), Injuries (255), modifications (500)

---

## Session 3: NTC-Style App Overhaul

### Problem
App had 4 tabs and felt cluttered. Needed to feel more like Nike Training Club -- premium, minimal, coach-like.

### Changes
- **Reduced to 3 tabs**: Home (`house.fill`), Train (`bolt.fill`), You (`person.fill`)
- **HomeView redesign**: Time-aware greeting, 34pt bold name, "Start Training" accent CTA, quick action tiles (Program + Body Map), injury status banner, stats row
- **GeneratedWorkoutView premium redesign**:
  - Summary header: title adapts to goal, exercise count, estimated duration, rehab focus badge
  - Adaptation banner: severity-colored (green/amber/red) with injury names
  - Exercise cards: numbered circle, headline name, sets x reps pills, muscles, coaching reason with brain icon, modified badge
  - Staggered appearance animation
- **ActiveWorkoutView (NEW)**: Interactive workout session
  - Live timer, progress ring
  - Collapsible exercise cards with set count adjuster (+/- buttons)
  - Per-set row: weight (lb), reps, completion checkmark
  - Bottom bar: End with confirmation dialog, Finish Workout button
- **macOS compatibility**: Added `#if os(iOS)` guards for `navigationBarTitleDisplayMode`, `toolbar`, `keyboardType`

---

## Session 4: Database Schema Audit & Documentation

### Problem
No canonical documentation of the Supabase schema. Needed full audit for developer reference.

### Changes
- **Live inspection** of all 4 tables via PostgREST `?select=*&limit=1`
- **Null checks**: Confirmed ALL columns across ALL tables are NOT NULL
- **Value distributions**: 10 movement patterns, 19 equipment types, 26 muscles, 10 body regions
- **FK integrity**: Documented coverage (179/1000 exercises have CIs, 10/255 injuries referenced, etc.)
- **Created `DatabaseSchema.md`**: Complete schema reference with columns, types, examples, naming conventions
- **Rewrote DTOs** with explicit `CodingKeys` and documentation comments explaining which fields drive injury/substitution/scoring logic
- **Created `SchemaConstants.swift`**: `DBTables`, `ExerciseColumns`, `ContraindicationColumns`, `InjuryColumns`, `ModificationColumns`
- **Created `DatabaseArchitecture.md`**: Full 9-stage pipeline documentation from Supabase fetch to ActiveWorkoutView
- **Updated `SupabaseService.swift`** fetch methods to use `DBTables.*` constants instead of hardcoded strings

---

## Key Architectural Decisions

| Decision | Rationale |
|----------|-----------|
| Deterministic UUID from string IDs | Supabase uses "EX0001" strings; app uses UUID. `stableUUID()` ensures consistent mapping across tables. |
| `convertFromSnakeCase` + explicit CodingKeys | Auto-decode works, but CodingKeys serve as self-documenting schema reference. |
| Rehab exercises exempt from contraindication removal | Rehab/prehab/mobility exercises are designed for injury recovery and should never be filtered out. |
| Pre-filter scoring before contraindication check | Biases pool toward safer exercises so downstream steps operate on better candidates. |
| Worst-region aggregation for multi-injury scoring | Prevents over-penalizing compound movements that touch multiple injured regions. |
| 3-tab navigation (Home/Train/You) | Cleaner UX inspired by NTC. Programs accessible from Home CTA. |
| Severity-gated filtering (1=deprioritize, 2+=remove) | Mild contraindications don't remove exercises -- they get a -3 score penalty instead. |

---

## Files Created Across Sessions

| File | Session | Purpose |
|------|---------|---------|
| `Services/SupabaseService.swift` | 2 | Supabase PostgREST client with typed DTOs |
| `Services/SchemaConstants.swift` | 4 | Table/column name constants |
| `Services/ModificationService.swift` | 2 | Substitution logic for contraindicated exercises |
| `Views/Workouts/GeneratedWorkoutView.swift` | 3 | Premium coach-like workout display |
| `Views/Workouts/ActiveWorkoutView.swift` | 3 | Interactive workout session with logging |
| `DatabaseSchema.md` | 4 | Canonical Supabase schema reference |
| `DatabaseArchitecture.md` | 4 | End-to-end pipeline documentation |
| `docs/PromptHistory.md` | 4 | This file |
| `docs/UIArchitecture.md` | 4 | View hierarchy and navigation docs |
| `docs/FilteringEngine.md` | 4 | Deep dive on the filtering pipeline |
