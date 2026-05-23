# MotionIQ Debug Prompts

> Prompts and techniques for diagnosing issues in the filtering pipeline,
> Supabase integration, workout generation, and UI rendering.

---

## Quick Diagnosis Checklist

When something goes wrong, check in this order:

1. **Supabase fetch** -- Are all 4 tables loading? Check console for `[Supabase] Fetched N rows`
2. **Exercise count** -- Is `appState.allExercises.count` == 1000?
3. **Contraindication dict** -- Is `appState.contraindicationsByExercise.count` > 0?
4. **UUID matching** -- Do CI dict keys match exercise.id.uuidString.lowercased()?
5. **Filter output** -- Check `[FilterDebug]` console logs for each stage
6. **Workout output** -- Is `appState.generatedWorkout` non-empty?

---

## Prompt: Debug Empty Workout

```
The generated workout is empty (0 exercises). Diagnose the issue.

Check these in order:

1. Are exercises loaded?
   print("Exercises loaded: \(appState.allExercises.count)")
   Expected: 1000 (or fallback count from bundled JSON)

2. Are muscles selected?
   print("Selected muscles: \(appState.selectedMuscles.map(\.displayName))")
   If empty AND no injuries, no exercises will pass the muscle filter.

3. Did the muscle filter remove everything?
   Look for: [FilterDebug] After muscle filter: N (removed M)
   If N == 0, the selected muscles don't match any exercise's primaryMuscle.
   Check: exercise.primaryMuscleGroups mapping from SupabaseExercise.primaryMuscle

4. Did contraindication filter remove everything?
   Look for: [FilterDebug] Removed by contraindications: N
   If N is very high, check:
   - Are injuredRegionKeys correct? (ExerciseFilterService.injuredRegionKeys)
   - Is row.injuryId matching correctly? (case-sensitive comparison)
   - Are severity values parsing correctly? (parseSeverity returns 0 for unknown)

5. Is the workout generator receiving exercises?
   Add: print("Filtered exercises for generation: \(appState.filteredExercises.count)")
   before generateWorkout() call.

6. Does the goal's preference filter match any exercises?
   WorkoutGenerator.programConfig(for:).preferenceFilter should match at least some exercises.
```

---

## Prompt: Debug Wrong Exercises Appearing

```
The workout contains exercises that should be contraindicated for the user's injury.

Debug steps:

1. Identify the exercise:
   let exercise = [THE EXERCISE]
   let key = exercise.id.uuidString.lowercased()
   print("Exercise UUID key: \(key)")

2. Check if contraindication rows exist:
   let rows = appState.contraindicationsByExercise[key] ?? []
   print("CI rows for \(exercise.name): \(rows.count)")
   for row in rows {
       print("  injuryId: \(row.injuryId), severity: \(row.minSeverity ?? "nil"), reason: \(row.reason ?? "nil")")
   }

3. Check if the injury region matches:
   let regions = ExerciseFilterService.injuredRegionKeys(from: appState.selectedInjuries)
   print("Injured regions: \(regions)")
   // Does any row.injuryId match any region?

4. UUID mismatch check:
   // The exercise_id in Supabase is "EX0001"
   // stableUUID(from: "EX0001") must produce the same UUID as Exercise.id
   let supabaseUUID = SupabaseService.stableUUID(from: "EX0001")
   print("Supabase UUID: \(supabaseUUID.uuidString.lowercased())")
   print("Exercise UUID: \(exercise.id.uuidString.lowercased())")
   // These MUST be identical

5. Is the exercise exempt?
   print("isRehab: \(exercise.isRehab), isPrehab: \(exercise.isPrehab), pattern: \(exercise.pattern)")
   // Rehab/prehab/mobility are NEVER removed by CI filter

6. Use debugScoreBreakdown for detailed scoring:
   ExerciseFilterService().debugScoreBreakdown(
       for: exercise,
       targetMuscles: Set(appState.selectedMuscles),
       injuredMuscles: Set(appState.selectedInjuries.flatMap(\.affectedMuscleGroups)),
       injuredRegions: ExerciseFilterService.injuredRegionKeys(from: appState.selectedInjuries),
       contraRows: rows
   )
```

---

## Prompt: Debug Supabase Connection

```
Supabase data is not loading. Diagnose the connection.

1. Check console for error messages:
   [Supabase] Fetched 0 exercise rows          -- empty but no error
   AppState: Supabase failed, loaded N from bundled JSON  -- fallback triggered
   AppState: failed to load exercises -- [error]  -- total failure

2. Test connectivity manually:
   curl -H "apikey: [KEY]" \
        -H "Authorization: Bearer [KEY]" \
        "https://lesgyzngwjihqtpzlvla.supabase.co/rest/v1/exercises?select=exercise_id,name&limit=1"

3. Test each table:
   exercises:          /rest/v1/exercises?select=*&limit=1
   contraindications:  /rest/v1/contraindications?select=*&limit=1
   Injuries:           /rest/v1/Injuries?select=*&limit=1  (capital I!)
   modifications:      /rest/v1/modifications?select=*&limit=1

4. Common issues:
   - Table name case: "Injuries" not "injuries"
   - Missing apikey header
   - Expired JWT token (check exp claim in the anon key)
   - RLS policies blocking anon access

5. Check SupabaseService.config:
   print("URL: \(SupabaseService.config.projectURL)")
   print("Key prefix: \(String(SupabaseService.config.apiKey.prefix(20)))...")

6. Check decoder:
   - keyDecodingStrategy must be .convertFromSnakeCase
   - All DTO properties must match snake_case columns after conversion
   - Check for new/renamed columns that don't match the DTO
```

---

## Prompt: Debug Substitution Not Working

```
Exercises are being removed but no substitutions appear. Diagnose.

1. Check if modifications loaded:
   print("Modifications: \(appState.exerciseModifications.count)")
   Expected: > 0 (500 from Supabase)

2. Check if removed exercises have modification rules:
   let removedKey = removedExercise.id.uuidString.lowercased()
   let rules = appState.exerciseModifications.filter { $0.baseExerciseId == removedKey }
   print("Rules for \(removedExercise.name): \(rules.count)")

3. UUID format check:
   // ExerciseModification.baseExerciseId should be a lowercased UUID string
   // generated from stableUUID(from: "EX0001")
   // Check AppState.loadExercises() mapping:
   //   SupabaseService.stableUUID(from: mod.baseExerciseId).uuidString.lowercased()
   for rule in rules {
       print("  baseId: \(rule.baseExerciseId)")
       print("  modId: \(rule.modifiedExerciseId)")
       print("  condition: \(rule.condition)")
   }

4. Check if candidate exercises exist:
   // modifiedExerciseId maps to mod_id, which needs to be looked up differently
   // than exercise_id. Verify the lookup in ModificationService.

5. Check if candidates are themselves contraindicated:
   // ModificationService validates each candidate isn't also blocked
   // A candidate with its own severity >= 2 CI will be skipped

6. Console output:
   Look for: [FilterDebug] Substitutions added: N
   and: [FilterDebug]   [original] -> [substitute] ([reason])
   If N == 0: "no removals or no modification rules"
```

---

## Prompt: Debug UI Not Updating

```
The UI is not reflecting state changes. Diagnose.

1. Is AppState @Observable (not ObservableObject)?
   // AppState uses @Observable macro, not Combine
   // Views access via @Environment(AppState.self)
   // NOT @EnvironmentObject

2. Are computed properties triggering updates?
   // @Observable tracks property access automatically
   // But private(set) vars need to be set on the main actor
   // Check if Supabase results are being assigned on main thread

3. Is the view reading the right property?
   // filteredExercises updates automatically when selectedMuscleSelections changes
   // generatedWorkout only updates when generateWorkout() is explicitly called
   // These are different -- UI should read generatedWorkout for the workout display

4. Sheet/navigation environment:
   // Sheets need explicit .environment(appState)
   // NavigationDestinations inherit environment automatically
   .sheet(isPresented: $show) {
       MyView()
           .environment(appState)  // Required!
   }

5. Animation not showing:
   // GeneratedWorkoutView uses appeared state for stagger animation
   // .onAppear sets appeared = true
   // Preview needs previewSkipAnimation: true to show content in snapshot
```

---

## Prompt: Debug Scoring Anomalies

```
An exercise is scoring unexpectedly high or low. Get a detailed breakdown.

1. Use the built-in debug method:
   let service = ExerciseFilterService()
   let regions = ExerciseFilterService.injuredRegionKeys(from: appState.selectedInjuries)
   let injuredMuscles = Set(appState.selectedInjuries.flatMap(\.affectedMuscleGroups))
   let targetMuscles = Set(appState.selectedMuscles)
   let rows = appState.contraindicationsByExercise[exercise.id.uuidString.lowercased()] ?? []

   service.debugScoreBreakdown(
       for: exercise,
       targetMuscles: targetMuscles,
       injuredMuscles: injuredMuscles,
       injuredRegions: regions,
       contraRows: rows
   )

   // Output example:
   // [FilterDebug] --- Score breakdown: Back Squat ---
   // [FilterDebug]   +2 primary muscle match
   // [FilterDebug]   -2 instability/injured region
   // [FilterDebug]   -2 high joint load (3)
   // [FilterDebug]   -3 mild contraindication match
   // [FilterDebug]   = -5 total

2. Check pre-filter score too:
   let tolerance = InjuryToleranceBuilder.build(from: appState.selectedInjuries)
   let preScore = tolerance.preFilterScore(for: exercise)
   print("Pre-filter score: \(preScore)")

3. Check MovementProfile:
   let profile = MovementProfiles.profile(for: exercise.pattern)
   print("jointLoad: \(profile.jointLoad), stability: \(profile.stabilityDemand), compound: \(profile.isCompound), unilateral: \(profile.isUnilateral)")

4. Check isStableMovement:
   // Stable = machine/cable/smith/sled equipment, or isometric tag, or low impact + low spinal
   print("Equipment: \(exercise.equipment)")
   print("Tags: \(exercise.movementTags)")
   print("Impact: \(exercise.impactLevel), Spinal: \(exercise.spinalLoad)")
```

---

## Console Log Reference

| Log Prefix | Source | What It Shows |
|------------|--------|---------------|
| `[Supabase]` | SupabaseService | Fetch counts, decode errors |
| `[FilterDebug]` | ExerciseFilterService | Full pipeline trace |
| `AppState:` | AppState | Load results, fallback triggers |

### Expected Healthy Output

```
[Supabase] Fetched 1000 exercise rows
[Supabase] Fetched 6188 contraindication rows
[Supabase] Fetched 500 modification rows
AppState: loaded 1000 exercises, 6188 contraindications, 500 modifications from Supabase

[FilterDebug] ========================================
[FilterDebug] ExerciseFilterService.filterWithSubstitutions
[FilterDebug] ========================================
[FilterDebug] Total exercises loaded: 1000
[FilterDebug] Selected muscles: [...]
[FilterDebug] Selected injuries: [...]
[FilterDebug] Contraindication rows available: 179 exercises
[FilterDebug] Modification rules available: 500
[FilterDebug] ...
[FilterDebug] Final exercise count: N
[FilterDebug] ========================================
```
