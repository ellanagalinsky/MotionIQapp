# Database Architecture

## Tables

### exercises
Core exercise data. 1,000 rows.

| Column | Type | Description |
|--------|------|-------------|
| `exercise_id` | text (PK) | "EX0001".."EX1000" |
| `name` | text | Human-readable name |
| `primary_muscle` | text | Single muscle (26 values) |
| `movement_pattern` | text | Movement classification (10 values) |
| `equipment` | text | Single equipment type (19 values) |
| `stability_score` | integer | 1-3 (1=stable, 3=unstable) |
| `joint_load_score` | integer | 1-3 (1=low, 3=high) |
| `unilateral` | boolean | True if single-limb |

### contraindications
Links injuries to unsafe exercises. 6,188 rows.

| Column | Type | Description |
|--------|------|-------------|
| `ci_id` | text (PK) | "CI00001".."CI06188" |
| `exercise_id` | text (FK) | -> exercises.exercise_id |
| `injury_id` | text (FK) | -> Injuries.injury_id |
| `severity` | integer | 1=mild, 2=moderate, 3=severe |
| `clinical_reasoning` | text | Evidence-based explanation |

### modifications
Maps exercises to safer substitutions. 500 rows.

| Column | Type | Description |
|--------|------|-------------|
| `mod_id` | text (PK) | "MOD0001".."MOD0500" |
| `modification_name` | text | Name of the modified variant |
| `base_exercise_id` | text (FK) | -> exercises.exercise_id (exercise being replaced) |
| `injury_id` | text (FK) | -> Injuries.injury_id |
| `description` | text | How to perform the modification |
| `side` | text | "bilateral", "left", or "right" |
| `load_change` | integer | -2 (much lighter), -1 (lighter), 0 (same) |
| `stability_change` | integer | -1 (more stable), 0 (same) |
| `applicable_movements` | text | Pipe-delimited patterns |

### Injuries
Injury metadata and severity. 255 rows. Note: capital I in table name.

| Column | Type | Description |
|--------|------|-------------|
| `injury_id` | text (PK) | "INJ001".."INJ255" |
| `injury_name` | text | Clinical name with severity |
| `side` | text | "bilateral", "left", or "right" |
| `body_region` | text | Anatomical region (10 values) |
| `restricted_movements` | text | Pipe-delimited tokens |
| `load_tolerance` | integer | 1 (low) or 2 (moderate) |
| `stability_tolerance` | integer | 1 (low) or 2 (moderate) |
| `clinical_notes` | text | PT-level guidance |

---

# Relationships

```
exercises
  exercise_id (PK)
       |
       +<-- contraindications.exercise_id (FK)
       |      179 of 1,000 exercises have contraindications
       |
       +<-- modifications.base_exercise_id (FK)
              500 exercises have modifications (1:1)

Injuries
  injury_id (PK)
       |
       +<-- contraindications.injury_id (FK)
       |      10 of 255 injuries referenced
       |
       +<-- modifications.injury_id (FK)
              50 of 255 injuries referenced
```

---

# Rules

Database uses:
- snake_case column names
- explicit string IDs ("EX0001", "INJ001", "CI00001", "MOD0001")
- deterministic UUID mapping via `stableUUID(from:)`
- All columns NOT NULL
- Pipe-delimited multi-value fields (e.g. "hinge|rotation")
- Decoding via `JSONDecoder.keyDecodingStrategy = .convertFromSnakeCase`

Supabase is the single source of truth.

Table name: `Injuries` uses capital I. All others lowercase.

---

# Severity System

| DB Value | Label | App Behavior |
|----------|-------|-------------|
| 1 | mild | Keep exercise, -3 score penalty |
| 2 | moderate | Remove exercise, attempt substitution |
| 3 | severe | Hard block exercise, attempt substitution |

---

# Scoring Fields

Exercises have two biomechanical scores compared against injury tolerances:

| Exercise Field | Range | Compared Against |
|---------------|-------|-----------------|
| `stability_score` | 1-3 | `Injuries.stability_tolerance` (1-2) |
| `joint_load_score` | 1-3 | `Injuries.load_tolerance` (1-2) |

When exercise score > injury tolerance, the exercise is penalized or removed.

---

# Distinct Values

**movement_pattern** (10): anti-rotation, carry, gait_locomotion, hinge, isometric_stability, lunge, pull, push, rotation, squat

**equipment** (19): barbell, battle_ropes, bench, bodyweight, box, cable_machine, dumbbell, foam_roller, kettlebell, landmine, medicine_ball, parallettes, pull_up_bar, resistance_band, rings, sled, stability_ball, trap_bar, trx_suspension

**primary_muscle** (26): adductors, ankle_complex, biceps, deltoids, erector_spinae, gastrocnemius, glutes, gluteus_medius, hamstrings, hip_flexors, latissimus_dorsi, lower_leg, lower_pectorals, obliques, pectorals, quadriceps, rear_deltoids, rectus_abdominis, rhomboids, rotator_cuff, serratus_anterior, tibialis_anterior, transverse_abdominis, trapezius, triceps, upper_pectorals

**body_region** (10): abdominal, cervical, elbow, foot_ankle, hamstring, hip, knee, shoulder, spine, wrist

---

# Swift DTO Mapping

All DTOs in `SupabaseService.swift` with explicit `CodingKeys`.
Table/column constants in `SchemaConstants.swift`.

| DTO | Table | Converts To |
|-----|-------|-------------|
| `SupabaseExercise` | exercises | `Exercise` (via `toExercise()`) |
| `SupabaseContraindication` | contraindications | `ContraindicationRow` (via `toContraindicationRow()`) |
| `SupabaseInjury` | Injuries | Used directly |
| `SupabaseModification` | modifications | `ExerciseModification` (mapped in AppState) |
