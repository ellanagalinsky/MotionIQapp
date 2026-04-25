import Foundation

// MARK: - Scored Exercise

/// An exercise paired with a safety/relevance score.
/// Higher scores indicate better fit for the user's selections.
struct ScoredExercise {
    let exercise: Exercise
    let score: Int
}

// MARK: - Exercise Filter Service

/// Filters exercises by muscle-group targeting and injury contraindications,
/// then ranks remaining exercises by a safety/relevance score based on
/// physical therapy and strength training principles.
struct ExerciseFilterService {

    /// Filters and ranks exercises based on selected muscle groups and injuries.
    ///
    /// Pipeline:
    /// 1. **Muscle filter** — keep exercises whose primary muscles match.
    /// 2. **Contraindication filter** — remove exercises unsafe for injuries.
    /// 3. **Safety scoring** — rank remaining exercises by relevance and safety.
    /// 4. **Sort** — return exercises ordered by score descending.
    ///
    /// - Parameters:
    ///   - exercises: The full exercise pool to filter.
    ///   - selectedMuscles: Muscle groups the user wants to target.
    ///   - selectedInjuries: The user's active injuries to guard against.
    /// - Returns: Safe exercises sorted by relevance/safety score (best first).
    func filterExercises(
        exercises: [Exercise],
        selectedMuscles: [MuscleGroup],
        selectedInjuries: [Injury]
    ) -> [Exercise] {
        var result = exercises

        // Step 1: Muscle-group filter
        if !selectedMuscles.isEmpty {
            let targetMuscles = Set(selectedMuscles)
            result = result.filter { exercise in
                exercise.primaryMuscleGroups.contains { targetMuscles.contains($0) }
            }
        }

        // Step 2: Injury contraindication filter — hard removal
        if !selectedInjuries.isEmpty {
            let injuryNames = Set(selectedInjuries.map { $0.name.lowercased() })
            result = result.filter { exercise in
                let lowerContras = exercise.contraindications.map { $0.lowercased() }
                let isContraindicated = lowerContras.contains { contra in
                    injuryNames.contains { contra.contains($0) }
                }
                return !isContraindicated
            }
        }

        // Step 3: Score and sort
        let targetMuscles = Set(selectedMuscles)
        let injuredMuscles = Set(selectedInjuries.flatMap(\.affectedMuscleGroups))

        let scored = result.map { exercise in
            ScoredExercise(
                exercise: exercise,
                score: safetyScore(
                    for: exercise,
                    targetMuscles: targetMuscles,
                    injuredMuscles: injuredMuscles
                )
            )
        }

        return scored.sorted { $0.score > $1.score }.map(\.exercise)
    }

    // MARK: - Safety Scoring

    /// Computes a safety/relevance score for a single exercise.
    ///
    /// Scoring rules (based on PT and strength training principles):
    ///
    /// | Condition                                         | Points |
    /// |---------------------------------------------------|--------|
    /// | Primary muscles match target muscles              | +2     |
    /// | Secondary muscles match target muscles            | +1     |
    /// | Stable, low-impact movement (machine/seated/low)  | +2     |
    /// | Involves balance, instability, or injured region   | -2     |
    private func safetyScore(
        for exercise: Exercise,
        targetMuscles: Set<MuscleGroup>,
        injuredMuscles: Set<MuscleGroup>
    ) -> Int {
        var score = 0

        // +2: primary muscles match selected targets
        if !targetMuscles.isEmpty {
            let primaryMatch = Set(exercise.primaryMuscleGroups).intersection(targetMuscles)
            if !primaryMatch.isEmpty {
                score += 2
            }
        }

        // +1: secondary muscles match selected targets
        if !targetMuscles.isEmpty {
            let secondaryMatch = Set(exercise.secondaryMuscleGroups).intersection(targetMuscles)
            if !secondaryMatch.isEmpty {
                score += 1
            }
        }

        // +2: stable, low-impact movement
        // Machine-based, cable, or seated exercises with low impact and low spinal load
        // are safer for injured users and beginners.
        if isStableMovement(exercise) {
            score += 2
        }

        // -2: involves balance, instability, or loads through injured region
        // Unilateral exercises require balance; explosive movements increase
        // injury risk; exercises loading injured muscles are penalized.
        if involvesInstabilityOrInjuredRegion(exercise, injuredMuscles: injuredMuscles) {
            score -= 2
        }

        // Movement profile penalties — only applied when injuries exist
        if !injuredMuscles.isEmpty {
            let profile = MovementProfiles.profile(for: exercise.pattern)

            // High joint load (≥3) is risky with injuries → penalize by 2
            if profile.jointLoad >= 3 {
                score -= 2
            }

            // High stability demand (≥3) is risky with injuries → penalize by 1
            if profile.stabilityDemand >= 3 {
                score -= 1
            }

            // Unilateral movement with any injury → slight penalty
            if profile.isUnilateral {
                score -= 1
            }
        }

        return score
    }

    /// Returns true if the exercise is a stable, controlled movement.
    ///
    /// Criteria (any of):
    /// - Uses machine or cable equipment
    /// - Tagged as "machine" in movement tags
    /// - Low impact AND low/no spinal load
    /// - Isometric hold (controlled, no momentum)
    private func isStableMovement(_ exercise: Exercise) -> Bool {
        let equipmentLower = exercise.equipment.map { $0.lowercased() }
        let tagsLower = Set(exercise.movementTags.map { $0.lowercased() })

        let isMachineOrCable = equipmentLower.contains { equip in
            equip.contains("machine") || equip.contains("cable") ||
            equip.contains("smith") || equip.contains("sled")
        }

        let hasStableTag = tagsLower.contains("machine") || tagsLower.contains("isometric")

        let isLowImpactLowSpine =
            exercise.impactLevel.lowercased() == "low" &&
            (exercise.spinalLoad.lowercased() == "low" || exercise.spinalLoad.lowercased() == "none")

        return isMachineOrCable || hasStableTag || isLowImpactLowSpine
    }

    /// Returns true if the exercise involves instability or loads through
    /// an injured muscle region.
    ///
    /// Criteria (any of):
    /// - Unilateral (single-leg/arm → balance demand)
    /// - Explosive or power movement (momentum → injury risk)
    /// - High spinal load with back injuries present
    /// - Exercise targets muscles in the injured region
    private func involvesInstabilityOrInjuredRegion(
        _ exercise: Exercise,
        injuredMuscles: Set<MuscleGroup>
    ) -> Bool {
        let tagsLower = Set(exercise.movementTags.map { $0.lowercased() })

        // Unilateral movements demand balance and stabilization
        if exercise.unilateral { return true }

        // Explosive/power movements increase risk under injury
        if !injuredMuscles.isEmpty {
            if tagsLower.contains("explosive") || tagsLower.contains("power") {
                return true
            }
        }

        // High spinal load when back muscles are injured
        if exercise.spinalLoad.lowercased() == "high" {
            let spinalMuscles: Set<MuscleGroup> = [.lowerBack, .upperBack, .core]
            if !injuredMuscles.intersection(spinalMuscles).isEmpty {
                return true
            }
        }

        // Exercise directly loads an injured muscle group
        if !injuredMuscles.isEmpty {
            let exerciseMuscles = Set(exercise.primaryMuscleGroups + exercise.secondaryMuscleGroups)
            if !exerciseMuscles.intersection(injuredMuscles).isEmpty {
                return true
            }
        }

        return false
    }
}
