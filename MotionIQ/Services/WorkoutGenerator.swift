import Foundation

struct WorkoutItem: Identifiable {
    let id: UUID
    let exercise: Exercise
    let sets: Int
    let reps: String
    let reason: String
}

struct WorkoutGenerator {

    /// Generates a goal-specific workout from a pre-sorted exercise list.
    ///
    /// The input list is assumed to be sorted by safety score (best first),
    /// so the generator prefers higher-scored exercises by taking from the
    /// front of the list after any goal-specific filtering.
    ///
    /// Programming principles per goal:
    /// - **Rehab**: Controlled, low-impact movements. 2-3 sets, 10-15 reps or time-based.
    /// - **Strength**: Compound-heavy. 3-4 sets, 5-8 reps.
    /// - **Hypertrophy**: Moderate load, mix of compound + isolation. 3-4 sets, 8-12 reps.
    /// - **Conditioning**: Lighter movements, higher reps. 3 sets, 12-20 reps.
    func generateWorkout(
        from exercises: [Exercise],
        goal: TrainingGoal,
        injuries: [Injury] = []
    ) -> [WorkoutItem] {
        guard !exercises.isEmpty else { return [] }

        let config = programConfig(for: goal)

        // Prefer exercises that match the goal's movement preference,
        // then fill remaining slots from the rest of the pool.
        let preferred = exercises.filter(config.preferenceFilter)
        let others = exercises.filter { !config.preferenceFilter($0) }

        // Merged candidate pool: preferred first, then others (both pre-sorted by score)
        let pool = preferred + others
        let targetCount = min(exercises.count, config.exerciseCount)

        // Build the selection with balance constraints
        let selected = selectBalanced(
            from: pool,
            targetCount: targetCount,
            injuries: injuries
        )

        return selected.map { exercise in
            let prescription = prescribe(exercise: exercise, config: config)
            return WorkoutItem(
                id: UUID(),
                exercise: exercise,
                sets: prescription.sets,
                reps: prescription.reps,
                reason: reason(for: exercise, goal: goal, injuries: injuries, workout: selected)
            )
        }
    }

    // MARK: - Legacy (no goal)

    /// Generates a general-purpose workout without a specific training goal.
    func generateWorkout(from exercises: [Exercise], injuries: [Injury] = []) -> [WorkoutItem] {
        generateWorkout(from: exercises, goal: .hypertrophy, injuries: injuries)
    }

    // MARK: - Balanced Selection

    /// Selects exercises ensuring push/pull balance, pattern diversity,
    /// and injury-aware biasing.
    ///
    /// Rules:
    /// 1. Guarantee at least 1 push and 1 pull movement.
    /// 2. No more than 2 exercises with the same movement pattern.
    /// 3. When injuries exist, prefer exercises that don't target injured muscles.
    /// 4. Final count stays within 4–6.
    private func selectBalanced(
        from pool: [Exercise],
        targetCount: Int,
        injuries: [Injury]
    ) -> [Exercise] {
        let count = max(4, min(targetCount, 6))
        let injuredMuscles = Set(injuries.flatMap(\.affectedMuscleGroups))
        let hasInjuries = !injuredMuscles.isEmpty

        var selected: [Exercise] = []
        var patternCounts: [MovementPattern: Int] = [:]
        var usedIDs: Set<UUID> = []
        var compoundCount = 0
        let maxCompounds = 3

        // Helper: whether the exercise can still be added
        func canAdd(_ exercise: Exercise) -> Bool {
            guard !usedIDs.contains(exercise.id) else { return false }
            let p = exercise.pattern
            guard (patternCounts[p, default: 0]) < 2 else { return false }
            // Enforce compound cap — once at max, only non-compounds allowed
            let profile = MovementProfiles.profile(for: exercise.pattern)
            if profile.isCompound && compoundCount >= maxCompounds { return false }
            return true
        }

        // Helper: add an exercise to the selection
        func add(_ exercise: Exercise) {
            selected.append(exercise)
            usedIDs.insert(exercise.id)
            patternCounts[exercise.pattern, default: 0] += 1
            if MovementProfiles.profile(for: exercise.pattern).isCompound {
                compoundCount += 1
            }
        }

        // Step 1: Guarantee at least 1 push
        if let push = pool.first(where: { $0.pattern == .push && canAdd($0) }) {
            add(push)
        }

        // Step 2: Guarantee at least 1 pull
        if let pull = pool.first(where: { $0.pattern == .pull && canAdd($0) }) {
            add(pull)
        }

        // Step 3: Fill remaining slots from the pool
        // When injuries exist, sort candidates so non-affected exercises come first
        let remaining = pool.filter { canAdd($0) }
        let candidates: [Exercise]
        if hasInjuries {
            candidates = remaining.sorted { a, b in
                let aOverlap = Set(a.primaryMuscleGroups).intersection(injuredMuscles).count
                let bOverlap = Set(b.primaryMuscleGroups).intersection(injuredMuscles).count
                return aOverlap < bOverlap
            }
        } else {
            candidates = remaining
        }

        for exercise in candidates {
            guard selected.count < count else { break }
            guard canAdd(exercise) else { continue }
            add(exercise)
        }

        // Reorder to avoid back-to-back high jointLoad (≥3) exercises
        return spreadHighLoad(selected)
    }

    /// Reorders exercises so no two consecutive entries both have jointLoad ≥ 3.
    /// Uses a simple single-pass swap when a collision is found.
    private func spreadHighLoad(_ exercises: [Exercise]) -> [Exercise] {
        guard exercises.count > 2 else { return exercises }
        var result = exercises

        for i in 1..<result.count {
            let prevLoad = MovementProfiles.profile(for: result[i - 1].pattern).jointLoad
            let currLoad = MovementProfiles.profile(for: result[i].pattern).jointLoad

            if prevLoad >= 3 && currLoad >= 3 {
                // Find the nearest later exercise with low jointLoad to swap in
                if let swapIndex = (i + 1..<result.count).first(where: {
                    MovementProfiles.profile(for: result[$0].pattern).jointLoad < 3
                }) {
                    result.swapAt(i, swapIndex)
                }
            }
        }

        return result
    }

    // MARK: - Programming Config

    private struct ProgramConfig {
        let exerciseCount: Int
        let preferenceFilter: (Exercise) -> Bool
        let compoundSets: Int
        let compoundReps: String
        let isolationSets: Int
        let isolationReps: String
    }

    private func programConfig(for goal: TrainingGoal) -> ProgramConfig {
        switch goal {
        case .rehab:
            // Controlled, stable movements. Low volume, higher reps for
            // tissue tolerance and motor control.
            return ProgramConfig(
                exerciseCount: 4,
                preferenceFilter: { $0.isRehab || $0.isPrehab || $0.pattern == .mobility || $0.isIsometric },
                compoundSets: 2,
                compoundReps: "10-15",
                isolationSets: 3,
                isolationReps: "12-15"
            )

        case .strength:
            // Compound-dominant. Heavy loads, low reps, adequate rest.
            return ProgramConfig(
                exerciseCount: 5,
                preferenceFilter: { $0.isCompound },
                compoundSets: 4,
                compoundReps: "5-8",
                isolationSets: 3,
                isolationReps: "6-8"
            )

        case .hypertrophy:
            // Moderate load, moderate reps. Mix of compounds and isolations
            // for mechanical tension and metabolic stress.
            return ProgramConfig(
                exerciseCount: 6,
                preferenceFilter: { $0.isCompound || $0.isIsolation },
                compoundSets: 4,
                compoundReps: "8-12",
                isolationSets: 3,
                isolationReps: "10-12"
            )

        case .conditioning:
            // Lighter loads, higher reps, circuit-style pacing.
            // Prefer movements that elevate heart rate.
            return ProgramConfig(
                exerciseCount: 6,
                preferenceFilter: { !$0.isIsometric && !$0.isRehab },
                compoundSets: 3,
                compoundReps: "12-20",
                isolationSets: 3,
                isolationReps: "15-20"
            )
        }
    }

    // MARK: - Prescription

    private struct Prescription {
        let sets: Int
        let reps: String
    }

    private func prescribe(exercise: Exercise, config: ProgramConfig) -> Prescription {
        // Rehab exercises and mobility work get time-based reps
        if exercise.isRehab || exercise.isPrehab || exercise.pattern == .mobility {
            return Prescription(sets: config.compoundSets, reps: "30 sec hold")
        }

        // Isometric exercises get time-based reps
        if exercise.isIsometric {
            return Prescription(sets: config.compoundSets, reps: "20-30 sec")
        }

        // Compound vs isolation prescription
        if exercise.isCompound {
            return Prescription(sets: config.compoundSets, reps: config.compoundReps)
        } else {
            return Prescription(sets: config.isolationSets, reps: config.isolationReps)
        }
    }

    // MARK: - Reason Generation

    private func reason(
        for exercise: Exercise,
        goal: TrainingGoal,
        injuries: [Injury],
        workout: [Exercise]
    ) -> String {
        let pattern = exercise.pattern.displayName.lowercased()
        let profile = MovementProfiles.profile(for: exercise.pattern)
        let injuredParts = injuries.map { $0.bodyPart.displayName.lowercased() }
        let injuredArea = injuredParts.first ?? "area"

        // --- Injury protection reasons (highest priority) ---

        if (exercise.isRehab || exercise.isPrehab) && !injuries.isEmpty {
            return "Safe corrective movement that protects your injured \(injuredArea)."
        }

        if exercise.isIsometric && !injuries.isEmpty {
            return "Static hold that minimizes load on your injured \(injuredArea)."
        }

        if exercise.pattern == .mobility && !injuries.isEmpty {
            return "Gentle mobility work to maintain range around your \(injuredArea)."
        }

        if !injuries.isEmpty {
            let injuredMuscles = Set(injuries.flatMap(\.affectedMuscleGroups))
            let exerciseMuscles = Set(exercise.primaryMuscleGroups)
            let overlap = exerciseMuscles.intersection(injuredMuscles)

            if overlap.isEmpty {
                return "\(pattern.capitalized) that works away from your injured \(injuredArea)."
            } else {
                return "Minimizes load on your injured \(injuredArea) while still training \(pattern)."
            }
        }

        // --- Movement balance reasons ---

        let workoutPatterns = Set(workout.map(\.pattern))
        if exercise.pattern == .pull && workoutPatterns.contains(.push) {
            return "Balances pushing with pulling for shoulder health."
        }
        if exercise.pattern == .push && workoutPatterns.contains(.pull) {
            return "Balances pulling with pressing for upper-body symmetry."
        }

        // --- Fatigue management reasons ---

        if !profile.isCompound && profile.jointLoad < 3 {
            let compoundsInWorkout = workout.filter {
                MovementProfiles.profile(for: $0.pattern).isCompound
            }.count
            if compoundsInWorkout >= 2 {
                return "Lower-load \(pattern) to avoid overfatigue late in the session."
            }
        }

        // --- Goal-based reasons (default) ---

        switch goal {
        case .strength:
            if exercise.isCompound {
                return "Compound \(pattern) for building maximal strength."
            }
            return "Accessory \(pattern) to support your strength work."

        case .hypertrophy:
            if exercise.isCompound {
                return "Compound \(pattern) for mechanical tension and muscle growth."
            }
            return "Isolation \(pattern) targeting muscle hypertrophy."

        case .rehab:
            return "Controlled \(pattern) movement for tissue recovery."

        case .conditioning:
            return "High-rep \(pattern) to build endurance and elevate heart rate."
        }
    }
}
