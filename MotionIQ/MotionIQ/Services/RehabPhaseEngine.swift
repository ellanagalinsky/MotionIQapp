import Foundation

/// Clinical phase of an injury — drives what exercise traits are allowed.
/// Auto-advances based on pain + time-since-injury + cleared milestones.
enum RehabPhase: String, Codable, CaseIterable {
    case acute              // 0–2 weeks; pain > 6 OR fresh injury
    case subacute           // 2–6 weeks; pain 3–6
    case returnToFunction   // 6+ weeks; pain < 3
    case returnToSport      // pain < 1 + cleared milestones

    var displayName: String {
        switch self {
        case .acute:            "Acute"
        case .subacute:         "Subacute"
        case .returnToFunction: "Return to Function"
        case .returnToSport:    "Return to Sport"
        }
    }

    var description: String {
        switch self {
        case .acute:
            "Isometric & pain-free ROM only. No loaded movement."
        case .subacute:
            "Light resistance, stability ≤ 2, no impact."
        case .returnToFunction:
            "Progressive loading. Modifications still applied."
        case .returnToSport:
            "Full pool. Sport-specific movements reintroduced."
        }
    }

    /// Maximum joint_load_score allowed in this phase. Exercises above
    /// the cap are hard-blocked regardless of injury severity.
    var maxJointLoad: Int {
        switch self {
        case .acute:            1
        case .subacute:         2
        case .returnToFunction: 3
        case .returnToSport:    3
        }
    }

    /// Maximum stability_score allowed in this phase.
    var maxStabilityDemand: Int {
        switch self {
        case .acute:            1
        case .subacute:         2
        case .returnToFunction: 3
        case .returnToSport:    3
        }
    }

    /// Maximum 0–10 impact load allowed.
    var maxImpactLoad: Int {
        switch self {
        case .acute:            1
        case .subacute:         3
        case .returnToFunction: 6
        case .returnToSport:    10
        }
    }

    var icon: String {
        switch self {
        case .acute:            "exclamationmark.octagon.fill"
        case .subacute:         "exclamationmark.triangle.fill"
        case .returnToFunction: "arrow.up.right.circle.fill"
        case .returnToSport:    "checkmark.seal.fill"
        }
    }
}

/// Computes the current rehab phase per injury from pain history,
/// time-since-injury, and any user-cleared milestones. Also gates exercises
/// against the phase's biomechanical caps.
struct RehabPhaseEngine {

    // MARK: - Phase Determination

    /// Determines the rehab phase for a single injury using the rules from
    /// the spec:
    ///   - Acute:           pain > 6 OR injury < 2 weeks old
    ///   - Subacute:        pain 3–6 OR 2–6 weeks since onset
    ///   - Return to Func.: pain < 3 AND 6+ weeks since onset
    ///   - Return to Sport: pain < 1 AND all milestones cleared
    ///
    /// `userOverride` lets the user manually advance to a later phase
    /// against the engine's recommendation (with the warning surfaced
    /// in the UI).
    static func phase(
        for injury: Injury,
        recentPain: [Double] = [],
        milestonesCleared: Bool = false,
        userOverride: RehabPhase? = nil
    ) -> RehabPhase {
        // Injury's own phaseOverride takes precedence (set via check-in screen),
        // then the caller-supplied override, then the computed phase.
        if let override = injury.phaseOverride ?? userOverride { return override }

        let mostRecentPain = recentPain.last ?? severityFallbackPain(injury.severity)
        let weeksSinceOnset = weeksSinceOnset(of: injury)

        if mostRecentPain > 6 || weeksSinceOnset < 2 {
            return .acute
        }
        if mostRecentPain >= 3 || weeksSinceOnset < 6 {
            return .subacute
        }
        if mostRecentPain < 1 && milestonesCleared {
            return .returnToSport
        }
        return .returnToFunction
    }

    /// Convenience: the worst (earliest) phase across multiple injuries.
    /// If a user has both a healed knee (return to function) and a fresh
    /// shoulder (acute), the program must respect the acute constraints.
    static func worstPhase(
        across injuries: [Injury],
        painByInjury: [UUID: [Double]] = [:],
        milestonesByInjury: [UUID: Bool] = [:],
        userOverride: RehabPhase? = nil
    ) -> RehabPhase {
        guard !injuries.isEmpty else { return .returnToSport }
        let phases = injuries.map { injury in
            phase(
                for: injury,
                // The injury's own latest pain score when the caller has no
                // history to offer, so every screen and the planner agree
                recentPain: painByInjury[injury.id] ?? injury.painScore.map { [Double($0)] } ?? [],
                milestonesCleared: milestonesByInjury[injury.id] ?? false,
                userOverride: userOverride
            )
        }
        // The "worst" phase is the earliest one (acute > subacute > …)
        let order: [RehabPhase] = [.acute, .subacute, .returnToFunction, .returnToSport]
        return phases.min(by: {
            (order.firstIndex(of: $0) ?? 0) < (order.firstIndex(of: $1) ?? 0)
        }) ?? .returnToFunction
    }

    // MARK: - Gating

    /// Returns true if the exercise is allowed in this rehab phase.
    /// Caps joint_load_score, stability_score, and the 0–10 impact_load.
    /// Rehab/prehab/mobility exercises are always allowed regardless of phase.
    static func allows(_ exercise: Exercise, in phase: RehabPhase) -> Bool {
        if exercise.isRehab || exercise.isPrehab
            || exercise.pattern == .rehab || exercise.pattern == .mobility {
            return true
        }
        let profile = MovementProfiles.profile(for: exercise.pattern)
        if profile.jointLoad > phase.maxJointLoad { return false }
        if profile.stabilityDemand > phase.maxStabilityDemand { return false }
        if exercise.impactLoad > phase.maxImpactLoad { return false }
        return true
    }

    // MARK: - Milestone Gating

    /// The checklist a user must clear before advancing from `phase` to the next phase.
    /// `catalogId` gates a few injury-specific items (ACL hop test, shoulder overhead clearance).
    static func milestones(toAdvanceFrom phase: RehabPhase, catalogId: String? = nil) -> [String] {
        switch phase {
        case .acute:
            return [
                "Pain reduced to ≤ 6/10 at rest",
                "Swelling / bruising subsiding",
                "Pain-free isometric contraction possible",
            ]
        case .subacute:
            var items = [
                "Pain ≤ 3/10 during light activity",
                "Near-full range of motion restored",
                "Bodyweight exercises tolerated without pain",
                "No joint swelling or significant heat",
            ]
            if let id = catalogId {
                if id == "KNEE_ACL"      { items.append("Single-leg squat symmetry ≥ 80% vs uninjured side") }
                if id.hasPrefix("SHLDR") { items.append("Pain-free overhead reach to at least 120°") }
                if id.hasPrefix("CERV")  { items.append("Full cervical ROM in all planes without radiating pain") }
            }
            return items
        case .returnToFunction:
            var items = [
                "Pain ≤ 1/10 during exercise",
                "Symmetrical strength ≥ 90% both limbs",
                "Normal movement quality and pattern",
                "Cardio / conditioning completed without symptoms",
            ]
            if let id = catalogId {
                if id == "KNEE_ACL"      { items.append("Single-leg hop test LSI ≥ 90%") }
                if id.hasPrefix("SHLDR") { items.append("Overhead pressing / throwing cleared by PT") }
            }
            return items
        case .returnToSport:
            return []
        }
    }

    /// The phase that follows `phase` in the progression ladder, or nil if already at peak.
    static func nextPhase(after phase: RehabPhase) -> RehabPhase? {
        switch phase {
        case .acute:            return .subacute
        case .subacute:         return .returnToFunction
        case .returnToFunction: return .returnToSport
        case .returnToSport:    return nil
        }
    }

    // MARK: - Helpers

    /// Estimates weeks-since-onset from the injury's `dateReported`.
    private static func weeksSinceOnset(of injury: Injury) -> Int {
        return max(0, Int(Date().timeIntervalSince(injury.dateReported) / (7 * 24 * 60 * 60)))
    }

    /// Used when the user hasn't logged pain — infer from severity.
    private static func severityFallbackPain(_ severity: Severity) -> Double {
        switch severity {
        case .severe:   7.0
        case .moderate: 4.0
        case .mild:     1.5
        }
    }
}

extension Injury {
    /// The phase this injury is in today: the server's or the person's own
    /// setting when there is one, otherwise the latest pain score and the
    /// time since it was reported. The planner, the safety engine, the rehab
    /// protocols and the screens all read this one value.
    var currentPhase: RehabPhase {
        RehabPhaseEngine.phase(for: self, recentPain: painScore.map { [Double($0)] } ?? [])
    }
}

