import Foundation

// MARK: - Exercise Modification

/// A rule mapping a contraindicated exercise to a safer alternative.
///
/// Modification data can come from Supabase or be defined locally.
/// Each rule pairs a base exercise with a modified alternative and
/// specifies the condition under which the swap applies.
struct ExerciseModification {
    let baseExerciseId: String
    let modifiedExerciseId: String
    let condition: String
    let reason: String
}

// MARK: - Substitution

/// An exercise that replaced a contraindicated one, carrying
/// metadata about the swap for display and debugging.
struct Substitution {
    let exercise: Exercise
    let originalExerciseId: UUID
    let originalExerciseName: String
    let reason: String
}

// MARK: - Filter Result

/// The output of the exercise filter pipeline.
///
/// Contains the safe exercise pool (including substitutions merged in)
/// and a lookup of which exercises were substituted so downstream
/// consumers (WorkoutGenerator) can annotate workout items.
struct FilterResult {
    /// Safe exercises sorted by safety score (best first).
    /// Includes both directly-safe exercises and substituted alternatives.
    let exercises: [Exercise]

    /// Substitution metadata keyed by the substitute exercise's UUID.
    /// If an exercise appears here, it replaced a contraindicated one.
    let substitutions: [UUID: Substitution]
}

// MARK: - Modification Service

/// Finds safe substitute exercises for contraindicated ones using
/// modification rules and the exercise pool.
///
/// Selection priority when multiple alternatives exist:
/// 1. Lowest joint load (least stress on joints)
/// 2. Lowest stability demand (most controlled movement)
/// 3. Alphabetical name (deterministic tiebreaker)
struct ModificationService {

    /// Finds substitutes for removed exercises.
    ///
    /// For each removed exercise, looks up modification rules to find
    /// alternative exercises. Validates each candidate is:
    /// - Present in the full exercise pool
    /// - Not itself contraindicated for the user's injuries
    /// - Not already in the safe set (no duplicates)
    ///
    /// - Parameters:
    ///   - removedExercises: Exercises that were hard-removed by contraindication filtering.
    ///   - modifications: Available modification rules.
    ///   - allExercises: The full exercise pool for looking up alternatives by ID.
    ///   - injuredRegions: The user's injured body-region keys (from ExerciseFilterService).
    ///   - contraindications: Contraindication rows keyed by exercise ID string.
    ///   - safeExerciseIDs: IDs of exercises that already passed the filter (to prevent duplicates).
    /// - Returns: Array of substitutions to merge into the safe pool.
    func findSubstitutions(
        for removedExercises: [Exercise],
        modifications: [ExerciseModification],
        allExercises: [Exercise],
        injuredRegions: Set<String>,
        contraindications: [String: [ContraindicationRow]],
        safeExerciseIDs: Set<UUID>
    ) -> [Substitution] {
        // Build lookup: base exercise ID → [modification rules]
        let rulesByBase = Dictionary(grouping: modifications, by: \.baseExerciseId)

        // Build lookup: exercise ID string → Exercise. Duplicate ids exist in the
        // catalog, so the first row wins rather than trapping on a duplicate key.
        let exerciseByID = Dictionary(allExercises.map { ($0.id.uuidString.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })

        var usedIDs = safeExerciseIDs
        var result: [Substitution] = []

        for removed in removedExercises {
            let baseKey = removed.id.uuidString.lowercased()
            guard let rules = rulesByBase[baseKey], !rules.isEmpty else { continue }

            // Gather all candidate substitutes from the rules
            let candidates: [(exercise: Exercise, reason: String)] = rules.compactMap { rule in
                let modKey = rule.modifiedExerciseId.lowercased()
                guard let candidate = exerciseByID[modKey] else { return nil }

                // Skip if already used
                guard !usedIDs.contains(candidate.id) else { return nil }

                // Skip if the substitute is also contraindicated
                if isContraindicated(
                    exercise: candidate,
                    injuredRegions: injuredRegions,
                    contraindications: contraindications
                ) {
                    return nil
                }

                return (candidate, rule.reason)
            }

            guard !candidates.isEmpty else { continue }

            // Pick the best candidate: lowest joint load, then lowest stability demand
            let best = candidates.min { a, b in
                let profileA = MovementProfiles.profile(for: a.exercise.pattern)
                let profileB = MovementProfiles.profile(for: b.exercise.pattern)

                if profileA.jointLoad != profileB.jointLoad {
                    return profileA.jointLoad < profileB.jointLoad
                }
                if profileA.stabilityDemand != profileB.stabilityDemand {
                    return profileA.stabilityDemand < profileB.stabilityDemand
                }
                return a.exercise.name < b.exercise.name
            }

            if let best {
                usedIDs.insert(best.exercise.id)
                result.append(Substitution(
                    exercise: best.exercise,
                    originalExerciseId: removed.id,
                    originalExerciseName: removed.name,
                    reason: best.reason
                ))
            }
        }

        return result
    }

    // MARK: - Private

    /// Checks if an exercise has a moderate/severe contraindication
    /// matching the user's injured regions.
    private func isContraindicated(
        exercise: Exercise,
        injuredRegions: Set<String>,
        contraindications: [String: [ContraindicationRow]]
    ) -> Bool {
        let rows = contraindications[exercise.id.uuidString.lowercased()] ?? []
        return rows.contains { row in
            let severity = ExerciseFilterService.parseSeverity(row.minSeverity)
            let matchesInjury = injuredRegions.contains(row.injuryId.lowercased())
            let reasonMatch = row.reason.map { reason in
                injuredRegions.contains { reason.lowercased().contains($0) }
            } ?? false
            return (matchesInjury || reasonMatch) && severity >= 2
        }
    }
}
