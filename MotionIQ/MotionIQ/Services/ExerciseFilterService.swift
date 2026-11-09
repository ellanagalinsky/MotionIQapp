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
/// then ranks what remains by a safety/relevance score.
///
/// Contraindication rows are keyed by clinical injury ids ("INJ042"); the
/// `InjuryRuleIndex` resolves the person's injuries to those ids, and its
/// verdict decides what each row set means:
/// - severe → removed
/// - moderate → kept only with a catalog modification note, otherwise removed
///   (for a mild injury that is not a picked diagnosis it only ranks lower)
/// - mild → kept, ranked lower
struct ExerciseFilterService {

    func filterExercises(
        exercises: [Exercise],
        selectedMuscles: [MuscleGroup],
        selectedInjuries: [Injury],
        contraindications: [String: [ContraindicationRow]] = [:],
        injuryTolerance: InjuryTolerance = .none,
        ruleIndex: InjuryRuleIndex = .empty
    ) -> [Exercise] {
        filterWithSubstitutions(
            exercises: exercises,
            selectedMuscles: selectedMuscles,
            selectedInjuries: selectedInjuries,
            contraindications: contraindications,
            modifications: [],
            injuryTolerance: injuryTolerance,
            ruleIndex: ruleIndex
        ).exercises
    }

    /// Pipeline:
    /// 0. Pre-filter prioritisation by injury tolerance.
    /// 1. Muscle filter (selected muscles, or the injured area's muscles).
    /// 2. Clinical gates: joint load for the injured joint, then the
    ///    contraindication verdict with modification notes.
    /// 3. Re-sort by tolerance score.
    /// 4. Safety scoring and sort.
    func filterWithSubstitutions(
        exercises: [Exercise],
        selectedMuscles: [MuscleGroup],
        selectedInjuries: [Injury],
        contraindications: [String: [ContraindicationRow]] = [:],
        modifications: [ExerciseModification] = [],
        injuryTolerance: InjuryTolerance = .none,
        ruleIndex: InjuryRuleIndex = .empty
    ) -> FilterResult {

        let log = FilterDebugLog()
        log.header("ExerciseFilterService.filterWithSubstitutions")
        log.line("Total exercises loaded: \(exercises.count)")
        log.line("Selected injuries: \(selectedInjuries.map { "\($0.bodyPart.displayName) (\($0.severity.displayName))" })")
        log.line("Rule rows resolve to \(ruleIndex.allInjuryIDs.count) clinical injuries")

        // Step 0: injury-aware ordering before any filtering
        var result: [Exercise]
        if injuryTolerance.hasInjuries {
            result = exercises.sorted { a, b in
                injuryTolerance.preFilterScore(for: a) > injuryTolerance.preFilterScore(for: b)
            }
        } else {
            result = exercises
        }

        // Step 1: muscle-group filter. With injuries and no explicit muscles,
        // target the muscles around the injury so rehab work is included.
        let effectiveMuscles: [MuscleGroup]
        if selectedMuscles.isEmpty && !selectedInjuries.isEmpty {
            effectiveMuscles = Array(Set(selectedInjuries.flatMap(\.affectedMuscleGroups)))
        } else {
            effectiveMuscles = selectedMuscles
        }
        if !effectiveMuscles.isEmpty {
            let targetMuscles = Set(effectiveMuscles)
            result = result.filter { exercise in
                let primaryMatch = exercise.primaryMuscleGroups.contains { targetMuscles.contains($0) }
                let secondaryMatch = exercise.secondaryMuscleGroups.contains { targetMuscles.contains($0) }
                return primaryMatch || secondaryMatch || exercise.isTherapeutic
            }
        }
        log.line("After muscle filter: \(result.count)")

        // Step 2: clinical gates. Rehab, prehab and mobility rows are the
        // treatment for the injury and are never removed here.
        var removalReasons: [(exercise: Exercise, reason: String)] = []
        var cautioned: Set<UUID> = []
        var modified: [Substitution] = []
        let modService = ModificationService()

        if !selectedInjuries.isEmpty {
            var safe: [Exercise] = []
            for exercise in result {
                if exercise.isTherapeutic {
                    safe.append(exercise)
                    continue
                }
                if Self.jointBlocked(exercise, injuries: selectedInjuries) {
                    removalReasons.append((exercise, "joint load too high for the injured joint"))
                    continue
                }
                let rows = contraindications[exercise.id.uuidString.lowercased()] ?? []
                switch ruleIndex.verdict(for: rows) {
                case .allowed:
                    safe.append(exercise)
                case .caution:
                    cautioned.insert(exercise.id)
                    safe.append(exercise)
                case .modify(let reason):
                    if let note = modService.note(for: exercise, modifications: modifications, ruleIndex: ruleIndex) {
                        modified.append(Substitution(
                            exercise: exercise,
                            originalExerciseId: exercise.id,
                            originalExerciseName: exercise.name,
                            reason: note
                        ))
                        safe.append(exercise)
                    } else {
                        removalReasons.append((exercise, reason))
                    }
                case .block(let reason):
                    removalReasons.append((exercise, reason))
                }
            }
            result = safe
            log.line("Removed by clinical gates: \(removalReasons.count); kept with a modification: \(modified.count); ranked lower: \(cautioned.count)")
            for (i, entry) in removalReasons.prefix(10).enumerated() {
                log.line("  \(i + 1). \(entry.exercise.name) — \(entry.reason)")
            }
        }

        // Step 3: keep the tolerance ordering after the gates
        if injuryTolerance.hasInjuries {
            result.sort { a, b in
                injuryTolerance.preFilterScore(for: a) > injuryTolerance.preFilterScore(for: b)
            }
        }

        // Step 4: score and sort
        let targetMuscles = Set(selectedMuscles)
        let injuredMuscles = Set(selectedInjuries.flatMap(\.affectedMuscleGroups))
        let injuredRegions = Self.injuredRegionKeys(from: selectedInjuries)

        let scored = result.map { exercise in
            ScoredExercise(
                exercise: exercise,
                score: safetyScore(
                    for: exercise,
                    targetMuscles: targetMuscles,
                    injuredMuscles: injuredMuscles,
                    injuredRegions: injuredRegions,
                    isCautioned: cautioned.contains(exercise.id)
                )
            )
        }
        let sortedExercises = scored.sorted { $0.score > $1.score }.map(\.exercise)
        log.line("Final exercise count: \(sortedExercises.count)")
        log.footer()

        let modificationMap = Dictionary(modified.map { ($0.exercise.id, $0) }, uniquingKeysWith: { first, _ in first })
        return FilterResult(exercises: sortedExercises, substitutions: modificationMap)
    }

    // MARK: - Injured Region Mapping

    /// Maps the user's injuries to the region keys shared with the catalog
    /// (`Injuries.region_key`) and the rehab rows' `body_region` synonyms.
    static func injuredRegionKeys(from injuries: [Injury]) -> Set<String> {
        var keys = Set<String>()
        for injury in injuries {
            switch injury.bodyPart {
            case .cervicalSpineLeft, .cervicalSpineRight: keys.insert("neck")
            case .shoulderLeft, .shoulderRight:     keys.insert("shoulder")
            case .chest:                            keys.insert("chest")
            case .coreAbs:                          keys.insert("core")
            case .upperBack:                        keys.insert("upper_back")
            case .lowerBack:                        keys.insert("lower_back")
            case .upperArmLeft, .upperArmRight:     keys.insert("upper_arm")
            case .elbowLeft, .elbowRight:           keys.insert("elbow")
            case .forearmLeft, .forearmRight:        keys.insert("forearm")
            case .wristHandLeft, .wristHandRight:   keys.insert("wrist")
            case .hipLeft, .hipRight:               keys.insert("hip")
            case .upperLegLeft, .upperLegRight:     keys.insert("hamstring")
            case .kneeLeft, .kneeRight:             keys.insert("knee")
            case .lowerLegLeft, .lowerLegRight:     keys.insert("shin")
            case .ankleFootLeft, .ankleFootRight:   keys.insert("ankle")
            }
        }
        return keys
    }

    /// mild = 1, moderate = 2, severe = 3, unknown = 0.
    static func parseSeverity(_ raw: String?) -> Int {
        switch raw?.lowercased() {
        case "mild":     1
        case "moderate": 2
        case "severe":   3
        default:         0
        }
    }

    // MARK: - Safety Scoring

    /// | Condition                                            | Points |
    /// |------------------------------------------------------|--------|
    /// | Primary muscles match target muscles                 | +2     |
    /// | Secondary muscles match target muscles               | +1     |
    /// | Stable, low-impact movement (machine/seated/low)     | +2     |
    /// | Involves balance, instability, or injured region      | -2     |
    /// | High joint load (≥3) with injuries                   | -2     |
    /// | High stability demand (≥3) with injuries             | -1     |
    /// | Unilateral movement with injuries                    | -1     |
    /// | Rehab row written for the injured region             | +4     |
    /// | Mild contraindication for the person's injury        | -3     |
    private func safetyScore(
        for exercise: Exercise,
        targetMuscles: Set<MuscleGroup>,
        injuredMuscles: Set<MuscleGroup>,
        injuredRegions: Set<String>,
        isCautioned: Bool
    ) -> Int {
        var score = 0

        if !targetMuscles.isEmpty {
            if !Set(exercise.primaryMuscleGroups).intersection(targetMuscles).isEmpty { score += 2 }
            if !Set(exercise.secondaryMuscleGroups).intersection(targetMuscles).isEmpty { score += 1 }
        }

        if isStableMovement(exercise) { score += 2 }
        if involvesInstabilityOrInjuredRegion(exercise, injuredMuscles: injuredMuscles) { score -= 2 }

        if !injuredMuscles.isEmpty {
            let profile = MovementProfiles.profile(for: exercise.pattern)
            if profile.jointLoad >= 3 { score -= 2 }
            if profile.stabilityDemand >= 3 { score -= 1 }
            if profile.isUnilateral { score -= 1 }
        }

        if !injuredRegions.isEmpty,
           let focus = exercise.injuryPreventionFocus?.lowercased(),
           injuredRegions.contains(where: { focus.contains($0) }) {
            score += 4
        }

        if isCautioned { score -= 3 }

        return score
    }

    /// Machine or cable work, isometric holds, or low impact with low spinal load.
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

    /// Unilateral, explosive, high spinal load with a back injury, or loads
    /// an injured muscle group directly.
    private func involvesInstabilityOrInjuredRegion(
        _ exercise: Exercise,
        injuredMuscles: Set<MuscleGroup>
    ) -> Bool {
        let tagsLower = Set(exercise.movementTags.map { $0.lowercased() })
        if exercise.unilateral { return true }
        if !injuredMuscles.isEmpty, tagsLower.contains("explosive") || tagsLower.contains("power") {
            return true
        }
        if exercise.spinalLoad.lowercased() == "high" {
            let spinalMuscles: Set<MuscleGroup> = [.lowerBack, .upperBack, .core]
            if !injuredMuscles.intersection(spinalMuscles).isEmpty { return true }
        }
        if !injuredMuscles.isEmpty {
            let exerciseMuscles = Set(exercise.primaryMuscleGroups + exercise.secondaryMuscleGroups)
            if !exerciseMuscles.intersection(injuredMuscles).isEmpty { return true }
        }
        return false
    }

    // MARK: - Joint-Specific Hard Blocks (AnatomicalProfile-driven)

    /// True if the exercise mechanically over-loads a joint the user has
    /// injured, using `ExerciseAnatomyService` joint loads against
    /// severity-scaled compression and shear caps:
    ///   mild → block at compression ≥ 9 / shear ≥ 8 (only the heaviest
    ///          loading of that joint: a conventional deadlift for a sore back)
    ///   moderate → ≥ 7 / ≥ 6 (loaded squats for a knee, hinges and barbell
    ///          squats for a back; lunges and step-ups stay)
    ///   severe → ≥ 5 / ≥ 4 (anything that loads the joint in a meaningful way)
    /// Rehab, prehab and mobility exercises are exempt. The joint→body part
    /// mapping means a knee injury is judged on knee loads, not on the
    /// spinal compression of the same lift.
    static func jointBlocked(_ exercise: Exercise, injuries: [Injury]) -> Bool {
        if exercise.isTherapeutic { return false }
        guard !injuries.isEmpty else { return false }

        let profile = ExerciseAnatomyService.profile(for: exercise)
        for jointLoad in profile.loadedJoints {
            let injuredBodyParts = Set(jointLoad.joint.bodyParts)
            for injury in injuries where injuredBodyParts.contains(injury.bodyPart) {
                let compressionCap: Int
                let shearCap: Int
                switch injury.severity {
                case .mild:     compressionCap = 9; shearCap = 8
                case .moderate: compressionCap = 7; shearCap = 6
                case .severe:   compressionCap = 5; shearCap = 4
                }
                if jointLoad.compressionScore >= compressionCap { return true }
                if jointLoad.shearScore >= shearCap { return true }
            }
        }
        return false
    }
}

// MARK: - Filter Debug Logger

/// Lightweight debug logger for the filtering pipeline.
final class FilterDebugLog {
    private let prefix = "[FilterDebug]"

    func header(_ title: String) {
        print("\n\(prefix) ========================================")
        print("\(prefix) \(title)")
        print("\(prefix) ========================================")
    }

    func subheader(_ title: String) {
        print("\(prefix) --- \(title) ---")
    }

    func line(_ message: String) {
        print("\(prefix) \(message)")
    }

    func footer() {
        print("\(prefix) ========================================\n")
    }
}
