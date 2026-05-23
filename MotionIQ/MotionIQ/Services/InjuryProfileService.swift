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
    /// When injuries is empty, returns `InjuryTolerance.none`.
    static func build(from injuries: [Injury]) -> InjuryTolerance {
        guard !injuries.isEmpty else { return .none }

        // Group injuries by region key
        let injuriesByRegion = Dictionary(grouping: injuries) { regionKey(for: $0.bodyPart) }

        // Build per-region tolerances
        var regionTolerances: [String: RegionTolerance] = [:]

        for (region, regionInjuries) in injuriesByRegion {
            // Most severe injury in this region sets the tolerance
            let maxJointLoad = regionInjuries.map { toleranceForSeverity($0.severity) }.min() ?? 3
            let maxStability = regionInjuries.map { toleranceForSeverity($0.severity) }.min() ?? 3

            // Track worst severity for scaling pattern penalties
            let worstSeverity = regionInjuries.map(\.severity).max(by: { severityRank($0) < severityRank($1) }) ?? .mild

            // Restricted patterns: only from injuries in this specific region
            let restricted = Set(regionInjuries.flatMap(\.restrictedPatterns))

            // Preferred patterns for this region: not restricted, within this region's tolerance
            let preferred = Set(MovementPattern.allCases.filter { pattern in
                guard !restricted.contains(pattern) else { return false }
                let profile = MovementProfiles.profile(for: pattern)
                return profile.jointLoad <= maxJointLoad && profile.stabilityDemand <= maxStability
            })

            regionTolerances[region] = RegionTolerance(
                region: region,
                maxJointLoad: maxJointLoad,
                maxStabilityDemand: maxStability,
                worstSeverity: worstSeverity,
                restrictedPatterns: restricted,
                preferredPatterns: preferred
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
