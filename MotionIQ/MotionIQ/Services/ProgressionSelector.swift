import Foundation

/// Applies the catalog's `progressions` rows: for each base exercise and
/// injury, an instruction that makes the lift easier ("Back Squat – Reduce to
/// Bodyweight Only") or harder. The rows name variants rather than other
/// catalog exercises, so the advice is attached to the lift as a note.
enum ProgressionSelector {

    /// A regression instruction for `exercise` when the person's injuries call
    /// for one, or nil to keep the prescription as it is.
    ///
    /// Triggers:
    /// - a severe active injury whose muscles the exercise loads;
    /// - a moderate one when the exercise is demanding (stability ≥ 6 or
    ///   axial compression ≥ 6 on the 0–10 scale).
    static func regressionNote(
        for exercise: Exercise,
        injuries: [Injury],
        catalog: [SupabaseProgression],
        ruleIndex: InjuryRuleIndex
    ) -> String? {
        let active = injuries.filter(\.isActive)
        guard !active.isEmpty, !catalog.isEmpty, !exercise.isTherapeutic else { return nil }

        let exerciseMuscles = Set(exercise.primaryMuscleGroups + exercise.secondaryMuscleGroups)
        let triggered = active.contains { injury in
            let overlap = !exerciseMuscles.intersection(injury.affectedMuscleGroups).isEmpty
            guard overlap else { return false }
            switch injury.severity {
            case .severe:   return true
            case .moderate: return exercise.stabilityDemand >= 6 || exercise.axialCompression >= 6
            case .mild:     return false
            }
        }
        guard triggered else { return nil }

        let rows = catalog.filter { row in
            row.isRegression
                && SupabaseService.stableUUID(from: row.baseExerciseId) == exercise.id
        }
        guard !rows.isEmpty else { return nil }

        // Rows written for the person's own diagnosis first, then for the
        // same region, then any for the lift
        let chosen = rows.first { row in row.injuryId.map(ruleIndex.covers) ?? false }
            ?? rows.first { row in row.injuryId.map(ruleIndex.coversRegion) ?? false }
            ?? rows[0]
        var note = "Easier version while this heals: \(chosen.instruction)."
        if let why = chosen.clinicalRationale?.trimmingCharacters(in: .whitespacesAndNewlines), !why.isEmpty {
            note += " \(why)"
        }
        return note
    }
}
