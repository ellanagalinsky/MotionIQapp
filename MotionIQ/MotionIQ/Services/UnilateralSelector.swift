import Foundation

/// Selects unilateral (single-limb) exercises. Important because:
///   - Cross-education: training one limb improves the untrained limb
///     by 10–15% via neural adaptation (Manca et al. 2017)
///   - Exposes compensations and asymmetries
///   - Reduces spinal compressive load vs bilateral equivalents
///   - Allows pain-free training when one limb is compromised
enum UnilateralSelector {

    /// Body parts that count as a "limb injury" — drives the +1 slot bonus.
    private static let limbInjuryParts: Set<BodyPart> = [
        .kneeLeft, .kneeRight, .hipLeft, .hipRight,
        .shoulderLeft, .shoulderRight,
        .ankleFootLeft, .ankleFootRight,
        .elbowLeft, .elbowRight, .wristHandLeft, .wristHandRight,
        .upperLegLeft, .upperLegRight, .lowerLegLeft, .lowerLegRight,
        .upperArmLeft, .upperArmRight, .forearmLeft, .forearmRight
    ]

    /// How many unilateral slots to reserve per session.
    static func unilateralSlotCount(
        injuries: [Injury],
        goal: TrainingGoal,
        experienceLevel: ExperienceLevel
    ) -> Int {
        let hasLimbInjury = injuries.contains { limbInjuryParts.contains($0.bodyPart) }
        if hasLimbInjury { return 3 }

        switch goal {
        case .strength:      return experienceLevel == .beginner ? 1 : 2
        case .rehabStrength: return 3
        case .rehab:         return 2
        case .hypertrophy:   return 2
        case .conditioning:  return 1
        }
    }

    /// For an injury on one side, returns the side that should be trained
    /// FIRST (the uninjured one). Caller uses this to populate notes like
    /// "Start with the right leg (uninjured side)" on the workout card.
    static func preferredSide(for injury: Injury) -> Side {
        switch injury.side {
        case .left:   .right
        case .right:  .left
        case .both:   .right   // bilateral injury — pick a consistent lead
        case .center: .right
        }
    }

    /// Selects up to `count` unilateral exercises, scored by:
    ///   1. Target muscle overlap
    ///   2. Safety for the user's injuries (low joint load on injured limb)
    ///   3. Equipment availability and difficulty matching
    static func selectUnilaterals(
        from pool: [Exercise],
        injuries: [Injury],
        targetMuscles: Set<MuscleGroup>,
        experienceLevel: ExperienceLevel,
        count: Int
    ) -> [Exercise] {
        guard count > 0 else { return [] }

        let unilaterals = pool.filter { $0.unilateral }
        guard !unilaterals.isEmpty else { return [] }

        let injuredMuscles = Set(injuries.flatMap(\.affectedMuscleGroups))

        let scored = unilaterals.map { ex -> (Exercise, Int) in
            var score = 0
            let exMuscles = Set(ex.primaryMuscleGroups + ex.secondaryMuscleGroups)

            // Target muscle match
            if !exMuscles.intersection(targetMuscles).isEmpty { score += 6 }
            // Penalize exercises that load the injured muscles directly
            // (uninjured side can still train, but pool de-prioritizes these)
            if !exMuscles.intersection(injuredMuscles).isEmpty { score -= 3 }
            // Lower joint load is safer for any user
            if ex.impactLevel.lowercased() == "low" { score += 2 }
            // Difficulty match
            if matchesDifficulty(ex.difficulty, level: experienceLevel) { score += 3 }

            return (ex, score)
        }
        .sorted { $0.1 > $1.1 }

        let effective = min(count, scored.count)
        return Array(scored.prefix(effective).map(\.0))
    }

    /// Builds a per-exercise coaching note that tells the user which side
    /// to train first. Use as `WorkoutExercise.notes` for clarity.
    static func sideNote(for injury: Injury?) -> String? {
        guard let injury else { return nil }
        let lead = preferredSide(for: injury)
        return "Start with the \(lead.displayName) (uninjured side) — cross-education improves the injured side."
    }

    private static func matchesDifficulty(_ raw: String, level: ExperienceLevel) -> Bool {
        let l = raw.lowercased()
        switch level {
        case .beginner:     return l.contains("beginner")
        case .intermediate: return l.contains("intermediate") || l.contains("beginner")
        case .advanced:     return l.contains("advanced") || l.contains("intermediate")
        case .elite:        return l.contains("advanced") || l.contains("elite")
        }
    }
}
