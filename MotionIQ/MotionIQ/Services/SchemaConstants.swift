import Foundation

// MARK: - Supabase Schema Constants
// Single source of truth for all table and column name strings.
// Mirrors the live Supabase PostgREST schema documented in DatabaseSchema.md.

// MARK: - Table Names

enum DBTables {
    // MARK: Catalog (shared, read-only)
    static let exercises = "exercises"
    static let contraindications = "contraindications"
    static let injuries = "Injuries" // Note: capital I in Supabase
    static let modifications = "modifications"
    static let clinicalContraindications = "clinical_contraindications"

    /// Rehab progression ladder — pairs base exercise → harder/easier variant
    /// with the type of progression (load / stability / rom / complexity / tempo).
    static let progressions = "progressions"
    /// Diagnosis × phase exercise lists with doses (216 rows).
    static let rehabProtocols = "rehab_protocols"

    /// Prehab and rehab rows live in `exercises` (`is_prehab` / `is_rehab`);
    /// there are no separate tables. `fetchPrehabExercises` and
    /// `fetchRehabExercises` alias the columns they need from `exercises`.
    static let prehabExercises = exercises
    static let rehabExercises = exercises

    // MARK: User-scoped (write)

    /// One row per user-saved program. JSON payload stores the full Program.
    static let userPrograms = "user_programs"

    /// Per-program weekly workout breakdown. Faster to query than unpacking
    /// `user_programs.payload` when you just need this week's schedule.
    static let programWorkouts = "program_workouts"

    /// Per-set workout history: weight, reps, RPE, pain level.
    /// Replaces any older `workout_logs` concept.
    static let userExerciseLogs = "user_exercise_logs"

    /// Cross-program weight memory — last-used / 1RM estimates per exercise.
    /// Lets the algorithm seed loads when starting a new program.
    static let userStrengthProfile = "user_strength_profile"

    /// One row per daily check-in: how the person felt and how each injury was.
    static let userCheckins = "user_checkins"

    /// One row per flare-up reported at the end of a workout. Drives the
    /// two-week exclusion of the exercise, its primary muscles and anything
    /// contraindicated for the injury.
    static let userFlareUps = "user_flare_ups"

    /// OpenAI response cache keyed by prompt hash so repeated AI calls
    /// (same inputs → same output) hit the cache instead of the model.
    static let aiContraindicationCache = "ai_contraindication_cache"

    /// Per-user injury records synced to Supabase.
    /// Mirrors selectedInjuries from AppState; drives the catalog views.
    static let userInjuries = "user_injuries"
}

// MARK: - exercises columns

enum ExerciseColumns {
    static let exerciseId = "exercise_id"
    static let name = "name"
    static let primaryMuscle = "primary_muscle"
    static let movementPattern = "movement_pattern"
    static let equipment = "equipment"
    static let stabilityScore = "stability_score"
    static let jointLoadScore = "joint_load_score"
    static let unilateral = "unilateral"
}

// MARK: - contraindications columns

enum ContraindicationColumns {
    static let ciId = "ci_id"
    static let exerciseId = "exercise_id"
    static let injuryId = "injury_id"
    static let severity = "severity"
    static let clinicalReasoning = "clinical_reasoning"
}

// MARK: - Injuries columns

enum InjuryColumns {
    static let injuryId = "injury_id"
    static let injuryName = "injury_name"
    static let side = "side"
    static let bodyRegion = "body_region"
    static let restrictedMovements = "restricted_movements"
    static let loadTolerance = "load_tolerance"
    static let stabilityTolerance = "stability_tolerance"
    static let clinicalNotes = "clinical_notes"
}

// MARK: - clinical_contraindications columns

enum ClinicalContraindicationColumns {
    static let id = "id"
    static let bodyRegion = "body_region"
    static let contraindicatedMuscle = "contraindicated_muscle"
    static let reason = "reason"
}

// MARK: - modifications columns

enum ModificationColumns {
    static let modId = "mod_id"
    static let modificationName = "modification_name"
    static let baseExerciseId = "base_exercise_id"
    static let injuryId = "injury_id"
    static let description = "description"
    static let side = "side"
    static let loadChange = "load_change"
    static let stabilityChange = "stability_change"
    static let applicableMovements = "applicable_movements"
}

// MARK: - progressions columns

enum ProgressionColumns {
    static let id = "id"                          // e.g. "EP0001"
    static let baseExerciseId = "base_exercise_id"
    static let targetExerciseId = "target_exercise_id"
    static let direction = "direction"            // "harder" | "easier"
    static let progressionType = "progression_type" // load / stability / rom / complexity / tempo / volume / equipment
    static let prerequisiteLevel = "prerequisite_level" // 1-5
    static let notes = "notes"
}

// MARK: - prehab_exercises columns (actual Supabase column names)

enum PrehabExerciseColumns {
    static let prehabId              = "prehab_id"
    static let name                  = "name"
    static let targetStructure       = "target_structure"
    static let injuryPreventionFocus = "injury_prevention_focus"
    static let linkedInjuryIds       = "linked_injury_ids"
    static let sets                  = "sets"
    static let repsOrDuration        = "reps_or_duration"
    static let frequency             = "frequency"
    static let clinicalNotes         = "clinical_notes"
}

// MARK: - user_programs columns

enum UserProgramColumns {
    static let programId = "program_id"
    static let userId = "user_id"
    static let payload = "payload"                  // jsonb of encoded Program
    static let isActive = "is_active"
    static let createdAt = "created_at"
}

// MARK: - program_workouts columns

enum ProgramWorkoutColumns {
    static let workoutId = "workout_id"
    static let programId = "program_id"
    static let userId = "user_id"
    static let weekNumber = "week_number"
    static let dayNumber = "day_number"
    static let name = "name"
    static let payload = "payload"                  // jsonb of encoded Workout
    static let isCompleted = "is_completed"
    static let completedAt = "completed_at"
}

// MARK: - user_exercise_logs columns

// One row per exercise per session. `exercise_id` is the catalog's text id
// (not the app's UUID) because the table has a foreign key to `exercises`.
enum UserExerciseLogColumns {
    static let id = "id"
    static let userId = "user_id"
    static let exerciseId = "exercise_id"
    static let programId = "program_id"
    static let workoutId = "workout_id"
    static let loggedAt = "logged_at"
    static let setsCompleted = "sets_completed"
    static let repsCompleted = "reps_completed"     // text, e.g. "10,10,8"
    static let weightUsedLbs = "weight_used_lbs"
    static let rpe = "rpe"                          // 1-10 perceived exertion
    static let painDuring = "pain_during"           // 0-10 — feeds the rehab rules
    static let painAfter24h = "pain_after_24h"
    static let romFull = "rom_full"
    static let userInjuryId = "user_injury_id"
    static let notes = "notes"
}

// MARK: - user_strength_profile columns

// Maintained by a database trigger on user_exercise_logs; the app only reads it.
enum UserStrengthProfileColumns {
    static let userId = "user_id"
    static let exerciseId = "exercise_id"           // catalog text id
    static let personalBestLbs = "personal_best_lbs"
    static let lastUsedLbs = "last_used_lbs"
    static let lastUsedReps = "last_used_reps"      // text
    static let lastUsedSets = "last_used_sets"
    static let totalSessions = "total_sessions"
    static let averageRPE = "average_rpe"
    static let avgPainDuring = "avg_pain_during"
    static let updatedAt = "updated_at"
}

// MARK: - user_flare_ups columns

enum UserFlareUpColumns {
    static let id = "id"
    static let userId = "user_id"
    static let userInjuryId = "user_injury_id"
    static let injuryName = "injury_name"
    static let exerciseId = "exercise_id"           // catalog text id when known
    static let exerciseUUID = "exercise_uuid"       // the app's stable id
    static let exerciseName = "exercise_name"
    static let primaryMuscles = "primary_muscles"
    static let secondaryMuscles = "secondary_muscles"
    static let painLevel = "pain_level"
    static let workoutId = "workout_id"
    static let reportedAt = "reported_at"
    static let restUntil = "rest_until"
    static let note = "note"
    static let clearedAt = "cleared_at"
}

// MARK: - user_injuries columns

enum UserInjuryColumns {
    static let id           = "id"
    static let userId       = "user_id"
    static let catalogId    = "catalog_id"
    static let bodyPart     = "body_part"
    static let severity     = "severity"
    static let side         = "side"
    static let name         = "name"
    static let notes        = "notes"
    static let painScore    = "pain_score"
    static let isActive     = "is_active"
    static let dateReported = "date_reported"
    static let symptoms     = "symptoms"
    static let rehabPhase   = "rehab_phase"
    static let phaseEnteredAt = "phase_entered_at"
}

// MARK: - user_checkins columns

enum UserCheckInColumns {
    static let id            = "id"
    static let userId        = "user_id"
    static let checkedAt     = "checked_at"
    static let feeling       = "feeling"
    static let injuryUpdates = "injury_updates"
    static let note          = "note"
}

// MARK: - ai_contraindication_cache columns

enum AIContraindicationCacheColumns {
    static let promptHash = "prompt_hash"           // SHA-256 of normalized prompt
    static let response = "response"                // jsonb of cached OpenAI response
    static let model = "model"                      // e.g. "gpt-4-turbo"
    static let tokensUsed = "tokens_used"
    static let createdAt = "created_at"
    static let expiresAt = "expires_at"
}
