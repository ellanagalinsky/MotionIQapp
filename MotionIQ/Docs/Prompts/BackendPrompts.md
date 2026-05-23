# MotionIQ Backend Prompts

> Prompts and guidelines for working with the Supabase data layer,
> filtering engine, workout generation, and state management.

---

## Supabase Schema Quick Reference

| Table | PK | Rows | Key Columns |
|-------|-----|------|-------------|
| `exercises` | `exercise_id` ("EX0001") | 1,000 | name, primary_muscle, movement_pattern, equipment, stability_score (1-3), joint_load_score (1-3), unilateral |
| `contraindications` | `ci_id` ("CI00001") | 6,188 | exercise_id (FK), injury_id (FK), severity (1-3), clinical_reasoning |
| `Injuries` (capital I) | `injury_id` ("INJ001") | 255 | injury_name, side, body_region, restricted_movements (pipe-delimited), load_tolerance (1-2), stability_tolerance (1-2) |
| `modifications` | `mod_id` ("MOD0001") | 500 | base_exercise_id (FK), injury_id (FK), modification_name, description, load_change (-2/-1/0), stability_change (-1/0), applicable_movements |

All columns are NOT NULL. Decode with `JSONDecoder.keyDecodingStrategy = .convertFromSnakeCase`.

---

## Prompt: Add a New Supabase Table

```
You are adding a new Supabase table integration to MotionIQ.

Existing pattern (follow exactly):

1. Add a DTO struct in SupabaseService.swift:
   - Explicit CodingKeys enum mapping camelCase to snake_case
   - Comments on each property: DB column name, type, what it drives
   - Header comment block explaining the table's role

2. Add a fetch method in SupabaseService:
   static func fetch[TableName]() async throws -> [DTO] {
       let rows: [DTO] = try await get(
           table: DBTables.[tableName],
           query: "select=*"
       )
       print("[Supabase] Fetched \(rows.count) [table] rows")
       return rows
   }

3. Add table name to SchemaConstants.swift:
   enum DBTables {
       static let [tableName] = "[actual_table_name]"
   }

4. Add column constants:
   enum [TableName]Columns {
       static let [columnName] = "[actual_column_name]"
   }

5. Add storage in AppState:
   private(set) var [propertyName]: [Type] = []

6. Add to loadExercises() concurrent fetch:
   async let [name]Fetch = SupabaseService.fetch[TableName]()

7. Update DatabaseSchema.md with the new table documentation.

Table to add: [DESCRIBE TABLE]
```

---

## Prompt: Add a New Contraindication Rule

```
You are adding contraindication handling for a new injury type in MotionIQ.

The contraindication pipeline works as follows:
1. User injuries map to region keys via ExerciseFilterService.injuredRegionKeys()
2. For each exercise, lookup contraindicationsByExercise[exercise.id.uuidString.lowercased()]
3. Each ContraindicationRow has: injuryId, minSeverity ("mild"/"moderate"/"severe"), reason
4. If injuryId matches a user injury AND severity >= 2 -> exercise REMOVED
5. If severity == 1 -> exercise kept but gets -3 score penalty

To add support for a new injury region:
1. Add the BodyPart case in Models/Enums/BodyPart.swift
2. Map it in ExerciseFilterService.injuredRegionKeys() switch
3. Map it in WorkoutEngine.injuryKey() switch
4. Add injury rules in WorkoutEngine.injuryRules dictionary
5. Add affected muscle groups in the Injury model's affectedMuscleGroups
6. The contraindications table in Supabase handles the rest via injury_id matching

New injury region: [DESCRIBE REGION]
```

---

## Prompt: Modify the Filtering Pipeline

```
You are modifying the exercise filtering pipeline in MotionIQ.

Pipeline stages (in order):
1. Pre-filter scoring (InjuryProfileService) - biases pool, no removals
2. Muscle-group filter - keeps matching exercises + rehab/prehab/mobility
3. Contraindication filter - severity >= 2 removes, severity 1 penalizes
4. Modification substitution - finds safer alternatives for removed exercises
5. Safety scoring - multi-factor score ranking
6. Sort by score descending

Key files:
- ExerciseFilterService.swift: stages 1-3, 5-6
- ModificationService.swift: stage 4
- InjuryProfileService.swift: InjuryTolerance + preFilterScore

Rules:
- NEVER remove rehab/prehab/mobility exercises
- Substitution candidates must pass their own contraindication check
- Pre-filter scoring uses worst-region aggregation (not sum)
- Safety scoring: +2 primary muscle match, +2 stable movement, -3 mild CI, -2 high joint load

Change: [DESCRIBE MODIFICATION]
```

---

## Prompt: Modify Workout Generation

```
You are modifying the workout generation logic in MotionIQ.

WorkoutGenerator.swift handles:
- Balanced selection (push/pull guarantee, pattern diversity, compound cap)
- Goal-specific prescription (sets/reps per training goal)
- Rehab-specific tiered selection (isometric -> eccentric -> mobility -> light strength)
- Coaching reason generation (substitution > injury > balance > fatigue > goal)

Key constraints:
- 4-6 exercises per workout
- Max 2 exercises per movement pattern
- Max 3 compound movements
- At least 1 push and 1 pull
- No back-to-back high joint-load exercises
- Rehab: 5-tier priority (rehab site -> prehab -> isometric -> mobility -> light compound)

Prescription tables:
| Goal         | Compound     | Isolation    |
|-------------|-------------|-------------|
| Strength    | 4 x 5-8    | 3 x 6-8    |
| Hypertrophy | 4 x 8-12   | 3 x 10-12  |
| Conditioning| 3 x 12-20  | 3 x 15-20  |
| Rehab       | 2 x 10-15  | 3 x 12-15  |

Change: [DESCRIBE MODIFICATION]
```

---

## Prompt: Add a New Training Goal

```
You are adding a new training goal to MotionIQ.

Steps:
1. Add case to Models/Enums/TrainingGoal.swift with displayName
2. Add ProgramConfig in WorkoutGenerator.swift:
   - exerciseCount: Int
   - preferenceFilter: (Exercise) -> Bool
   - compoundSets/compoundReps: Int/String
   - isolationSets/isolationReps: Int/String
3. Add prescription logic in WorkoutGenerator.prescribe()
4. Add reason templates in WorkoutGenerator.reason()
5. Add workout title in GeneratedWorkoutView.workoutTitle
6. Update AppState.generateWorkout() if goal needs special handling
7. Update any goal selection UI (GoalsStepView, GoalSelectionView)

New goal: [DESCRIBE GOAL]
```

---

## Prompt: Modify AppState

```
You are modifying AppState in MotionIQ.

AppState is @Observable (NOT ObservableObject). Key patterns:
- Properties with didSet trigger side effects (e.g. selectedMuscleSelections -> updateFilteredExercises())
- private(set) for computed/pipeline outputs
- Persistence via UserDefaults for user data
- syncInjuriesFromUser() bridges user.injuries to selectedInjuries

Data loaded on launch:
  loadExercises() fetches exercises + contraindications + modifications concurrently

Generated workout flow:
  selectedMuscleSelections changes -> updateFilteredExercises() -> filteredExercises updated
  generateWorkout() -> generatedWorkout: [WorkoutItem] updated

Change: [DESCRIBE MODIFICATION]
```

---

## Prompt: Work with Exercise Modifications

```
You are working with the exercise modification/substitution system in MotionIQ.

Data model:
  ExerciseModification(baseExerciseId: String, modifiedExerciseId: String, condition: String, reason: String)
  - baseExerciseId: stable UUID string of the exercise being replaced
  - modifiedExerciseId: mod_id from Supabase (e.g. "MOD0001")
  - condition: injury_id this modification addresses
  - reason: description of how to perform the modification

Substitution flow:
1. ExerciseFilterService removes exercise (severity >= 2)
2. ModificationService.findSubstitutions() looks up rules by baseExerciseId
3. For each rule, finds candidate in exercise pool by modifiedExerciseId
4. Validates candidate is safe (not itself contraindicated)
5. Picks best: lowest joint load -> lowest stability -> alphabetical
6. Returns Substitution(exercise, originalExerciseId, originalExerciseName, reason)

The substitution appears in the workout with:
  isSubstitution = true
  modificationReason = the rule's reason string

Change: [DESCRIBE MODIFICATION]
```

---

## Deterministic UUID Pattern

Supabase uses string IDs ("EX0001"). The app uses UUID internally.
`SupabaseService.stableUUID(from:)` creates a deterministic UUID from any string:

```swift
// "EX0001" always produces the same UUID
let uuid = SupabaseService.stableUUID(from: "EX0001")
// Used as Exercise.id AND as the key in contraindicationsByExercise
```

This is critical for cross-table lookups:
- `contraindicationsByExercise[exercise.id.uuidString.lowercased()]`
- `ExerciseModification.baseExerciseId` stores the UUID string

When adding new cross-table references, always use `stableUUID(from:)` for consistency.
