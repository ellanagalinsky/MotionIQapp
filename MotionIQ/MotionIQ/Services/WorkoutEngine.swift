import Foundation

/// Injury-aware exercise filtering engine.
/// Uses `injuryRules` derived from exercise_data.json injury_tags
/// to remove unsafe exercises for a user's active injuries.
enum WorkoutEngine {

    // MARK: - Injury Rules

    /// Maps body-region keys to the `injury_tags` values from exercise_data.json
    /// that should be excluded for a user with that injury.
    ///
    /// Keys match simplified BodyPart identifiers (left/right variants
    /// are resolved before lookup — e.g. `.kneeLeft` → `"knee"`).
    static let injuryRules: [String: [String]] = [
        // Knee
        "knee":          ["deep_knee_flexion", "jumping", "impact_high",
                          "single_leg_instability", "pivoting"],
        // Shoulder
        "shoulder":      ["overhead_press", "overhead_load", "wide_grip_press",
                          "deep_press", "jerky_movements"],
        // Lower back / Spine
        "lower_back":    ["spinal_load_high", "axial_load", "flexion_under_load",
                          "heavy_pull", "loaded_extension", "rotation"],
        // Upper back
        "upper_back":    ["spinal_load_high", "axial_load", "heavy_pull"],
        // Hip
        "hip":           ["deep_hip_flexion", "rotation", "pivoting",
                          "impact_high", "jumping"],
        // Neck
        "neck":          ["axial_load", "overhead_load", "spinal_load_high",
                          "jerky_movements"],
        // Ankle / Foot
        "ankle":         ["jumping", "impact_high", "running",
                          "single_leg_instability", "pivoting"],
        // Elbow
        "elbow":         ["overhead_press", "heavy_pull", "overextension",
                          "wide_grip_press"],
        // Wrist / Hand
        "wrist":         ["front_rack", "overhead_load", "deep_press"],
        // Upper arm (bicep/tricep area)
        "upper_arm":     ["heavy_pull", "overextension", "overhead_press"],
        // Upper leg (quad/hamstring)
        "upper_leg":     ["deep_knee_flexion", "jumping", "impact_high",
                          "single_leg_instability"],
        // Lower leg (shin/calf)
        "lower_leg":     ["jumping", "impact_high", "running"],
        // Chest
        "chest":         ["deep_press", "wide_grip_press", "overhead_load"],
        // Core / Abs
        "core":          ["flexion_under_load", "rotation", "loaded_extension"],
        // Forearm
        "forearm":       ["heavy_pull", "front_rack", "overextension"],
    ]

    // MARK: - BodyPart → Key

    /// Resolves a BodyPart enum case to its injury-rules lookup key by
    /// stripping the left/right suffix.
    static func injuryKey(for bodyPart: BodyPart) -> String {
        switch bodyPart {
        case .cervicalSpineLeft, .cervicalSpineRight:    return "neck"
        case .shoulderLeft, .shoulderRight:            return "shoulder"
        case .chest:                                   return "chest"
        case .coreAbs:                                 return "core"
        case .upperBack:                               return "upper_back"
        case .lowerBack:                               return "lower_back"
        case .upperArmLeft, .upperArmRight:            return "upper_arm"
        case .elbowLeft, .elbowRight:                  return "elbow"
        case .forearmLeft, .forearmRight:               return "forearm"
        case .wristHandLeft, .wristHandRight:          return "wrist"
        case .hipLeft, .hipRight:                      return "hip"
        case .upperLegLeft, .upperLegRight:            return "upper_leg"
        case .kneeLeft, .kneeRight:                    return "knee"
        case .lowerLegLeft, .lowerLegRight:            return "lower_leg"
        case .ankleFootLeft, .ankleFootRight:          return "ankle"
        }
    }

    // MARK: - Filter

    /// Filters out exercises that are unsafe for the given injury keys.
    ///
    /// An exercise is removed if:
    /// 1. Any of its `injuryTags` match a restricted tag from `injuryRules`, OR
    /// 2. Any of its `contraindications` contain an injury key as a substring
    ///    (case-insensitive, e.g. `"knee"` matches `"Knee pain"`).
    ///
    /// - Parameters:
    ///   - exercises: The full exercise pool to filter.
    ///   - injuries: Injury keys matching `injuryRules` keys
    ///     (e.g. `["knee", "lower_back"]`).
    /// - Returns: Exercises that are safe for the given injuries.
    static func filterExercises(exercises: [Exercise], injuries: [String]) -> [Exercise] {
        guard !injuries.isEmpty else { return exercises }

        // 1. Collect restricted injury_tags from the rules
        var restrictedTags: Set<String> = []
        for key in injuries {
            if let tags = injuryRules[key] {
                restrictedTags.formUnion(tags)
            }
        }

        // 2. Normalize injury keys for contraindication substring matching
        //    e.g. "lower_back" → "lower back" so it matches "Lower back pain"
        let injuryTerms = injuries.map { $0.replacingOccurrences(of: "_", with: " ").lowercased() }

        return exercises.filter { exercise in
            // Never remove rehab/prehab/mobility — they're designed for injury recovery
            if exercise.isRehab || exercise.isPrehab
                || exercise.pattern == .mobility || exercise.pattern == .rehab {
                return true
            }

            // Check injuryTags against restricted set
            let hasRestrictedTag = exercise.injuryTags.contains { restrictedTags.contains($0) }
            guard !hasRestrictedTag else { return false }

            // Check contraindications for injury keyword match
            let hasMatchingContra = exercise.contraindications.contains { contra in
                let lowerContra = contra.lowercased()
                return injuryTerms.contains { lowerContra.contains($0) }
            }
            return !hasMatchingContra
        }
    }

    // MARK: - Injury-Aware Filtering

    /// Filters exercises using the full InjuryFilter system, which applies
    /// named injury profiles, severity-based pattern restrictions, and
    /// contraindication matching.
    static func filterWithAlternatives(
        exercises: [Exercise],
        injuries: [Injury]
    ) -> InjuryFilterResult {
        InjuryFilter.filter(exercises: exercises, injuries: injuries)
    }

    // MARK: - Full Workout Generation Pipeline

    /// Generates a complete `Workout` from a `WorkoutRequest`, running the
    /// full pipeline: filter equipment → filter injuries → select
    /// exercises targeting requested muscles → prescribe sets/reps/rest
    /// based on intensity and goal.
    ///
    /// Pipeline steps:
    /// 1. Filter to exercises matching available equipment.
    /// 2. Remove contraindicated exercises via `InjuryFilter`.
    /// 3. Select exercises targeting the requested muscle groups, balancing
    ///    compounds and isolations across movement patterns.
    /// 4. Prescribe sets, reps, and rest based on the goal and intensity.
    /// 5. Wrap into a `Workout` with estimated duration.
    static func generate(from request: WorkoutRequest, exercises all: [Exercise]) -> WorkoutResult {

        let log = FilterDebugLog()
        log.header("WorkoutEngine.generate — Full Pipeline")
        log.line("Total exercises loaded: \(all.count)")
        log.line("Goal: \(request.goal.displayName)")
        log.line("Intensity: \(request.intensity.displayName)")
        log.line("Level: \(request.level.rawValue)")
        log.line("Target muscles: \(request.muscleGroups.map(\.displayName))")
        log.line("Equipment: \(request.equipment.map(\.displayName))")
        log.line("Injuries: \(request.injuries.map { "\($0.bodyPart.displayName) (\($0.severity.displayName))" })")
        log.line("Requested exercise count: \(request.exerciseCount)")

        // Step 1: Equipment filter
        let equipmentFiltered = filterByEquipment(
            exercises: all,
            available: request.equipment
        )
        log.line("After equipment filter: \(equipmentFiltered.count) (removed \(all.count - equipmentFiltered.count))")

        // Step 2: Injury filter (InjuryFilter.filter has its own logging)
        let injuryResult = InjuryFilter.filter(
            exercises: equipmentFiltered,
            injuries: request.injuries
        )
        let safePool = injuryResult.safeExercises
        log.line("After injury filter: \(safePool.count) safe, \(injuryResult.removedExercises.count) removed")

        // Step 3: Select exercises targeting requested muscles
        let selected = selectExercises(
            from: safePool,
            targeting: request.muscleGroups,
            intensity: request.intensity,
            count: request.exerciseCount
        )
        log.line("Selected for workout: \(selected.count)")
        for (i, ex) in selected.enumerated() {
            log.line("  \(i + 1). \(ex.name) [\(ex.pattern.displayName)]")
        }

        // Step 4: Prescribe sets/reps/rest based on goal + intensity
        let prescribed = selected.enumerated().map { index, exercise in
            let rx = prescribe(
                exercise: exercise,
                intensity: request.intensity,
                goal: request.goal,
                level: request.level
            )
            return WorkoutExercise(
                exercise: exercise,
                sets: rx.sets,
                reps: rx.reps,
                restSeconds: rx.rest,
                notes: rx.notes,
                order: index
            )
        }

        // Step 5: Build workout
        let duration = estimateDuration(exercises: prescribed)
        let name = buildWorkoutName(
            muscles: request.muscleGroups,
            goal: request.goal
        )

        let workout = Workout(
            name: name,
            exercises: prescribed,
            estimatedDuration: duration
        )

        log.line("Workout: \(name), \(duration) min estimated")
        log.footer()

        return WorkoutResult(
            workout: workout,
            removedByInjury: injuryResult.removedExercises,
            removedByEquipment: all.count - equipmentFiltered.count,
            poolSize: safePool.count
        )
    }

    // MARK: - Legacy Generation (pre-filtered pool)

    /// Picks a balanced set of exercises from a pre-filtered pool and prescribes
    /// sets/reps/rest based on the user's fitness level.
    static func generateWorkout(
        from exercises: [Exercise],
        level: ExperienceLevel = .intermediate,
        count: Int = 6
    ) -> [WorkoutExercise] {
        guard !exercises.isEmpty else { return [] }

        let selected = selectExercises(
            from: exercises,
            targeting: [],
            intensity: .moderate,
            count: count
        )

        return selected.enumerated().map { index, exercise in
            let rx = prescribe(
                exercise: exercise,
                intensity: .moderate,
                goal: .generalFitness,
                level: level
            )
            return WorkoutExercise(
                exercise: exercise,
                sets: rx.sets,
                reps: rx.reps,
                restSeconds: rx.rest,
                order: index
            )
        }
    }

    // MARK: - Equipment Matching

    /// Maps each `Equipment` enum case to the freeform equipment strings
    /// used in exercise_data.json. An exercise is included if *all* of its
    /// equipment strings match at least one available item.
    private static let equipmentKeywords: [Equipment: [String]] = [
        .bodyweight:      ["bodyweight"],
        .barbell:         ["barbell", "ez-bar", "trap bar", "safety bar", "landmine"],
        .dumbbell:        ["dumbbell", "dumbbells"],
        .kettlebell:      ["kettlebell", "kettlebells"],
        .cable:           ["cable machine", "cable"],
        .machine:         ["machine", "sled", "smith machine", "ghd",
                           "pec deck", "leg press", "leg extension",
                           "hack squat", "belt squat", "chest press",
                           "shoulder press machine", "t-bar"],
        .resistanceBands: ["resistance band", "band"],
        // A bare "bar" used to be in this list, which let a pull-up bar
        // satisfy every barbell exercise.
        .pullUpBar:       ["pull-up bar", "pull up bar", "pullup bar", "pull_up_bar",
                           "chin-up bar", "chin up bar", "rig", "parallel bars"],
        .bench:           ["bench", "incline bench", "decline bench",
                           "preacher bench", "back extension bench"],
        .rack:            ["rack"],
        .foam_roller:     ["foam roller"],
        .medicineBall:    ["medicine ball"],
        .stabilityBall:   ["swiss ball", "stability ball"],
        .trx:             ["trx", "suspension"],
    ]

    /// Filters exercises to those whose equipment requirements are satisfiable
    /// by the user's available equipment. Bodyweight is always available.
    static func filterByEquipment(
        exercises: [Exercise],
        available: [Equipment]
    ) -> [Exercise] {
        // Build a flat set of lowercase equipment keywords the user has
        var keywords: Set<String> = []
        // Bodyweight is always implicitly available
        var allAvailable = available
        if !allAvailable.contains(.bodyweight) {
            allAvailable.append(.bodyweight)
        }
        for equip in allAvailable {
            if let kws = equipmentKeywords[equip] {
                keywords.formUnion(kws.map { $0.lowercased() })
            }
        }

        return exercises.filter { exercise in
            // An exercise passes if every piece of equipment it needs can be
            // matched to something the user has. Equipment strings like
            // "Dumbbell or Kettlebell" pass if either side matches.
            exercise.equipment.allSatisfy { equipStr in
                let lower = equipStr.lowercased()
                // "Bodyweight" always passes
                if lower.contains("bodyweight") { return true }
                // Check if any available keyword is contained in the string
                return keywords.contains { lower.contains($0) }
            }
        }
    }

    // MARK: - Exercise Selection

    /// Selects a balanced set of exercises targeting the requested muscle groups.
    ///
    /// Strategy:
    /// 1. Prioritize compounds that hit multiple requested muscles.
    /// 2. One compound per movement pattern for variety.
    /// 3. Fill with isolations targeting uncovered muscles.
    /// 4. Add prehab/rehab if injuries are present.
    /// 5. Always include one core exercise.
    private static func selectExercises(
        from pool: [Exercise],
        targeting muscleGroups: [MuscleGroup],
        intensity: Intensity,
        count: Int
    ) -> [Exercise] {
        guard !pool.isEmpty else { return [] }

        let targetMuscles = Set(muscleGroups)
        let hasTargets = !targetMuscles.isEmpty

        // Partition the pool
        let compounds = pool.filter(\.isCompound)
        let isolations = pool.filter(\.isIsolation)
        let corePool = pool.filter { $0.pattern == .core }
        let rehabPool = pool.filter { $0.isRehab || $0.isPrehab }

        var selected: [Exercise] = []
        var selectedIds: Set<UUID> = []
        var usedPatterns: Set<MovementPattern> = []
        var coveredMuscles: Set<MuscleGroup> = []

        // Helper to add an exercise
        func add(_ exercise: Exercise) {
            guard selectedIds.insert(exercise.id).inserted else { return }
            selected.append(exercise)
            usedPatterns.insert(exercise.pattern)
            coveredMuscles.formUnion(exercise.primaryMuscleGroups)
        }

        // Determine exercise budget based on intensity
        let compoundBudget: Int
        let targetCount: Int
        switch intensity {
        case .light:
            compoundBudget = max(1, count / 3)
            targetCount = count
        case .moderate:
            compoundBudget = max(2, count / 2)
            targetCount = count
        case .high:
            compoundBudget = max(3, (count * 2) / 3)
            targetCount = count
        }

        // Step 1: Score and pick compounds that cover requested muscles
        let scoredCompounds: [(Exercise, Int)] = compounds.map { ex in
            let overlap = Set(ex.primaryMuscleGroups).intersection(targetMuscles).count
            let secondaryOverlap = Set(ex.secondaryMuscleGroups).intersection(targetMuscles).count
            return (ex, hasTargets ? (overlap * 3 + secondaryOverlap) : 1)
        }
        .filter { $0.1 > 0 || !hasTargets }
        .sorted { $0.1 > $1.1 }

        // Shuffle within score tiers for variety, then pick one per pattern.
        // Require a minimum score of 2 when we have specific targets —
        // a single secondary-muscle match (score 1) isn't worth including
        // an off-target compound.
        let minCompoundScore = hasTargets ? 2 : 0
        let shuffledCompounds = scoredCompounds.shuffled().sorted { $0.1 > $1.1 }
        for (exercise, score) in shuffledCompounds {
            guard score >= minCompoundScore else { continue }
            guard !usedPatterns.contains(exercise.pattern) else { continue }
            add(exercise)
            if selected.count >= compoundBudget { break }
        }

        // Step 2: Fill with isolations for uncovered target muscles
        let uncovered = targetMuscles.subtracting(coveredMuscles)
        if !uncovered.isEmpty && selected.count < targetCount - 1 {
            let scoredIsolations: [(Exercise, Int)] = isolations
                .filter { !selectedIds.contains($0.id) }
                .map { ex in
                    let overlap = Set(ex.primaryMuscleGroups).intersection(uncovered).count
                    return (ex, overlap)
                }
                .filter { $0.1 > 0 }
                .sorted { $0.1 > $1.1 }

            for (exercise, _) in scoredIsolations {
                add(exercise)
                let stillUncovered = targetMuscles.subtracting(coveredMuscles)
                if stillUncovered.isEmpty || selected.count >= targetCount - 1 { break }
            }
        }

        // Step 3: Fill remaining slots with best-matching exercises
        // Prefer exercises that cover new muscle groups and avoid
        // repeating the same movement pattern too often
        if selected.count < targetCount - 1 {
            let remaining = pool.filter { !selectedIds.contains($0.id) && $0.pattern != .core }
            let scored: [(Exercise, Int)] = remaining.map { ex in
                let overlap = Set(ex.primaryMuscleGroups).intersection(targetMuscles).count
                let newMuscle = ex.primaryMuscleGroups.contains { !coveredMuscles.contains($0) } ? 2 : 0
                // Penalize exercises from patterns we've already used twice
                let patternCount = selected.filter { $0.pattern == ex.pattern }.count
                let patternPenalty = patternCount >= 2 ? 5 : (patternCount >= 1 ? 1 : 0)
                return (ex, hasTargets ? (overlap * 2 + newMuscle - patternPenalty) : max(0, 1 - patternPenalty))
            }
            .sorted { $0.1 > $1.1 }

            for (exercise, _) in scored {
                add(exercise)
                if selected.count >= targetCount - 1 { break }
            }
        }

        // Step 4: Add one core exercise
        if let core = corePool.filter({ !selectedIds.contains($0.id) }).randomElement() {
            add(core)
        }

        // Step 5: For light intensity, prepend a rehab/mobility exercise
        if intensity == .light {
            if let warmup = rehabPool.filter({ !selectedIds.contains($0.id) })
                .filter({ ex in
                    !hasTargets || ex.allMuscleGroups.contains(where: { targetMuscles.contains($0) })
                })
                .randomElement() {
                selected.insert(warmup, at: 0)
                selectedIds.insert(warmup.id)
            }
        }

        return Array(selected.prefix(targetCount))
    }

    // MARK: - Prescription

    private struct Prescription {
        let sets: Int
        let reps: String
        let rest: Int
        let notes: String?
    }

    /// Prescribes sets, reps, and rest for an exercise based on the workout's
    /// intensity, goal, and the user's experience level.
    ///
    /// The goal drives the rep/set scheme:
    /// - **Strength**: Low reps, high sets, long rest.
    /// - **Hypertrophy**: Moderate reps, moderate sets, moderate rest.
    /// - **Endurance / Weight Loss**: High reps, shorter rest.
    /// - **Rehabilitation**: Conservative, higher reps, light load.
    ///
    /// Intensity then scales within that range:
    /// - **Light**: Fewer sets, longer rest.
    /// - **Moderate**: Standard prescription.
    /// - **High**: More sets, shorter rest.
    private static func prescribe(
        exercise: Exercise,
        intensity: Intensity,
        goal: Goal,
        level: ExperienceLevel
    ) -> Prescription {
        let isRehabOrMobility = exercise.pattern == .rehab || exercise.pattern == .mobility
        let isCore = exercise.pattern == .core

        if isRehabOrMobility {
            return prescribeRehab(intensity: intensity)
        }
        if isCore {
            return prescribeCore(intensity: intensity, isIsometric: exercise.isIsometric)
        }

        let base = basePrescription(
            goal: goal,
            isCompound: exercise.isCompound,
            level: level
        )

        // Scale by intensity
        return applyIntensity(base: base, intensity: intensity)
    }

    /// The base prescription table driven by goal and exercise type.
    private static func basePrescription(
        goal: Goal,
        isCompound: Bool,
        level: ExperienceLevel
    ) -> Prescription {
        // Evidence base: hypertrophy is load-independent from ~6–30 reps when sets
        // are 0–3 RIR (Schoenfeld 2017/2021); ≥80% 1RM is superior for strength;
        // compound lifts need ≥2 min rest (Schoenfeld 2016, Singer 2024); slow tempo
        // adds nothing outside rehab (Schoenfeld 2015); high-rep/short-rest lifting
        // is not superior for fat loss. Beginners plateau-free at ~10 sets/muscle/wk.
        let beginnerSets = level == .beginner
        switch goal {
        case .strength:
            if isCompound {
                return Prescription(sets: beginnerSets ? 3 : 4, reps: "3-5", rest: 180, notes: "1-3 RIR, full recovery between sets")
            }
            return Prescription(sets: 3, reps: "6-10", rest: 120, notes: "2 RIR")

        case .hypertrophy:
            if isCompound {
                return Prescription(sets: beginnerSets ? 3 : 4, reps: "6-10", rest: 120, notes: "0-2 RIR on final set, full ROM")
            }
            return Prescription(sets: 3, reps: "8-15", rest: 90, notes: "0-2 RIR, load the stretched position")

        case .endurance, .weightLoss:
            // Fat loss comes from energy balance + retained muscle, so the lifting
            // prescription stays a hypertrophy prescription; conditioning is separate.
            if isCompound {
                return Prescription(sets: 3, reps: "8-12", rest: 120, notes: "1-2 RIR")
            }
            return Prescription(sets: 3, reps: "10-15", rest: 90, notes: "1-2 RIR")

        case .mobility:
            return Prescription(sets: 2, reps: "10-12", rest: 30, notes: "Controlled, end-range focus")

        case .rehabilitation:
            return Prescription(sets: 3, reps: "10-15", rest: 60, notes: "Pain ≤3/10 acceptable if it settles within 24h")

        case .sport:
            if isCompound {
                return Prescription(sets: 4, reps: "4-6", rest: 180, notes: "Explosive concentric intent, 2 RIR")
            }
            return Prescription(sets: 3, reps: "8-12", rest: 90, notes: nil)

        case .generalFitness:
            if isCompound {
                switch level {
                case .beginner:     return Prescription(sets: 3, reps: "8-12", rest: 120, notes: "2-3 RIR")
                case .intermediate: return Prescription(sets: 3, reps: "6-10", rest: 120, notes: "1-2 RIR")
                case .advanced:     return Prescription(sets: 4, reps: "5-8", rest: 150, notes: "1-2 RIR")
                case .elite:        return Prescription(sets: 4, reps: "4-8", rest: 180, notes: "1-2 RIR")
                }
            }
            switch level {
            case .beginner:     return Prescription(sets: 2, reps: "10-15", rest: 90, notes: "2 RIR")
            case .intermediate: return Prescription(sets: 3, reps: "8-15", rest: 90, notes: "1-2 RIR")
            case .advanced:     return Prescription(sets: 3, reps: "8-12", rest: 90, notes: "0-2 RIR")
            case .elite:        return Prescription(sets: 4, reps: "8-15", rest: 90, notes: "0-2 RIR")
            }

        case .rehabStrength:
            if isCompound {
                return Prescription(sets: 3, reps: "8-12", rest: 120, notes: "2-3 RIR, pain ≤3/10")
            }
            return Prescription(sets: 3, reps: "10-15", rest: 90, notes: "Pain-free range of motion")

        case .conditioning:
            // Strength work inside a conditioning block still uses adequate rest;
            // the metabolic stimulus comes from the conditioning pieces themselves.
            if isCompound {
                return Prescription(sets: 3, reps: "8-12", rest: 90, notes: "2 RIR")
            }
            return Prescription(sets: 3, reps: "12-15", rest: 60, notes: "1-2 RIR")

        case .athleticPerformance:
            if isCompound {
                return Prescription(sets: 5, reps: "3-5", rest: 180, notes: "Maximal velocity intent, 2 RIR")
            }
            return Prescription(sets: 3, reps: "6-8", rest: 120, notes: "Explosive tempo")

        case .calisthenics:
            // Bodyweight skill ladder. Lower volume than traditional
            // strength because the difficulty scales via progression
            // variants rather than added load.
            if isCompound {
                return Prescription(sets: 4, reps: "5-10", rest: 120, notes: "Strict form, full ROM, 1-2 RIR")
            }
            return Prescription(sets: 3, reps: "8-15", rest: 90, notes: "Skill-focused, 1-2 RIR")

        case .hyroxConditioning:
            // Hyrox-style: station work is high-rep, but strength support still
            // needs recoverable rest so lifting quality is maintained.
            if isCompound {
                return Prescription(sets: 4, reps: "15-20", rest: 60, notes: "Station pace, 2 RIR")
            }
            return Prescription(sets: 3, reps: "12-15", rest: 45, notes: "Minimal rest, explosive intent")

        case .returnToWorkout:
            // Gradual ramp. Generator should call this with the matching
            // phase intensity; the base table here matches Phase 2
            // (foundation) volume — light-to-moderate, longer rest.
            if isCompound {
                return Prescription(sets: 3, reps: "8-12", rest: 120, notes: "3 RIR, re-establish movement quality")
            }
            return Prescription(sets: 2, reps: "10-15", rest: 90, notes: "3 RIR, full ROM")

        case .returnToSport:
            // Legacy decode path — kept so previously-saved programs
            // still resolve. Use rehabStrength-style prescription.
            if isCompound {
                return Prescription(sets: 3, reps: "6-10", rest: 120, notes: "Controlled tempo, pain-free range")
            }
            return Prescription(sets: 3, reps: "10-12", rest: 90, notes: "Progressive loading")
        }
    }

    /// Scales sets and rest based on the selected intensity.
    private static func applyIntensity(
        base: Prescription,
        intensity: Intensity
    ) -> Prescription {
        switch intensity {
        // Intensity scales volume only — rest stays adequate at every level
        // because cutting rest reduces per-set reps and hypertrophy.
        case .light:
            return Prescription(
                sets: max(2, base.sets - 1),
                reps: base.reps,
                rest: base.rest,
                notes: base.notes
            )
        case .moderate:
            return base
        case .high:
            return Prescription(
                sets: min(5, base.sets + 1),
                reps: base.reps,
                rest: base.rest,
                notes: base.notes
            )
        }
    }

    private static func prescribeCore(intensity: Intensity, isIsometric: Bool) -> Prescription {
        if isIsometric {
            switch intensity {
            case .light:
                return Prescription(sets: 2, reps: "20 sec", rest: 45, notes: nil)
            case .moderate:
                return Prescription(sets: 3, reps: "30 sec", rest: 45, notes: nil)
            case .high:
                return Prescription(sets: 4, reps: "45 sec", rest: 30, notes: nil)
            }
        }
        switch intensity {
        case .light:
            return Prescription(sets: 2, reps: "10-12", rest: 45, notes: nil)
        case .moderate:
            return Prescription(sets: 3, reps: "12-15", rest: 45, notes: nil)
        case .high:
            return Prescription(sets: 4, reps: "15-20", rest: 30, notes: nil)
        }
    }

    private static func prescribeRehab(intensity: Intensity) -> Prescription {
        switch intensity {
        case .light:
            return Prescription(sets: 2, reps: "10-12", rest: 45, notes: "Pain-free range only")
        case .moderate:
            return Prescription(sets: 2, reps: "12-15", rest: 45, notes: nil)
        case .high:
            return Prescription(sets: 3, reps: "12-15", rest: 30, notes: nil)
        }
    }

    // MARK: - Helpers

    /// Estimates a workout's length in minutes from its prescriptions: work
    /// time per set (holds use their seconds, reps about 3.5 s each), rest
    /// between sets, a 45 s change-over per exercise, and a 5 min warm-up when
    /// the session has strength work. Rounded up to 5 minutes.
    static func estimateDuration(exercises: [WorkoutExercise]) -> Int {
        guard !exercises.isEmpty else { return 0 }
        var total = 0.0
        var hasStrength = false
        for we in exercises {
            let work = workSeconds(for: we.reps)
            total += Double(we.sets) * work
            total += Double(max(0, we.sets - 1) * we.restSeconds)
            total += 45
            if !we.exercise.isTherapeutic { hasStrength = true }
        }
        if hasStrength { total += 300 }
        let minutes = Int((total / 60).rounded(.up))
        return max(5, ((minutes + 4) / 5) * 5)
    }

    /// Seconds of work one set takes, read from the reps string.
    static func workSeconds(for reps: String) -> Double {
        let lower = reps.lowercased()
        let numbers = lower.split(whereSeparator: { !$0.isNumber }).compactMap { Double($0) }
        if lower.contains("min"), let n = numbers.first { return n * 60 }
        // Running: about 5:30 per km at an easy-to-moderate pace
        if lower.contains("km"), let n = numbers.first { return n * 330 }
        if lower.range(of: #"\d\s*m\b"#, options: .regularExpression) != nil, let n = numbers.first { return n * 0.33 }
        let isHold = lower.contains("sec") || lower.contains("hold")
            || lower.range(of: #"\d\s*s\b"#, options: .regularExpression) != nil
        if isHold {
            // "10 × 5 s": ten holds of five seconds
            if (lower.contains("×") || lower.contains(" x ")), numbers.count >= 2 { return numbers[0] * numbers[1] }
            return numbers.max() ?? 30
        }
        if lower.contains("amrap") { return 45 }
        return (numbers.max() ?? 10) * 3.5
    }

    /// Builds a human-readable workout name from the target muscles and goal.
    private static func buildWorkoutName(
        muscles: [MuscleGroup],
        goal: Goal
    ) -> String {
        if muscles.isEmpty {
            return "\(goal.displayName) Workout"
        }

        let hasUpper = muscles.contains(where: \.isUpperBody)
        let hasLower = muscles.contains(where: \.isLowerBody)
        let hasCore = muscles.contains(where: \.isCore)

        if hasUpper && hasLower {
            return "Full Body \(goal.displayName)"
        }
        if hasUpper && !hasLower {
            return "Upper Body \(goal.displayName)"
        }
        if hasLower && !hasUpper {
            return "Lower Body \(goal.displayName)"
        }
        if hasCore {
            return "Core \(goal.displayName)"
        }

        // Specific muscles
        let names = muscles.prefix(3).map(\.displayName)
        return names.joined(separator: " & ") + " Workout"
    }
}

// MARK: - Workout Intensity

/// The desired intensity level for a workout. Affects exercise count
/// composition (compound vs isolation ratio), set counts, and rest times.
enum Intensity: String, Codable, CaseIterable, Identifiable, Hashable {
    case light
    case moderate
    case high

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .light:    return "Light"
        case .moderate: return "Moderate"
        case .high:     return "High"
        }
    }

    var description: String {
        switch self {
        case .light:    return "Warm-up pace, fewer sets, longer rest"
        case .moderate: return "Standard training session"
        case .high:     return "Push limits, more sets, shorter rest"
        }
    }

    var icon: String {
        switch self {
        case .light:    return "flame"
        case .moderate: return "flame.fill"
        case .high:     return "bolt.fill"
        }
    }
}

// MARK: - Workout Request / Result

/// All inputs needed to generate a workout.
struct WorkoutRequest {
    /// Target muscle groups to train. Empty means full-body.
    var muscleGroups: [MuscleGroup]
    /// Equipment the user has access to.
    var equipment: [Equipment]
    /// Active injuries to filter around.
    var injuries: [Injury]
    /// Desired workout intensity.
    var intensity: Intensity
    /// Training goal driving the rep/set scheme.
    var goal: Goal
    /// User experience level for scaling.
    var level: ExperienceLevel
    /// Target number of exercises in the workout.
    var exerciseCount: Int

    init(
        muscleGroups: [MuscleGroup] = [],
        equipment: [Equipment] = [.bodyweight],
        injuries: [Injury] = [],
        intensity: Intensity = .moderate,
        goal: Goal = .generalFitness,
        level: ExperienceLevel = .intermediate,
        exerciseCount: Int = 6
    ) {
        self.muscleGroups = muscleGroups
        self.equipment = equipment
        self.injuries = injuries
        self.intensity = intensity
        self.goal = goal
        self.level = level
        self.exerciseCount = exerciseCount
    }
}

/// The output of a workout generation, including the workout itself
/// and metadata about what was filtered.
struct WorkoutResult {
    /// The generated workout with prescribed exercises.
    let workout: Workout
    /// Exercises removed because of injury contraindications.
    let removedByInjury: [Exercise]
    /// Number of exercises removed because of equipment constraints.
    let removedByEquipment: Int
    /// Total exercises in the safe pool after all filters.
    let poolSize: Int
}
