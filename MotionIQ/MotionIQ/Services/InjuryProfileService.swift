import Foundation

// MARK: - Region Tolerance

/// Tolerance constraints for a single injured body region (e.g. "knee", "shoulder").
///
/// Each region independently tracks how much joint load and stability demand
/// the user can tolerate, plus which movement patterns are restricted or preferred
/// for that specific region. This allows a knee injury and a shoulder injury
/// to apply different constraints rather than collapsing into a single global limit.
struct RegionTolerance {

    /// Region key matching the contraindications DB (e.g. "knee", "shoulder", "lower_back").
    let region: String

    /// Maximum tolerable joint load for this region (1-3).
    let maxJointLoad: Int

    /// Maximum tolerable stability demand for this region (1-3).
    let maxStabilityDemand: Int

    /// The worst severity among injuries in this region.
    /// Used to scale pattern restriction penalties (mild=-2, moderate=-3, severe=-5).
    let worstSeverity: Severity

    /// Movement patterns that directly load this injured region.
    let restrictedPatterns: Set<MovementPattern>

    /// Movement patterns that are safe for this region's tolerance level.
    let preferredPatterns: Set<MovementPattern>

    // MARK: - Biomechanical Caps (0-10 scale)
    //
    // Per-region maximum biomechanical loads tolerable. Computed from
    // injury severity using clinical thresholds. Used by
    // InjuryTolerance.isHardBlocked() and preFilterScore() to filter
    // exercises by their actual biomechanical stress profile, not just
    // muscle overlap or injury tags.
    //
    // References:
    // - McGill (2010) for spinal loading thresholds
    // - Wilk et al. (JOSPT 2009) for shoulder progressions
    // - Logerstedt et al. (JOSPT 2012) for knee post-injury loading

    let maxCervicalLoad: Int
    let maxLumbarLoad: Int
    let maxAxialCompression: Int
    let maxShoulderLoad: Int
    let maxImpactLoad: Int
    let maxBalanceComplexity: Int
}

// MARK: - Injury Tolerance

/// Aggregated injury constraints derived from the user's active injuries.
///
/// Supports both region-specific and global tolerance:
/// - **Region-specific**: Each injured region (knee, shoulder, etc.) has its own
///   tolerance thresholds and pattern restrictions. An exercise is scored against
///   the regions it actually loads, not a single global limit.
/// - **Global fallback**: Aggregated worst-case values for code paths that don't
///   need region granularity (e.g. `hasInjuries` check).
///
/// Physical therapy principles:
/// - Scoring is continuous, not binary -- an exercise 1 point over tolerance
///   is penalized less than one 2 points over.
/// - Multiple injuries compound per their own region only: a mild knee injury
///   doesn't tighten shoulder tolerance.
/// - Rehab/mobility/core patterns are almost always safe and get bonuses globally.
struct InjuryTolerance {

    /// Per-region tolerance keyed by region string (e.g. "knee", "shoulder", "lower_back").
    let regionTolerances: [String: RegionTolerance]

    /// Global restricted patterns (union across all regions).
    let restrictedPatterns: Set<MovementPattern>

    /// Global preferred patterns (safe across all regions).
    let preferredPatterns: Set<MovementPattern>

    /// Global maximum tolerable joint load (minimum across all regions).
    let maxJointLoad: Int

    /// Global maximum tolerable stability demand (minimum across all regions).
    let maxStabilityDemand: Int

    /// True if any injuries are present.
    var hasInjuries: Bool { !regionTolerances.isEmpty }

    /// An empty tolerance (no injuries). Pre-filter scoring returns 0 for all exercises.
    static let none = InjuryTolerance(
        regionTolerances: [:],
        restrictedPatterns: [],
        preferredPatterns: [],
        maxJointLoad: 3,
        maxStabilityDemand: 3
    )

    // MARK: - Hard-Block Filter (biomechanical caps)

    /// Returns true if the exercise's biomechanical stress profile exceeds
    /// the tolerance cap of any injured region. Used by the workout
    /// generator to remove exercises BEFORE muscle-overlap and trait checks.
    ///
    /// This catches indirect loading patterns that previous filters missed:
    /// overhead pressing loads the cervical spine even though `.neck`/`.traps`
    /// aren't listed as primary muscles. A cervical injury caps cervical
    /// load at, e.g., 4 — overhead pressing scores 9 — exercise blocked.
    ///
    /// Rehab/prehab/mobility exercises are exempted (designed for recovery).
    /// Exercises with all-zero biomechanical scores (mock/supplemental
    /// without DB-derived data) skip the check rather than being incorrectly
    /// allowed or blocked.
    func isHardBlocked(for exercise: Exercise) -> Bool {
        guard hasInjuries else { return false }
        if exercise.isRehab || exercise.isPrehab
            || exercise.pattern == .rehab || exercise.pattern == .mobility { return false }

        // Skip if exercise lacks biomechanical scores entirely.
        let bioSum = exercise.cervicalLoad + exercise.lumbarLoad + exercise.axialCompression
            + exercise.shoulderLoad + exercise.impactLoad + exercise.balanceComplexity
        guard bioSum > 0 else { return false }

        for tol in regionTolerances.values {
            if exercise.cervicalLoad      > tol.maxCervicalLoad      { return true }
            if exercise.lumbarLoad        > tol.maxLumbarLoad        { return true }
            if exercise.axialCompression  > tol.maxAxialCompression  { return true }
            if exercise.shoulderLoad      > tol.maxShoulderLoad      { return true }
            if exercise.impactLoad        > tol.maxImpactLoad        { return true }
            if exercise.balanceComplexity > tol.maxBalanceComplexity { return true }
        }
        return false
    }

    // MARK: - Pre-Filter Scoring

    /// Computes a proactive injury-awareness score for an exercise using
    /// continuous, region-specific scoring with worst-region aggregation.
    ///
    /// This runs BEFORE contraindication filtering. It does NOT remove exercises --
    /// it biases the pool ordering toward safer movements.
    ///
    /// Scoring principles:
    /// - **Worst-region aggregation**: For multi-joint exercises touching several
    ///   injured regions, take the WORST penalty per dimension (not the sum).
    ///   Prevents over-penalizing compound movements.
    /// - **Diminishing headroom**: Bonuses for being within tolerance cap at +2.
    ///   Prevents ultra-light exercises from dominating the pool.
    /// - **Severity-scaled pattern penalties**: Restricted patterns are penalized
    ///   proportionally to the region's injury severity (mild=-2, moderate=-3, severe=-5).
    /// - **Score clamping**: Final score clamped to [-10, +10].
    func preFilterScore(for exercise: Exercise) -> Int {
        guard hasInjuries else { return 0 }

        var score = 0
        let profile = MovementProfiles.profile(for: exercise.pattern)
        let exerciseMuscles = Set(exercise.primaryMuscleGroups + exercise.secondaryMuscleGroups)

        // Global pattern bonus -- guide toward safe movement categories
        if preferredPatterns.contains(exercise.pattern) {
            score += 3
        }

        // Region-specific scoring -- collect per-region results, blend worst + best
        var worstPatternPenalty = 0
        var worstLoadScore = 0
        var bestLoadScore = 0
        var worstStabilityScore = 0
        var bestStabilityScore = 0
        var regionHits = 0

        for (_, regionTol) in regionTolerances {
            let regionMuscles = Set(regionMusclesFor(regionTol.region))
            guard !exerciseMuscles.isDisjoint(with: regionMuscles) else { continue }
            regionHits += 1

            // Severity-aware restricted pattern penalty
            if regionTol.restrictedPatterns.contains(exercise.pattern) {
                let penalty = Self.patternPenalty(for: regionTol.worstSeverity)
                worstPatternPenalty = min(worstPatternPenalty, penalty)
            }

            // Continuous joint load scoring
            let loadDelta = profile.jointLoad - regionTol.maxJointLoad
            var loadResult = 0
            if loadDelta > 0 {
                loadResult = -(loadDelta * 2)  // penalty scales with overshoot
            } else {
                loadResult = min(-loadDelta, 2)  // diminishing returns on headroom
            }
            worstLoadScore = min(worstLoadScore, loadResult)
            bestLoadScore = max(bestLoadScore, loadResult)

            // Continuous stability demand scoring
            let stabilityDelta = profile.stabilityDemand - regionTol.maxStabilityDemand
            var stabilityResult = 0
            if stabilityDelta > 0 {
                stabilityResult = -(stabilityDelta * 2)
            } else {
                stabilityResult = min(-stabilityDelta, 2)
            }
            worstStabilityScore = min(worstStabilityScore, stabilityResult)
            bestStabilityScore = max(bestStabilityScore, stabilityResult)
        }

        if regionHits > 0 {
            // Blend worst + half-best per dimension; cap pattern penalty at -4
            score += worstLoadScore + (bestLoadScore / 2)
            score += worstStabilityScore + (bestStabilityScore / 2)
            score += max(worstPatternPenalty, -4)
        } else {
            // No region overlap -- use global fallback
            if restrictedPatterns.contains(exercise.pattern) {
                score -= 3
            }

            let loadDelta = profile.jointLoad - maxJointLoad
            if loadDelta > 0 {
                score -= loadDelta * 2
            } else {
                score += min(-loadDelta, 2)
            }

            let stabilityDelta = profile.stabilityDemand - maxStabilityDemand
            if stabilityDelta > 0 {
                score -= stabilityDelta * 2
            } else {
                score += min(-stabilityDelta, 2)
            }
        }

        // Unilateral movements add instability risk with any injury
        if profile.isUnilateral {
            score -= 1
        }

        // Biomechanical cap proximity penalty -- exercises approaching the
        // hard-block threshold get progressively downranked even if they
        // pass. Worst overshoot across all regions wins (smallest score).
        var worstBioPenalty = 0
        for tol in regionTolerances.values {
            let overshoots = [
                exercise.cervicalLoad      - tol.maxCervicalLoad,
                exercise.lumbarLoad        - tol.maxLumbarLoad,
                exercise.axialCompression  - tol.maxAxialCompression,
                exercise.shoulderLoad      - tol.maxShoulderLoad,
                exercise.impactLoad        - tol.maxImpactLoad,
                exercise.balanceComplexity - tol.maxBalanceComplexity
            ]
            // Within 1 of cap = -1; within 2 = no penalty. Over the cap is
            // hard-blocked elsewhere so we don't double-penalize.
            for overshoot in overshoots where overshoot >= -1 && overshoot <= 0 {
                worstBioPenalty = min(worstBioPenalty, overshoot - 1)
            }
        }
        score += worstBioPenalty

        // Clamp to [-10, +10] to prevent extreme values from dominating sort
        return max(-10, min(10, score))
    }

    /// Maps severity to a pattern restriction penalty.
    /// More severe injuries warrant stronger steering away from restricted patterns.
    private static func patternPenalty(for severity: Severity) -> Int {
        switch severity {
        case .mild:     -2
        case .moderate: -3
        case .severe:   -5
        }
    }

    // MARK: - Region Muscle Mapping

    /// Maps a region key to the muscle groups it encompasses.
    /// Uses the same region keys as `ExerciseFilterService.injuredRegionKeys`.
    private func regionMusclesFor(_ region: String) -> [MuscleGroup] {
        switch region {
        case "neck":        [.traps]
        case "shoulder":    [.shoulders, .rotatorCuff]
        case "chest":       [.chest]
        case "core":        [.core, .obliques]
        case "upper_back":  [.upperBack, .rhomboids, .lats]
        case "lower_back":  [.lowerBack]
        case "upper_arm":   [.biceps, .triceps]
        case "elbow":       [.biceps, .triceps, .forearms]
        case "forearm":     [.forearms]
        case "wrist":       [.forearms]
        case "hip":         [.glutes, .hipFlexors]
        case "hamstring":   [.hamstrings, .quadriceps]
        case "knee":        [.quadriceps, .hamstrings]
        case "shin":        [.calves]
        case "ankle":       [.calves]
        default:            []
        }
    }
}

// MARK: - Injury Tolerance Builder

/// Builds an `InjuryTolerance` from the user's active injuries.
///
/// Aggregation rules:
/// - Groups injuries by body region (using the same mapping as ExerciseFilterService)
/// - Per region: most severe injury sets that region's tolerance
/// - Restricted patterns: union per region from that region's injuries only
/// - Preferred patterns: globally safe patterns not restricted by any region
/// - Global fallback: minimum tolerance across all regions
enum InjuryToleranceBuilder {

    /// Builds an injury tolerance from a list of injuries.
    ///
    /// When `catalog` is provided, per-diagnosis `load_tolerance` from Supabase
    /// overrides the severity-derived defaults. Falls back to severity alone when
    /// no matching catalog row exists.
    ///
    /// When injuries is empty, returns `InjuryTolerance.none`.
    static func build(from injuries: [Injury], catalog: [SupabaseInjury] = []) -> InjuryTolerance {
        guard !injuries.isEmpty else { return .none }

        // Group injuries by region key
        let injuriesByRegion = Dictionary(grouping: injuries) { regionKey(for: $0.bodyPart) }

        // Build per-region tolerances
        var regionTolerances: [String: RegionTolerance] = [:]

        for (region, regionInjuries) in injuriesByRegion {
            // Most severe injury in this region sets the tolerance.
            // If Supabase has a clinical load_tolerance for this region's injuries,
            // use it directly (1=low, 2=moderate, 3=full) instead of deriving from severity.
            let maxJointLoad: Int
            let maxStability: Int
            if !catalog.isEmpty {
                // The region key is already this loop's bucket — match
                // catalog rows on bodyRegion equality directly (the
                // nested `regionInjuries.contains` here was a no-op:
                // the closure body referenced only `row` and `region`,
                // never the iterated injury).
                let catalogMatches = catalog.filter { row in
                    row.bodyRegion?.lowercased() == region.lowercased()
                }
                let catalogLoad = catalogMatches.compactMap(\.loadTolerance).min()
                let catalogStability = catalogMatches.compactMap(\.stabilityTolerance).min()
                maxJointLoad = catalogLoad ?? regionInjuries.map { toleranceForSeverity($0.severity) }.min() ?? 3
                maxStability = catalogStability ?? regionInjuries.map { toleranceForSeverity($0.severity) }.min() ?? 3
            } else {
                maxJointLoad = regionInjuries.map { toleranceForSeverity($0.severity) }.min() ?? 3
                maxStability = regionInjuries.map { toleranceForSeverity($0.severity) }.min() ?? 3
            }

            // Track worst severity for scaling pattern penalties
            let worstSeverity = regionInjuries.map(\.severity).max(by: { severityRank($0) < severityRank($1) }) ?? .mild

            // Restricted patterns: derived from local injury rules, enriched
            // with pipe-delimited `restricted_movements` from the Supabase catalog
            // (e.g. "hinge|rotation" → [.hinge, .rotation]).
            var restricted = Set(regionInjuries.flatMap(\.restrictedPatterns))
            if !catalog.isEmpty {
                // Same fix as above — match catalog rows on bodyRegion
                // equality, not via a no-op contains over regionInjuries.
                let catalogMatches = catalog.filter { row in
                    row.bodyRegion?.lowercased() == region.lowercased()
                }
                for row in catalogMatches {
                    let dbPatterns = (row.restrictedMovements ?? "")
                        .split(separator: "|")
                        .map { MovementPattern.from(String($0).trimmingCharacters(in: .whitespaces)) }
                    restricted.formUnion(dbPatterns)
                }
            }

            // Preferred patterns for this region: not restricted, within this region's tolerance
            let preferred = Set(MovementPattern.allCases.filter { pattern in
                guard !restricted.contains(pattern) else { return false }
                let profile = MovementProfiles.profile(for: pattern)
                return profile.jointLoad <= maxJointLoad && profile.stabilityDemand <= maxStability
            })

            // Per-region biomechanical caps based on the worst severity
            // in this region. Cervical injuries cap cervical load aggressively,
            // shoulder injuries cap shoulder load, etc. Other dimensions
            // get conservative defaults so a knee injury doesn't accidentally
            // pass overhead pressing.
            let caps = biomechanicalCaps(for: region, severity: worstSeverity)

            regionTolerances[region] = RegionTolerance(
                region: region,
                maxJointLoad: maxJointLoad,
                maxStabilityDemand: maxStability,
                worstSeverity: worstSeverity,
                restrictedPatterns: restricted,
                preferredPatterns: preferred,
                maxCervicalLoad: caps.cervical,
                maxLumbarLoad: caps.lumbar,
                maxAxialCompression: caps.axial,
                maxShoulderLoad: caps.shoulder,
                maxImpactLoad: caps.impact,
                maxBalanceComplexity: caps.balance
            )
        }

        // Global aggregates for backward compatibility and fallback
        let allRestricted = Set(regionTolerances.values.flatMap(\.restrictedPatterns))
        let globalMaxJointLoad = regionTolerances.values.map(\.maxJointLoad).min() ?? 3
        let globalMaxStability = regionTolerances.values.map(\.maxStabilityDemand).min() ?? 3

        let globalPreferred = Set(MovementPattern.allCases.filter { pattern in
            guard !allRestricted.contains(pattern) else { return false }
            let profile = MovementProfiles.profile(for: pattern)
            return profile.jointLoad <= globalMaxJointLoad && profile.stabilityDemand <= globalMaxStability
        })

        return InjuryTolerance(
            regionTolerances: regionTolerances,
            restrictedPatterns: allRestricted,
            preferredPatterns: globalPreferred,
            maxJointLoad: globalMaxJointLoad,
            maxStabilityDemand: globalMaxStability
        )
    }

    /// Maps injury severity to a maximum tolerable load/demand level.
    ///
    /// - Mild: up to 3 (full range, only the riskiest exercises penalized)
    /// - Moderate: up to 2 (avoid high-load/high-stability patterns)
    /// - Severe: up to 1 (only the most controlled, low-load movements)
    private static func toleranceForSeverity(_ severity: Severity) -> Int {
        switch severity {
        case .mild:     3
        case .moderate: 2
        case .severe:   1
        }
    }

    /// Numeric rank for severity comparison (higher = worse).
    private static func severityRank(_ severity: Severity) -> Int {
        switch severity {
        case .mild:     1
        case .moderate: 2
        case .severe:   3
        }
    }

    // MARK: - Region Biomechanical Tolerance Table

    /// Per-region 0-10 biomechanical caps, scaled by injury severity.
    ///
    /// Caps represent the MAXIMUM tolerable load on each dimension. Any
    /// exercise scoring higher on the relevant dimension is hard-blocked.
    /// Unspecified dimensions get permissive defaults (8-9) so unrelated
    /// loads aren't accidentally over-restricted.
    ///
    /// Clinical thresholds informed by:
    /// - Cervical: BJSM disc-pathology load guidelines; conservative
    ///   for any cervical involvement due to disc/nerve risk
    /// - Lumbar: McGill (2010) — disc injuries cap shear/compression
    ///   aggressively in acute and sub-acute phases
    /// - Shoulder: Wilk progressions limit overhead/full-ROM until
    ///   pain-free, scapular control established
    /// - Knee: Logerstedt — impact and high stability demand are
    ///   primary risk factors post-injury
    /// - Hip: similar to knee with added concern for axial compression
    static func biomechanicalCaps(for region: String, severity: Severity)
        -> (cervical: Int, lumbar: Int, axial: Int,
            shoulder: Int, impact: Int, balance: Int) {

        // Severity scalar: mild = 0, moderate = -2, severe = -4
        // Applied to the region's specific dimension caps.
        let s: Int
        switch severity {
        case .mild:     s = 0
        case .moderate: s = -2
        case .severe:   s = -4
        }

        // Helper: clamp to [0, 10]
        func cap(_ base: Int) -> Int { max(0, min(10, base + s)) }

        switch region {
        case "neck":
            // Cervical spine: tight caps on cervical load, axial compression,
            // overhead shoulder work. Lumbar/impact less critical.
            // Kept in step with BodyRegionImpactMap.biomechanicalCaps("neck"):
            // glenohumeral stress and balance are not cervical loads, so they
            // stay open; direct cervical load, axial compression and impact
            // are what provoke a radiculopathy.
            switch severity {
            case .severe:   return (cervical: 3, lumbar: 10, axial: 4, shoulder: 6,  impact: 4, balance: 10)
            case .moderate: return (cervical: 4, lumbar: 10, axial: 5, shoulder: 8,  impact: 6, balance: 10)
            case .mild:     return (cervical: 6, lumbar: 10, axial: 7, shoulder: 10, impact: 8, balance: 10)
            }

        case "lower_back":
            // Lumbar: cap lumbar load, axial compression, balance complexity
            // (anti-extension demand). McGill's guidance favors machine
            // and supine-loaded work during recovery.
            return (cervical: cap(8), lumbar: cap(4), axial: cap(5),
                    shoulder: cap(8), impact: cap(6), balance: cap(7))

        case "upper_back":
            // Upper back: similar to lumbar but cervical load also matters
            // (traps, rhomboids cross both regions).
            return (cervical: cap(6), lumbar: cap(7), axial: cap(6),
                    shoulder: cap(7), impact: cap(7), balance: cap(8))

        case "shoulder":
            // Shoulder: aggressive cap on shoulder load and cervical load
            // (overhead movements load both). Wilk progressions: pain-free
            // sub-90° → progressive overhead reintroduction.
            return (cervical: cap(5), lumbar: cap(8), axial: cap(7),
                    shoulder: cap(4), impact: cap(7), balance: cap(8))

        case "chest":
            // Chest: bench-press and overhead pressing risk for pec/sternum.
            return (cervical: cap(6), lumbar: cap(8), axial: cap(7),
                    shoulder: cap(5), impact: cap(7), balance: cap(8))

        case "hip":
            // Hip: axial compression and impact under load both load the
            // hip joint. Balance demand (single-leg) magnifies risk.
            return (cervical: cap(8), lumbar: cap(6), axial: cap(5),
                    shoulder: cap(8), impact: cap(4), balance: cap(5))

        case "knee":
            // Knee: impact and balance complexity (single-leg) are primary
            // risk factors. Logerstedt et al. — cap until quad strength
            // symmetry ≥85%.
            return (cervical: cap(8), lumbar: cap(7), axial: cap(6),
                    shoulder: cap(8), impact: cap(3), balance: cap(4))

        case "ankle", "shin":
            // Ankle/shin: impact is the dominant risk factor.
            return (cervical: cap(9), lumbar: cap(8), axial: cap(7),
                    shoulder: cap(9), impact: cap(3), balance: cap(5))

        case "hamstring":
            // Hamstring: high-velocity eccentric is the classic trigger.
            // Cap impact and balance complexity.
            return (cervical: cap(8), lumbar: cap(7), axial: cap(7),
                    shoulder: cap(8), impact: cap(5), balance: cap(6))

        case "elbow", "wrist", "forearm":
            // Distal upper extremity: shoulder load proxy (hanging,
            // overhead pulling) plus grip-demanding work.
            return (cervical: cap(8), lumbar: cap(8), axial: cap(8),
                    shoulder: cap(6), impact: cap(7), balance: cap(8))

        case "upper_arm":
            return (cervical: cap(8), lumbar: cap(8), axial: cap(8),
                    shoulder: cap(6), impact: cap(8), balance: cap(8))

        case "core":
            // Core: axial loading and lumbar load both stress the abdominal
            // wall and obliques in recovery.
            return (cervical: cap(8), lumbar: cap(5), axial: cap(5),
                    shoulder: cap(8), impact: cap(6), balance: cap(7))

        default:
            // Permissive defaults — unknown region shouldn't over-restrict.
            return (cervical: cap(8), lumbar: cap(8), axial: cap(8),
                    shoulder: cap(8), impact: cap(8), balance: cap(8))
        }
    }

    /// Maps a BodyPart to the region key used by the contraindications DB.
    /// Must stay in sync with ExerciseFilterService.injuredRegionKeys.
    private static func regionKey(for bodyPart: BodyPart) -> String {
        switch bodyPart {
        case .cervicalSpineLeft, .cervicalSpineRight: "neck"
        case .shoulderLeft, .shoulderRight:     "shoulder"
        case .chest:                            "chest"
        case .coreAbs:                          "core"
        case .upperBack:                        "upper_back"
        case .lowerBack:                        "lower_back"
        case .upperArmLeft, .upperArmRight:     "upper_arm"
        case .elbowLeft, .elbowRight:           "elbow"
        case .forearmLeft, .forearmRight:        "forearm"
        case .wristHandLeft, .wristHandRight:   "wrist"
        case .hipLeft, .hipRight:               "hip"
        case .upperLegLeft, .upperLegRight:     "hamstring"
        case .kneeLeft, .kneeRight:             "knee"
        case .lowerLegLeft, .lowerLegRight:     "shin"
        case .ankleFootLeft, .ankleFootRight:   "ankle"
        }
    }
}
