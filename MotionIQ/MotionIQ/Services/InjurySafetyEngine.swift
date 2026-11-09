import Foundation

/// The one place that decides whether an exercise is safe for a person's
/// injuries. Every pool the program builder draws from runs through it, so
/// the rules can no longer disagree with each other.
///
/// Gates, in order (the first that fires decides):
///
/// 0. **Therapeutic rows** (rehab, prehab, isometric-stability, mobility) are
///    the treatment and pass, except a cervical injury still blocks overhead
///    reaching and shrugs even on a prehab row.
/// 1. **Restriction tokens** for the region and severity, plus the picked
///    diagnosis's own blocked movements (`InjuryContraindicationGuard`):
///    "overhead" for a shoulder, "hinge" for a sore back, "plyometric" for a
///    knee. Checked against every active injury, because an overhead press
///    loads the neck on a leg day too.
/// 2. **Joint loads**: the lift's compression and shear on the injured joint
///    itself (`ExerciseFilterService.jointBlocked`). A knee is judged on knee
///    load, so a deadlift stays available with a knee injury and a loaded
///    squat does not.
/// 3. **Whole-body caps** (`BodyRegionImpactMap.biomechanicalCaps`): cervical
///    and axial load for a neck, lumbar load for a back, impact and balance
///    for a knee, ankle or hip.
/// 4. **Clinical rows** for the person's diagnosis (`InjuryRuleIndex`):
///    severe → blocked, moderate → kept only with a catalog modification
///    note, mild → kept and ranked lower.
///
/// At gates 1–3 a catalog modification written for the injury keeps the
/// lift with its note instead of dropping it ("seated variant", "band
/// only"), the same way gate 4 does.
struct InjurySafetyEngine {

    enum Verdict {
        /// Rehab, prehab or mobility work: prescribed for the injury.
        case therapeutic
        case allowed
        /// Fine to use, but rank it lower than clean alternatives.
        case caution(String)
        /// Use only with this catalog instruction attached.
        case modified(String)
        case blocked(String)

        var isUsable: Bool {
            switch self {
            case .blocked: false
            default: true
            }
        }

        var note: String? {
            if case .modified(let note) = self { return note }
            return nil
        }
    }

    /// Pool split the planner works from.
    struct Classified {
        var therapeutic: [Exercise] = []
        var safe: [Exercise] = []
        var modified: [(Exercise, String)] = []
        var blocked: [(Exercise, String)] = []

        /// Everything usable as strength work, modified lifts included.
        var usable: [Exercise] { safe + modified.map(\.0) }
    }

    /// Every active injury, for the gates that apply whatever the day.
    let injuries: [Injury]
    let ruleIndex: InjuryRuleIndex
    /// Contraindication rows keyed by exercise UUID string, lowercased.
    let contraindications: [String: [ContraindicationRow]]
    let modifications: [ExerciseModification]

    private let modificationService = ModificationService()

    static let none = InjurySafetyEngine(injuries: [], ruleIndex: .empty, contraindications: [:], modifications: [])

    init(
        injuries: [Injury],
        ruleIndex: InjuryRuleIndex,
        contraindications: [String: [ContraindicationRow]],
        modifications: [ExerciseModification]
    ) {
        self.injuries = injuries.filter(\.isActive)
        self.ruleIndex = ruleIndex
        self.contraindications = contraindications
        self.modifications = modifications
    }

    var isEmpty: Bool { injuries.isEmpty }

    // MARK: - Verdicts

    /// The verdict for one exercise. `scope` is the subset of injuries that
    /// concern the day being built (a knee does not change an upper-body
    /// day); the token gate still runs over every active injury.
    func verdict(for exercise: Exercise, scope: [Injury]? = nil) -> Verdict {
        guard !injuries.isEmpty else {
            return exercise.isTherapeutic ? .therapeutic : .allowed
        }
        let relevant = scope ?? injuries

        // Gate 0 and 1
        if let violation = InjuryContraindicationGuard.violation(exercise, injuries: injuries) {
            return keepOrBlock(exercise, reason: violation)
        }
        if exercise.isTherapeutic { return .therapeutic }
        guard !relevant.isEmpty else { return .allowed }

        // Gate 2: the injured joint's own load
        if ExerciseFilterService.jointBlocked(exercise, injuries: relevant) {
            return keepOrBlock(exercise, reason: "loads the injured joint too heavily")
        }

        // Gate 3: whole-body caps for the most restrictive injury in scope
        if Self.caps(for: relevant).isBlocked(exercise) {
            return keepOrBlock(exercise, reason: "exceeds the load cap for the injury")
        }

        // Gate 4: the diagnosis's clinical rows
        let rows = contraindications[exercise.id.uuidString.lowercased()] ?? []
        switch ruleIndex.verdict(for: rows) {
        case .allowed:
            return .allowed
        case .caution(let reason):
            return .caution(reason)
        case .modify(let reason):
            return keepOrBlock(exercise, reason: reason)
        case .block(let reason):
            return .blocked(reason)
        }
    }

    func isUsable(_ exercise: Exercise, scope: [Injury]? = nil) -> Bool {
        verdict(for: exercise, scope: scope).isUsable
    }

    /// Drops what the gates block; keeps therapeutic rows and modified lifts.
    func filter(_ exercises: [Exercise], scope: [Injury]? = nil) -> [Exercise] {
        guard !injuries.isEmpty else { return exercises }
        return exercises.filter { isUsable($0, scope: scope) }
    }

    /// Splits a pool for the planner.
    func classify(_ exercises: [Exercise], scope: [Injury]? = nil) -> Classified {
        var result = Classified()
        for exercise in exercises {
            switch verdict(for: exercise, scope: scope) {
            case .therapeutic:          result.therapeutic.append(exercise)
            case .allowed, .caution:    result.safe.append(exercise)
            case .modified(let note):   result.modified.append((exercise, note))
            case .blocked(let reason):  result.blocked.append((exercise, reason))
            }
        }
        return result
    }

    // MARK: - Helpers

    private func keepOrBlock(_ exercise: Exercise, reason: String) -> Verdict {
        if let note = modificationService.note(for: exercise, modifications: modifications, ruleIndex: ruleIndex) {
            return .modified(note)
        }
        return .blocked(reason)
    }

    /// The tightest whole-body cap across the injuries in scope.
    static func caps(for injuries: [Injury]) -> BiomechanicalCaps {
        var caps = BiomechanicalCaps.unrestricted
        for injury in injuries {
            let c = BodyRegionImpactMap.biomechanicalCaps(for: injury.bodyPart, severity: injury.severity)
            caps = BiomechanicalCaps(
                cervicalLoad:      min(caps.cervicalLoad,      c.cervicalLoad),
                lumbarLoad:        min(caps.lumbarLoad,        c.lumbarLoad),
                axialCompression:  min(caps.axialCompression,  c.axialCompression),
                stabilityDemand:   min(caps.stabilityDemand,   c.stabilityDemand),
                impactLoad:        min(caps.impactLoad,        c.impactLoad),
                shoulderLoad:      min(caps.shoulderLoad,      c.shoulderLoad),
                balanceComplexity: min(caps.balanceComplexity, c.balanceComplexity)
            )
        }
        return caps
    }
}
