# MotionIQ Supabase Database Schema

> Single source of truth for the MotionIQ backend.
> Project URL: `https://lesgyzngwjihqtpzlvla.supabase.co`
> Last audited: 2026-05-03 via live PostgREST inspection.

---

## Overview

| Table | Rows | Primary Key | Description |
|-------|------|-------------|-------------|
| `exercises` | 1,000 | `exercise_id` | Exercise catalog with biomechanical scores |
| `contraindications` | 6,188 | `ci_id` | Maps which exercises are unsafe for which injuries |
| `Injuries` | 255 | `injury_id` | Clinical injury profiles with tolerance scores |
| `modifications` | 500 | `mod_id` | Safer exercise alternatives per injury |

No additional tables exist. All data is accessed via PostgREST with the anon key.

---

## Relationships

```
exercises ─────────────────┐
  exercise_id (PK)         │
                           │
contraindications          │
  ci_id (PK)               │
  exercise_id (FK) ────────┘
  injury_id (FK) ──────────┐
                           │
Injuries ──────────────────┘
  injury_id (PK)

modifications
  mod_id (PK)
  base_exercise_id (FK) ───→ exercises.exercise_id
  injury_id (FK) ──────────→ Injuries.injury_id
```

### Relationship Summary

- **contraindications.exercise_id -> exercises.exercise_id**: 179 of 1,000 exercises have contraindications
- **contraindications.injury_id -> Injuries.injury_id**: 10 of 255 injuries are referenced in contraindications
- **modifications.base_exercise_id -> exercises.exercise_id**: 500 exercises have modifications (1:1)
- **modifications.injury_id -> Injuries.injury_id**: 50 of 255 injuries have modifications

---

## Table: `exercises`

The core exercise catalog. Every exercise has biomechanical scoring used by the injury filter and workout generator.

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `exercise_id` | `text` | NOT NULL (PK) | Format: `"EX0001"` .. `"EX1000"` |
| `name` | `text` | NOT NULL | Human-readable name, e.g. `"Back Squat"` |
| `primary_muscle` | `text` | NOT NULL | Single muscle, e.g. `"quadriceps"` |
| `movement_pattern` | `text` | NOT NULL | Movement classification |
| `equipment` | `text` | NOT NULL | Single equipment type |
| `stability_score` | `integer` | NOT NULL | 1-3 (1=stable, 3=unstable) |
| `joint_load_score` | `integer` | NOT NULL | 1-3 (1=low, 3=high) |
| `unilateral` | `boolean` | NOT NULL | True if single-limb exercise |

### Distinct Values

**movement_pattern** (10 values):
`anti-rotation`, `carry`, `gait_locomotion`, `hinge`, `isometric_stability`, `lunge`, `pull`, `push`, `rotation`, `squat`

**equipment** (19 values):
`barbell`, `battle_ropes`, `bench`, `bodyweight`, `box`, `cable_machine`, `dumbbell`, `foam_roller`, `kettlebell`, `landmine`, `medicine_ball`, `parallettes`, `pull_up_bar`, `resistance_band`, `rings`, `sled`, `stability_ball`, `trap_bar`, `trx_suspension`

**primary_muscle** (26 values):
`adductors`, `ankle_complex`, `biceps`, `deltoids`, `erector_spinae`, `gastrocnemius`, `glutes`, `gluteus_medius`, `hamstrings`, `hip_flexors`, `latissimus_dorsi`, `lower_leg`, `lower_pectorals`, `obliques`, `pectorals`, `quadriceps`, `rear_deltoids`, `rectus_abdominis`, `rhomboids`, `rotator_cuff`, `serratus_anterior`, `tibialis_anterior`, `transverse_abdominis`, `trapezius`, `triceps`, `upper_pectorals`

**stability_score**: 1, 2, 3
**joint_load_score**: 1, 2, 3

### Example Row

```json
{
  "exercise_id": "EX0001",
  "name": "Back Squat",
  "primary_muscle": "quadriceps",
  "movement_pattern": "squat",
  "equipment": "barbell",
  "stability_score": 2,
  "joint_load_score": 3,
  "unilateral": false
}
```

---

## Table: `Injuries`

> Note: Table name uses capital `I` ("Injuries", not "injuries").

Clinical injury profiles. Each row represents a specific injury at a specific severity level. Used as the reference catalog for contraindication and modification lookups.

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `injury_id` | `text` | NOT NULL (PK) | Format: `"INJ001"` .. `"INJ255"` |
| `injury_name` | `text` | NOT NULL | Clinical name with severity, e.g. `"Herniated Disc L5-S1 (Mild)"` |
| `side` | `text` | NOT NULL | `"bilateral"`, `"left"`, or `"right"` |
| `body_region` | `text` | NOT NULL | Anatomical region |
| `restricted_movements` | `text` | NOT NULL | Pipe-delimited movement tokens, e.g. `"hinge\|rotation"` |
| `load_tolerance` | `integer` | NOT NULL | 1-2 (1=low tolerance, 2=moderate) |
| `stability_tolerance` | `integer` | NOT NULL | 1-2 (1=low, 2=moderate) |
| `clinical_notes` | `text` | NOT NULL | PT-level clinical guidance |

### Distinct Values

**body_region** (10 values):
`abdominal`, `cervical`, `elbow`, `foot_ankle`, `hamstring`, `hip`, `knee`, `shoulder`, `spine`, `wrist`

**side** (3 values):
`bilateral`, `left`, `right`

**restricted_movements** tokens (8 unique):
`carry`, `gait_locomotion`, `hinge`, `lunge`, `pull`, `push`, `rotation`, `squat`

**load_tolerance**: 1, 2
**stability_tolerance**: 1, 2

### Example Row

```json
{
  "injury_id": "INJ001",
  "injury_name": "Herniated Disc L5-S1 (Mild)",
  "side": "bilateral",
  "body_region": "spine",
  "restricted_movements": "hinge|rotation",
  "load_tolerance": 2,
  "stability_tolerance": 2,
  "clinical_notes": "Flexion-biased loading restricted; extension-based and isometric work generally tolerated."
}
```

---

## Table: `contraindications`

Links exercises to injuries with a severity level. This is the primary safety gate: if an exercise has a contraindication for the user's injury at severity >= 2, it is removed from the workout.

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `ci_id` | `text` | NOT NULL (PK) | Format: `"CI00001"` .. `"CI06188"` |
| `exercise_id` | `text` | NOT NULL (FK) | References `exercises.exercise_id` |
| `injury_id` | `text` | NOT NULL (FK) | References `Injuries.injury_id` |
| `severity` | `integer` | NOT NULL | 1=mild (deprioritize), 2=moderate (remove), 3=severe (hard block) |
| `clinical_reasoning` | `text` | NOT NULL | Evidence-based explanation |

### Severity Distribution

| Severity | Count | App Behavior |
|----------|-------|--------------|
| 1 (mild) | 115 | Exercise deprioritized (-3 score penalty) |
| 2 (moderate) | 106 | Exercise removed, substitution attempted |
| 3 (severe) | 779 | Exercise hard-blocked, substitution attempted |

### Coverage

- 179 of 1,000 exercises have at least one contraindication
- 10 of 255 injuries are referenced (INJ001..INJ239)

### Example Row

```json
{
  "ci_id": "CI00001",
  "exercise_id": "EX0001",
  "injury_id": "INJ001",
  "severity": 3,
  "clinical_reasoning": "Lumbar flexion during squat increases intradiscal pressure; contraindicated with lumbar disc pathology. HIGH severity: absolute restriction regardless of load."
}
```

---

## Table: `modifications`

Maps a contraindicated exercise to a safer alternative for a specific injury. Used by `ModificationService` to find substitutions when an exercise is removed.

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `mod_id` | `text` | NOT NULL (PK) | Format: `"MOD0001"` .. `"MOD0500"` |
| `modification_name` | `text` | NOT NULL | Human-readable name of the modified variant |
| `base_exercise_id` | `text` | NOT NULL (FK) | References `exercises.exercise_id` (the exercise being replaced) |
| `injury_id` | `text` | NOT NULL (FK) | References `Injuries.injury_id` (the injury this modification addresses) |
| `description` | `text` | NOT NULL | How to perform the modification |
| `side` | `text` | NOT NULL | `"bilateral"`, `"left"`, or `"right"` |
| `load_change` | `integer` | NOT NULL | Change in load vs original: -2, -1, or 0 |
| `stability_change` | `integer` | NOT NULL | Change in stability demand: -1 or 0 |
| `applicable_movements` | `text` | NOT NULL | Pipe-delimited patterns this mod applies to |

### Value Ranges

**load_change**: -2 (much lighter), -1 (lighter), 0 (same)
**stability_change**: -1 (more stable), 0 (same)
**applicable_movements** tokens (10 unique): same as `exercises.movement_pattern`

### Coverage

- 500 unique base exercises have modifications (1 mod per exercise)
- 50 of 255 injuries are referenced

### Example Row

```json
{
  "mod_id": "MOD0001",
  "modification_name": "Back Squat - Seated Variant",
  "base_exercise_id": "EX0001",
  "injury_id": "INJ001",
  "description": "Perform seated to reduce axial load on spine and lower limb",
  "side": "bilateral",
  "load_change": -1,
  "stability_change": -1,
  "applicable_movements": "squat|hinge|push|pull"
}
```

---

## Naming Conventions

| Convention | Example | Notes |
|------------|---------|-------|
| Table names | `exercises`, `contraindications`, `modifications` | Lowercase plural, EXCEPT `Injuries` (capital I) |
| Primary keys | `exercise_id`, `ci_id`, `injury_id`, `mod_id` | Prefixed abbreviation + sequential number |
| Foreign keys | `exercise_id`, `injury_id`, `base_exercise_id` | Match the referenced PK column name |
| ID format | `"EX0001"`, `"INJ001"`, `"CI00001"`, `"MOD0001"` | String with zero-padded number |
| Multi-value fields | `"hinge\|rotation"` | Pipe-delimited, no spaces |
| Column names | `snake_case` | All columns use snake_case |
| Scores | 1-3 for exercises, 1-2 for injury tolerances | Low number = safe/easy |
| Booleans | `unilateral` | Postgres boolean (true/false) |

---

## How the App Uses Each Table

### Exercise Filtering Pipeline

1. **Load**: `exercises` (1,000 rows) -> `SupabaseExercise` -> `Exercise` model
2. **Load**: `contraindications` (6,188 rows) -> grouped by `exercise_id`
3. **Load**: `modifications` (500 rows) -> `ExerciseModification` model
4. **Filter Step 1** (Muscle): Keep exercises matching selected muscle groups
5. **Filter Step 2** (Contraindication): For each exercise, check `contraindications[exercise_id]`:
   - severity >= 2 AND matches user's injury -> REMOVE exercise
   - severity == 1 AND matches -> DEPRIORITIZE (score -3)
6. **Filter Step 3** (Substitution): For removed exercises, find `modifications` where `base_exercise_id` matches
7. **Filter Step 4** (Scoring): Rank remaining by safety score (stability, joint load, muscle overlap)

### Injury Logic

- `Injuries.load_tolerance` + `stability_tolerance` drive `InjuryToleranceBuilder` pre-filter scoring
- `Injuries.restricted_movements` pipe-tokens match against `exercises.movement_pattern`
- `contraindications.severity` is the primary gate for exercise removal (>= 2 = remove)
- `contraindications.clinical_reasoning` is available for UI display but not used in filtering logic

### Substitution Logic

- `modifications.base_exercise_id` identifies which exercise to replace
- `modifications.injury_id` ensures the mod is relevant to the user's specific injury
- `modifications.load_change` and `stability_change` inform whether the substitute is actually safer
- `modifications.applicable_movements` controls which movement patterns the mod covers

---

## Swift DTO Mapping

| DB Column (snake_case) | Swift Property (camelCase) | Notes |
|------------------------|---------------------------|-------|
| `exercise_id` | `exerciseId` | Auto via `convertFromSnakeCase` |
| `primary_muscle` | `primaryMuscle` | Auto |
| `movement_pattern` | `movementPattern` | Auto |
| `stability_score` | `stabilityScore` | Auto |
| `joint_load_score` | `jointLoadScore` | Auto |
| `ci_id` | `ciId` | Auto |
| `clinical_reasoning` | `clinicalReasoning` | Auto |
| `injury_id` | `injuryId` | Auto |
| `injury_name` | `injuryName` | Auto |
| `body_region` | `bodyRegion` | Auto |
| `restricted_movements` | `restrictedMovements` | Auto |
| `load_tolerance` | `loadTolerance` | Auto |
| `stability_tolerance` | `stabilityTolerance` | Auto |
| `clinical_notes` | `clinicalNotes` | Auto |
| `mod_id` | `modId` | Auto |
| `modification_name` | `modificationName` | Auto |
| `base_exercise_id` | `baseExerciseId` | Auto |
| `load_change` | `loadChange` | Auto |
| `stability_change` | `stabilityChange` | Auto |
| `applicable_movements` | `applicableMovements` | Auto |

All columns decode automatically with `JSONDecoder.keyDecodingStrategy = .convertFromSnakeCase`. No explicit `CodingKeys` needed.
