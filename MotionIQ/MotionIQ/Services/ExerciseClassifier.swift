import Foundation

/// Four-way classification of the exercise pool for an injured user:
/// rehab/prehab (always safe), safe (full load), modified (keep, with a
/// catalog instruction), and blocked (no safe path).
struct ClassifiedPool {
    /// Rehab, prehab and mobility movements: always safe, programmed
    /// alongside the strength pool for an injured user.
    var rehabExercises: [Exercise]
    /// Exercises that pass every gate at full prescription.
    var safeExercises: [Exercise]
    /// Exercises kept with a modification note. Tuple: (exercise, note).
    var modifiedExercises: [(Exercise, String)]
    /// Exercises that fail a gate with no modification on file.
    var blockedExercises: [Exercise]
}

/// Thin wrapper over `InjurySafetyEngine`, kept for callers that want the
/// four-way split by name. The gates themselves live in the engine so the
/// builder, the live generator and the flare guard cannot drift apart.
enum ExerciseClassifier {

    static func classifyExercises(
        exercises: [Exercise],
        injuries: [Injury],
        contraindications: [String: [ContraindicationRow]],
        modifications: [ExerciseModification],
        ruleIndex: InjuryRuleIndex
    ) -> ClassifiedPool {
        let engine = InjurySafetyEngine(
            injuries: injuries, ruleIndex: ruleIndex,
            contraindications: contraindications, modifications: modifications
        )
        let split = engine.classify(exercises)
        return ClassifiedPool(
            rehabExercises:    split.therapeutic,
            safeExercises:     split.safe,
            modifiedExercises: split.modified,
            blockedExercises:  split.blocked.map(\.0)
        )
    }
}
