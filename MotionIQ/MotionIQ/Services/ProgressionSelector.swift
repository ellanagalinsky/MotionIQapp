import Foundation

/// Adapts exercise difficulty using the Supabase `progressions` table.
/// Each row maps a base exercise to either a harder ("progression")
/// variant or an easier ("regression") variant.
///
/// The selector is called at prescription time:
/// - If the user has a severe injury at the targeted region → swap to
///   regression (easier variant).
/// - If the user has flagged recent pain on this exercise → regression.
/// - If the user has consecutively completed all sets at the top of
///   the rep range → progression (harder variant).
/// - Otherwise → keep the base exercise.
enum ProgressionSelector {

    enum Direction: String {
        case harder
        case easier
    }

    /// Returns a swap exercise from the progression catalog, or nil if
    /// no matching variant exists.
    ///
    /// - Parameters:
    ///   - exercise: The base exercise the generator picked.
    ///   - direction: Which way to move on the ladder.
    ///   - catalog: All `SupabaseProgression` rows (loaded from Supabase).
    ///   - allExercises: Full exercise pool so we can resolve the
    ///     target exercise UUID back into an `Exercise` instance.
    static func swap(
        exercise: Exercise,
        direction: Direction,
        catalog: [SupabaseProgression],
        allExercises: [Exercise]
    ) -> Exercise? {
        // The base_exercise_id in the catalog is a Supabase short ID
        // ("EX0001") that gets mapped to a stable UUID via stableUUID.
        // We match on that UUID.
        let exerciseUUID = exercise.id.uuidString.lowercased()

        let matches = catalog.filter { row in
            let baseUUID = SupabaseService.stableUUID(from: row.baseExerciseId).uuidString.lowercased()
            return baseUUID == exerciseUUID
                && row.direction.lowercased() == direction.rawValue
        }
        guard let chosen = matches.first else { return nil }

        // Resolve the target exercise from the pool.
        let targetUUID = SupabaseService.stableUUID(from: chosen.targetExerciseId)
        return allExercises.first { $0.id == targetUUID }
    }

    /// High-level helper: given an exercise and the user's active
    /// injuries, decides whether to swap it for a regression. Returns
    /// either the regressed exercise or the original.
    ///
    /// Rule of thumb:
    /// - If any active injury at SEVERE severity affects a primary
    ///   muscle of the exercise → regress.
    /// - If injury severity is moderate AND the exercise has high
    ///   stability demand or joint load → regress.
    /// - Otherwise → keep base.
    static func regressIfNeeded(
        _ exercise: Exercise,
        injuries: [Injury],
        catalog: [SupabaseProgression],
        allExercises: [Exercise]
    ) -> Exercise {
        let active = injuries.filter(\.isActive)
        guard !active.isEmpty else { return exercise }

        let exerciseMuscles = Set(
            exercise.primaryMuscleGroups + exercise.secondaryMuscleGroups
        )

        let regressionTriggered = active.contains { injury in
            let injuryMuscles = Set(injury.affectedMuscleGroups)
            let overlap = !exerciseMuscles.intersection(injuryMuscles).isEmpty
            guard overlap else { return false }

            switch injury.severity {
            case .severe:
                return true
            case .moderate:
                return exercise.stabilityDemand >= 6
                    || exercise.axialCompression >= 6
            case .mild:
                return false
            }
        }

        guard regressionTriggered else { return exercise }

        return swap(
            exercise: exercise,
            direction: .easier,
            catalog: catalog,
            allExercises: allExercises
        ) ?? exercise
    }
}
