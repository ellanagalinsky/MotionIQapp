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
///
/// Contraindication severity logic:
/// - **severe** contraindication matching user injury → hard remove
/// - **moderate** contraindication matching user injury → hard remove
/// - **mild** contraindication matching user injury → kept but deprioritized via scoring penalty
struct ExerciseFilterService {

    /// Filters and ranks exercises based on selected muscle groups, injuries,
    /// and structured contraindication data.
    ///
    /// Pipeline:
    /// 0. **Pre-filter prioritization** — sort pool by injury-aware score (InjuryTolerance).
    /// 1. **Muscle filter** — keep exercises whose primary muscles match.
    /// 2. **Contraindication filter** — hard-remove exercises with moderate/severe
    ///    contraindications matching user injuries; mild contraindications pass through.
    /// 3. **Safety scoring** — rank remaining exercises by relevance, safety,
    ///    and contraindication severity.
    /// 4. **Sort** — return exercises ordered by score descending.
    ///
    /// - Parameters:
    ///   - exercises: The full exercise pool to filter.
    ///   - selectedMuscles: Muscle groups the user wants to target.
    ///   - selectedInjuries: The user's active injuries to guard against.
    ///   - contraindications: Structured contraindication rows keyed by exercise ID string.
    /// - Returns: Safe exercises sorted by relevance/safety score (best first).
    func filterExercises(
        exercises: [Exercise],
        selectedMuscles: [MuscleGroup],
        selectedInjuries: [Injury],
        contraindications: [String: [ContraindicationRow]] = [:],
        injuryTolerance: InjuryTolerance = .none
    ) -> [Exercise] {
        filterWithSubstitutions(
            exercises: exercises,
            selectedMuscles: selectedMuscles,
            selectedInjuries: selectedInjuries,
            contraindications: contraindications,
            modifications: [],
            injuryTolerance: injuryTolerance
        ).exercises
    }

    /// Filters exercises and substitutes contraindicated ones using modification rules.
    ///
    /// Extended pipeline:
    /// 0. **Pre-filter prioritization** — sort pool by injury-aware score (InjuryTolerance).
    /// 1. **Muscle filter** — keep exercises whose primary muscles match.
    /// 2. **Contraindication filter** — hard-remove exercises with moderate/severe
    ///    contraindications; track which were removed.
    /// 3. **Substitution** — for each removed exercise, find a safe alternative
    ///    via modification rules.
    /// 4. **Safety scoring** — rank safe + substituted exercises.
    /// 5. **Sort** — return exercises ordered by score descending.
    ///
    /// - Parameters:
    ///   - exercises: The full exercise pool to filter.
    ///   - selectedMuscles: Muscle groups the user wants to target.
    ///   - selectedInjuries: The user's active injuries to guard against.
    ///   - contraindications: Structured contraindication rows keyed by exercise ID string.
    ///   - modifications: Modification rules mapping base exercises to alternatives.
    ///   - injuryTolerance: Aggregated injury constraints for pre-filter prioritization.
    /// - Returns: A `FilterResult` with safe exercises and substitution metadata.
    func filterWithSubstitutions(
        exercises: [Exercise],
        selectedMuscles: [MuscleGroup],
        selectedInjuries: [Injury],
        contraindications: [String: [ContraindicationRow]] = [:],
        modifications: [ExerciseModification] = [],
        injuryTolerance: InjuryTolerance = .none
    ) -> FilterResult {

        let log = FilterDebugLog()
        log.header("ExerciseFilterService.filterWithSubstitutions")
        log.line("Total exercises loaded: \(exercises.count)")
        log.line("Selected muscles: \(selectedMuscles.map(\.displayName))")
        log.line("Selected injuries: \(selectedInjuries.map { "\($0.bodyPart.displayName) (\($0.severity.displayName))" })")
        log.line("Contraindication rows available: \(contraindications.count) exercises")
        log.line("Modification rules available: \(modifications.count)")

        // Step 0: Pre-filter injury-aware prioritization
        // Sort the entire pool by proactive injury score BEFORE any filtering.
        // This biases the candidate list toward safer movements so downstream
        // steps (muscle filter, contraindication filter, substitution) operate
        // on an already-prioritized pool.
        var result: [Exercise]
        if injuryTolerance.hasInjuries {
            result = exercises.sorted { a, b in
                injuryTolerance.preFilterScore(for: a) > injuryTolerance.preFilterScore(for: b)
            }
            log.line("Pre-filter scoring applied (injury tolerance active)")
        } else {
            result = exercises
            log.line("Pre-filter scoring skipped (no injuries)")
        }

        // Step 1: Muscle-group filter
        // When injuries exist but no muscles are selected, auto-target the
        // muscle groups surrounding each injury site. This ensures rehab
        // exercises for the injured area are included.
        let effectiveMuscles: [MuscleGroup]
        if selectedMuscles.isEmpty && !selectedInjuries.isEmpty {
            let injuryMuscles = Set(selectedInjuries.flatMap(\.affectedMuscleGroups))
            effectiveMuscles = Array(injuryMuscles)
            log.line("Auto-targeting injury-site muscles: \(effectiveMuscles.map(\.displayName))")
        } else {
            effectiveMuscles = selectedMuscles
        }

        let beforeMuscleFilter = result.count
        if !effectiveMuscles.isEmpty {
            let targetMuscles = Set(effectiveMuscles)
            result = result.filter { exercise in
                // Keep if primary OR secondary muscles match, or if it's a
                // rehab/prehab/mobility exercise (always potentially useful)
                let primaryMatch = exercise.primaryMuscleGroups.contains { targetMuscles.contains($0) }
                let secondaryMatch = exercise.secondaryMuscleGroups.contains { targetMuscles.contains($0) }
                let isRehabType = exercise.isRehab || exercise.isPrehab || exercise.pattern == .mobility
                return primaryMatch || secondaryMatch || isRehabType
            }
        }
        log.line("After muscle filter: \(result.count) (removed \(beforeMuscleFilter - result.count))")

        // Step 2: Severity-based contraindication filter — track removals
        // IMPORTANT: Rehab, prehab, and mobility exercises are NEVER removed.
        // They are specifically designed for injury recovery and rehabilitation.
        let injuredRegions = Self.injuredRegionKeys(from: selectedInjuries)
        var removedExercises: [Exercise] = []
        var removalReasons: [(exercise: Exercise, reason: String)] = []

        if !injuredRegions.isEmpty {
            log.line("Injured regions: \(injuredRegions.sorted())")
            var safe: [Exercise] = []
            for exercise in result {
                // Never remove rehab/prehab/mobility — they're designed for injury recovery
                if exercise.isRehab || exercise.isPrehab || exercise.pattern == .mobility || exercise.pattern == .rehab {
                    safe.append(exercise)
                    continue
                }

                // Joint-specific hard block from AnatomicalProfile
                if Self.jointBlocked(exercise, injuries: selectedInjuries) {
                    removedExercises.append(exercise)
                    removalReasons.append((exercise, "joint load too high for injured joint"))
                    continue
                }

                let rows = contraindications[exercise.id.uuidString.lowercased()] ?? []
                let blockingRow = rows.first { row in
                    let severity = Self.parseSeverity(row.minSeverity)
                    // Match by injuryId or reason text containing the injury region
                    let matchesInjury = injuredRegions.contains(row.injuryId.lowercased())
                    let reasonMatch = row.reason.map { reason in
                        injuredRegions.contains { reason.lowercased().contains($0) }
                    } ?? false
                    return (matchesInjury || reasonMatch) && severity >= 2
                }
                if let row = blockingRow {
                    removedExercises.append(exercise)
                    let sevLabel = row.minSeverity ?? "unknown"
                    let injuryLabel = row.injuryId
                    removalReasons.append((exercise, "\(sevLabel) \(injuryLabel) contraindication"))
                } else {
                    safe.append(exercise)
                }
            }
            result = safe
            log.line("Removed by contraindications: \(removedExercises.count)")
            log.line("Rehab/prehab/mobility preserved (exempt from removal)")
        } else {
            log.line("No injured regions — contraindication filter skipped")
        }

        // Log first 10 removed exercises with reasons
        if !removalReasons.isEmpty {
            log.subheader("Removed exercises (first 10)")
            for (i, entry) in removalReasons.prefix(10).enumerated() {
                log.line("  \(i + 1). \(entry.exercise.name) — \(entry.reason)")
            }
            if removalReasons.count > 10 {
                log.line("  ... and \(removalReasons.count - 10) more")
            }
        }

        // Step 3: Find substitutions for removed exercises
        let safeIDs = Set(result.map(\.id))
        let substitutions: [Substitution]

        if !removedExercises.isEmpty && !modifications.isEmpty {
            substitutions = ModificationService().findSubstitutions(
                for: removedExercises,
                modifications: modifications,
                allExercises: exercises,
                injuredRegions: injuredRegions,
                contraindications: contraindications,
                safeExerciseIDs: safeIDs
            )
            // Merge substituted exercises into the pool
            result += substitutions.map(\.exercise)
            log.line("Substitutions added: \(substitutions.count)")
            for sub in substitutions {
                log.line("  \(sub.originalExerciseName) -> \(sub.exercise.name) (\(sub.reason))")
            }
        } else {
            substitutions = []
            log.line("Substitutions: 0 (no removals or no modification rules)")
        }

        // Step 3.5: Re-sort by pre-filter score after substitution merge
        // Substituted exercises need to be ranked alongside originals using
        // the same injury-aware ordering, so the final pool reflects PT priorities.
        if injuryTolerance.hasInjuries {
            result.sort { a, b in
                injuryTolerance.preFilterScore(for: a) > injuryTolerance.preFilterScore(for: b)
            }
        }

        // Step 4: Score and sort
        let targetMuscles = Set(selectedMuscles)
        let injuredMuscles = Set(selectedInjuries.flatMap(\.affectedMuscleGroups))

        let scored = result.map { exercise in
            let contraRows = contraindications[exercise.id.uuidString.lowercased()] ?? []
            return ScoredExercise(
                exercise: exercise,
                score: safetyScore(
                    for: exercise,
                    targetMuscles: targetMuscles,
                    injuredMuscles: injuredMuscles,
                    injuredRegions: injuredRegions,
                    contraRows: contraRows
                )
            )
        }

        let sortedExercises = scored.sorted { $0.score > $1.score }.map(\.exercise)

        log.line("Final exercise count: \(sortedExercises.count)")
        log.subheader("Top 5 exercises by safety score")
        for entry in scored.sorted(by: { $0.score > $1.score }).prefix(5) {
            log.line("  \(entry.exercise.name) (score: \(entry.score))")
        }
        log.footer()

        // Build substitution lookup
        let substitutionMap = Dictionary(substitutions.map { ($0.exercise.id, $0) }, uniquingKeysWith: { first, _ in first })

        return FilterResult(
            exercises: sortedExercises,
            substitutions: substitutionMap
        )
    }

    // MARK: - Injured Region Mapping

    /// Maps the user's injuries to the body-part keys used in the
    /// `exercise_contraindications` table (e.g. "shoulder", "knee", "lower_back").
    ///
    /// The DB uses generic region strings while the app uses side-specific
    /// BodyPart enums. This bridges the two.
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

    /// Converts a severity string from the DB to a numeric level:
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

    /// Computes a safety/relevance score for a single exercise.
    ///
    /// Scoring rules (based on PT and strength training principles):
    ///
    /// | Condition                                            | Points |
    /// |------------------------------------------------------|--------|
    /// | Primary muscles match target muscles                 | +2     |
    /// | Secondary muscles match target muscles               | +1     |
    /// | Stable, low-impact movement (machine/seated/low)     | +2     |
    /// | Involves balance, instability, or injured region      | -2     |
    /// | High joint load (≥3) with injuries                   | -2     |
    /// | High stability demand (≥3) with injuries             | -1     |
    /// | Unilateral movement with injuries                    | -1     |
    /// | Mild contraindication matching injured region         | -3     |
    private func safetyScore(
        for exercise: Exercise,
        targetMuscles: Set<MuscleGroup>,
        injuredMuscles: Set<MuscleGroup>,
        injuredRegions: Set<String>,
        contraRows: [ContraindicationRow]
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
        if isStableMovement(exercise) {
            score += 2
        }

        // -2: involves balance, instability, or loads through injured region
        if involvesInstabilityOrInjuredRegion(exercise, injuredMuscles: injuredMuscles) {
            score -= 2
        }

        // Movement profile penalties — only applied when injuries exist
        if !injuredMuscles.isEmpty {
            let profile = MovementProfiles.profile(for: exercise.pattern)

            // High joint load (≥3) is risky with injuries
            if profile.jointLoad >= 3 {
                score -= 2
            }

            // High stability demand (≥3) is risky with injuries
            if profile.stabilityDemand >= 3 {
                score -= 1
            }

            // Unilateral movement with any injury
            if profile.isUnilateral {
                score -= 1
            }
        }

        // +4: rehab exercise whose injuryPreventionFocus matches the injured region
        // (e.g. focus="knee" and user has a knee injury → this exercise was designed for them)
        if !injuredRegions.isEmpty,
           let focus = exercise.injuryPreventionFocus?.lowercased(),
           injuredRegions.contains(where: { focus.contains($0) }) {
            score += 4
        }

        // Contraindication severity penalty — mild contras that match
        // injured regions weren't hard-removed but should be deprioritized
        if !injuredRegions.isEmpty {
            let hasMildContra = contraRows.contains { row in
                let severity = Self.parseSeverity(row.minSeverity)
                let matchesInjury = injuredRegions.contains(row.injuryId.lowercased())
                let reasonMatch = row.reason.map { reason in
                    injuredRegions.contains { reason.lowercased().contains($0) }
                } ?? false
                return (matchesInjury || reasonMatch) && severity == 1
            }
            if hasMildContra {
                score -= 3
            }
        }

        return score
    }

    // MARK: - Debug: Safety Score Breakdown

    /// Logs a detailed safety score breakdown for a single exercise.
    /// Call this for individual exercise debugging.
    func debugScoreBreakdown(
        for exercise: Exercise,
        targetMuscles: Set<MuscleGroup>,
        injuredMuscles: Set<MuscleGroup>,
        injuredRegions: Set<String>,
        contraRows: [ContraindicationRow]
    ) {
        let log = FilterDebugLog()
        log.subheader("Score breakdown: \(exercise.name)")

        var score = 0
        let primaryMatch = Set(exercise.primaryMuscleGroups).intersection(targetMuscles)
        if !primaryMatch.isEmpty { score += 2; log.line("  +2 primary muscle match") }

        let secondaryMatch = Set(exercise.secondaryMuscleGroups).intersection(targetMuscles)
        if !secondaryMatch.isEmpty { score += 1; log.line("  +1 secondary muscle match") }

        if isStableMovement(exercise) { score += 2; log.line("  +2 stable movement") }
        if involvesInstabilityOrInjuredRegion(exercise, injuredMuscles: injuredMuscles) {
            score -= 2; log.line("  -2 instability/injured region")
        }

        if !injuredMuscles.isEmpty {
            let profile = MovementProfiles.profile(for: exercise.pattern)
            if profile.jointLoad >= 3 { score -= 2; log.line("  -2 high joint load (\(profile.jointLoad))") }
            if profile.stabilityDemand >= 3 { score -= 1; log.line("  -1 high stability demand (\(profile.stabilityDemand))") }
            if profile.isUnilateral { score -= 1; log.line("  -1 unilateral movement") }
        }

        if !injuredRegions.isEmpty {
            let hasMildContra = contraRows.contains { row in
                let severity = Self.parseSeverity(row.minSeverity)
                let matchesInjury = injuredRegions.contains(row.injuryId.lowercased())
                let reasonMatch = row.reason.map { reason in
                    injuredRegions.contains { reason.lowercased().contains($0) }
                } ?? false
                return (matchesInjury || reasonMatch) && severity == 1
            }
            if hasMildContra { score -= 3; log.line("  -3 mild contraindication match") }
        }

        log.line("  = \(score) total")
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

    // MARK: - Joint-Specific Hard Blocks (AnatomicalProfile-driven)

    /// Returns true if the exercise mechanically over-loads a joint that
    /// the user has injured. Uses `ExerciseAnatomyService` to look up the
    /// joint loads for this exercise, then matches them against the
    /// `Joint.bodyParts` of each injury.
    ///
    /// Per-joint compression thresholds (severity-scaled):
    ///   - mild     → block if compressionScore ≥ 8
    ///   - moderate → block if compressionScore ≥ 6
    ///   - severe   → block if compressionScore ≥ 4
    ///
    /// Shear thresholds are 1 lower than compression on the same scale.
    /// Rehab/prehab/mobility exercises are exempt.
    static func jointBlocked(
        _ exercise: Exercise,
        injuries: [Injury]
    ) -> Bool {
        if exercise.isRehab || exercise.isPrehab
            || exercise.pattern == .rehab || exercise.pattern == .mobility {
            return false
        }
        guard !injuries.isEmpty else { return false }

        let profile = ExerciseAnatomyService.profile(for: exercise)
        for jointLoad in profile.loadedJoints {
            let injuredBodyParts = Set(jointLoad.joint.bodyParts)
            for injury in injuries where injuredBodyParts.contains(injury.bodyPart) {
                let compressionCap: Int
                let shearCap: Int
                switch injury.severity {
                case .mild:     compressionCap = 8; shearCap = 7
                case .moderate: compressionCap = 6; shearCap = 5
                case .severe:   compressionCap = 4; shearCap = 3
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
/// Prints structured output to the console for diagnosing filter behavior.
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
