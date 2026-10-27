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

/// Three-gate pipeline:
///
/// 1. **Biomechanical caps** (`BodyRegionImpactMap.biomechanicalCaps`): block
///    exercises whose joint stress scores exceed the cap for the most
///    restrictive active injury.
/// 2. **Movement pattern restriction** (`BodyRegionImpactMap.blockedPatterns`).
/// 3. **Clinical contraindication rows**, resolved to the person's injuries
///    through `InjuryRuleIndex`: severe blocks, moderate needs a
///    modification, mild ranks lower.
///
/// At each gate, a catalog modification written for one of the person's
/// injuries keeps the exercise in `modifiedExercises` instead of dropping it.
enum ExerciseClassifier {

    static func classifyExercises(
        exercises: [Exercise],
        injuries: [Injury],
        contraindications: [String: [ContraindicationRow]],
        modifications: [ExerciseModification],
        ruleIndex: InjuryRuleIndex
    ) -> ClassifiedPool {

        guard !injuries.isEmpty else {
            return ClassifiedPool(
                rehabExercises:    exercises.filter { $0.isRehab || $0.isPrehab },
                safeExercises:     exercises.filter { !$0.isRehab && !$0.isPrehab },
                modifiedExercises: [],
                blockedExercises:  []
            )
        }

        let activeInjuries = injuries.filter { $0.isActive }

        // Most restrictive injury wins per biomechanical score
        var caps = BiomechanicalCaps.unrestricted
        for injury in activeInjuries {
            let injuryCaps = BodyRegionImpactMap.biomechanicalCaps(for: injury.bodyPart, severity: injury.severity)
            caps = BiomechanicalCaps(
                cervicalLoad:      min(caps.cervicalLoad,      injuryCaps.cervicalLoad),
                lumbarLoad:        min(caps.lumbarLoad,        injuryCaps.lumbarLoad),
                axialCompression:  min(caps.axialCompression,  injuryCaps.axialCompression),
                stabilityDemand:   min(caps.stabilityDemand,   injuryCaps.stabilityDemand),
                impactLoad:        min(caps.impactLoad,        injuryCaps.impactLoad),
                shoulderLoad:      min(caps.shoulderLoad,      injuryCaps.shoulderLoad),
                balanceComplexity: min(caps.balanceComplexity, injuryCaps.balanceComplexity)
            )
        }

        var blockedPatterns: Set<String> = []
        for injury in activeInjuries {
            blockedPatterns.formUnion(BodyRegionImpactMap.blockedPatterns(for: injury.bodyPart, severity: injury.severity))
        }

        let modService = ModificationService()
        var rehabPool:    [Exercise] = []
        var safePool:     [Exercise] = []
        var modifiedPool: [(Exercise, String)] = []
        var blockedPool:  [Exercise] = []

        func keepOrBlock(_ exercise: Exercise) {
            if let note = modService.note(for: exercise, modifications: modifications, ruleIndex: ruleIndex) {
                modifiedPool.append((exercise, note))
            } else {
                blockedPool.append(exercise)
            }
        }

        for exercise in exercises {
            if exercise.isTherapeutic {
                rehabPool.append(exercise)
                continue
            }

            // GATE 1: biomechanical caps
            if caps.isBlocked(exercise) {
                keepOrBlock(exercise)
                continue
            }

            // GATE 2: movement pattern restriction
            if blockedPatterns.contains(exercise.movementPattern.lowercased()) {
                keepOrBlock(exercise)
                continue
            }

            // GATE 3: clinical contraindication rows for the person's injuries
            let rows = contraindications[exercise.id.uuidString.lowercased()] ?? []
            switch ruleIndex.verdict(for: rows) {
            case .block:
                blockedPool.append(exercise)
            case .modify:
                keepOrBlock(exercise)
            case .caution, .allowed:
                safePool.append(exercise)
            }
        }

        return ClassifiedPool(
            rehabExercises:    rehabPool,
            safeExercises:     safePool,
            modifiedExercises: modifiedPool,
            blockedExercises:  blockedPool
        )
    }
}
