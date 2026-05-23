import Foundation

// MARK: - Supabase Schema Constants
// Single source of truth for all table and column name strings.
// Mirrors the live Supabase PostgREST schema documented in DatabaseSchema.md.

// MARK: - Table Names

enum DBTables {
    static let exercises = "exercises"
    static let contraindications = "contraindications"
    static let injuries = "Injuries" // Note: capital I in Supabase
    static let modifications = "modifications"
    static let clinicalContraindications = "clinical_contraindications"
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
