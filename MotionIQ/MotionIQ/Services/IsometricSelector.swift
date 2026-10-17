import Foundation

/// Selects isometric exercises from a candidate pool. Isometrics are
/// critical for tendon loading without joint motion, pain inhibition
/// (Rio et al. 2015), and motor-control re-establishment around an
/// injured joint.
enum IsometricSelector {

    /// How many isometric slots a session should reserve.
    /// Drives the block builder in `WorkoutGenerator.generateWorkout`.
    static func isometricSlotCount(
        injuries: [Injury],
        rehabPhase: RehabPhase,
        goal: TrainingGoal,
        experienceLevel: ExperienceLevel
    ) -> Int {
        // Acute — every loaded exercise must be isometric or mobility
        if rehabPhase == .acute && !injuries.isEmpty { return 999 }
        // Subacute with injury — pain-modulating isometrics required
        if rehabPhase == .subacute && !injuries.isEmpty { return 3 }
        // Return-to-function with injury — gradual tendon loading
        if rehabPhase == .returnToFunction && !injuries.isEmpty { return 2 }

        switch goal {
        case .rehab:         return 3
        case .rehabStrength: return 2
        case .strength:      return injuries.isEmpty ? 1 : 2
        case .hypertrophy:   return injuries.isEmpty ? 0 : 1
        case .conditioning:  return 0
        }
    }

    /// Selects up to `count` isometric exercises from the pool, prioritized:
    ///   1. Isometrics that target the injured region directly
    ///   2. Isometrics for stabilizers around the injury
    ///   3. Isometrics matching the session's target muscles
    static func selectIsometrics(
        from pool: [Exercise],
        injuries: [Injury],
        targetMuscles: Set<MuscleGroup>,
        count: Int
    ) -> [Exercise] {
        guard count > 0 else { return [] }

        let isometrics = pool.filter { ex in
            ex.movementTags.contains("isometric")
                || ex.movementPattern.contains("isometric")
                || (ex.isRehab && ex.pattern == .rehab)
        }
        guard !isometrics.isEmpty else { return [] }

        let injuredMuscles = Set(injuries.flatMap(\.affectedMuscleGroups))

        let scored = isometrics.map { ex -> (Exercise, Int) in
            var score = 0
            let exMuscles = Set(ex.primaryMuscleGroups + ex.secondaryMuscleGroups)

            // Priority 1: directly loads injured region
            if !exMuscles.intersection(injuredMuscles).isEmpty { score += 10 }
            // Priority 2: matches session target muscles
            if !exMuscles.intersection(targetMuscles).isEmpty { score += 5 }
            // Priority 3: low joint load (safer choice in any context)
            if ex.impactLevel.lowercased() == "low" { score += 2 }
            // Tiebreak: prefer rehab-tagged isometrics with injuries
            if !injuries.isEmpty && ex.isRehab { score += 3 }

            return (ex, score)
        }
        .sorted { $0.1 > $1.1 }

        let effectiveCount = min(count, scored.count)
        return Array(scored.prefix(effectiveCount).map(\.0))
    }

    /// Prescribes hold time + intensity per rehab phase.
    static func prescription(for phase: RehabPhase) -> IsometricPrescription {
        switch phase {
        case .acute:
            IsometricPrescription(sets: 5, holdSeconds: 45, intensityPct: 50)
        case .subacute:
            IsometricPrescription(sets: 4, holdSeconds: 30, intensityPct: 65)
        case .returnToFunction:
            IsometricPrescription(sets: 3, holdSeconds: 20, intensityPct: 75)
        case .returnToSport:
            IsometricPrescription(sets: 3, holdSeconds: 15, intensityPct: 80)
        }
    }
}

struct IsometricPrescription {
    let sets: Int
    let holdSeconds: Int
    let intensityPct: Int

    var repsLabel: String { "\(holdSeconds) sec hold" }
}
