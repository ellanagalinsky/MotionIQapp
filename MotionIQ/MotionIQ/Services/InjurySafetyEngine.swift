import Foundation

/// The one place that decides whether an exercise is safe for a person's
/// injuries. Every pool the program builder draws from runs through it, so
/// the rules can no longer disagree with each other.
///
/// Gates, in order (the first that fires decides):
///
/// 0. **Therapeutic rows** (rehab, prehab, isometric-stability, mobility) are
///    the treatment and pass the load gates, with these exceptions: a
///    cervical injury still blocks overhead reaching and shrugs even on a
///    prehab row, and a row has to suit the injury's rehab phase
///    (`phaseViolation`). A hop drill is prehab for a healthy knee and the
///    last stage of rehab for an injured one; a rear-foot-elevated split
///    squat is rehab for a knee six weeks on and too much in its first days.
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
///
/// **The gates follow the rehab phase.** Severity is what the person
/// reported; how strictly gates 1–3 apply it depends on where the injury is
/// in its recovery (`gatingSeverity`): one step stricter while it is acute,
/// as reported through the subacute phase, one step milder at return to
/// function, and mild at return to sport. So a moderate knee loses lunges as
/// well as squats while acute, gets loaded squats back at return to
/// function, and a programme re-planned after a phase change picks that up.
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

    /// Every active injury, for the gates that apply whatever the day, each
    /// carrying the severity it is gated at today (see `gatingSeverity`).
    let injuries: [Injury]
    /// Each active injury's rehab phase today, read before the severity shift.
    private let phases: [UUID: RehabPhase]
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
        let active = injuries.filter(\.isActive)
        self.injuries = active.map(Self.gated)
        self.phases = Dictionary(active.map { ($0.id, $0.currentPhase) }, uniquingKeysWith: { first, _ in first })
        self.ruleIndex = ruleIndex
        self.contraindications = contraindications
        self.modifications = modifications
    }

    var isEmpty: Bool { injuries.isEmpty }

    // MARK: - Phase

    /// How strictly an injury is gated today. The reported severity is the
    /// starting point and the rehab phase moves it:
    ///
    /// | Phase              | Mild     | Moderate | Severe   |
    /// |--------------------|----------|----------|----------|
    /// | Acute              | moderate | severe   | severe   |
    /// | Subacute           | mild     | moderate | severe   |
    /// | Return to function | mild     | mild     | moderate |
    /// | Return to sport    | mild     | mild     | mild     |
    ///
    /// Acute means high pain or a fresh injury: load on the region comes
    /// right down whatever the grade. From return to function the tissue is
    /// being loaded progressively again, so the gates open a step.
    static func gatingSeverity(for injury: Injury) -> Severity {
        switch (injury.currentPhase, injury.severity) {
        case (.acute, .mild):               return .moderate
        case (.acute, _):                   return .severe
        case (.subacute, let reported):     return reported
        case (.returnToFunction, .severe):  return .moderate
        case (.returnToFunction, _):        return .mild
        case (.returnToSport, _):           return .mild
        }
    }

    /// The injury as the gates should read it: same injury, today's severity.
    private static func gated(_ injury: Injury) -> Injury {
        var copy = injury
        copy.severity = gatingSeverity(for: injury)
        return copy
    }

    /// The highest impact score a rehab or prehab row may carry while an
    /// injury of the spine or lower limb is in `phase`.
    ///
    /// The catalog scores bridges, crawls and shuffles at 4, and the clinical
    /// protocols prescribe those from the first phase. Ladder drills and jump
    /// rope score 5 to 6 and come back at return to function. Skips, hops,
    /// bounds and jumps score 7 to 8: in the protocols they are return-to-
    /// sport work (an ACL gets its hop tests there and nowhere earlier).
    static func therapeuticImpactCeiling(in phase: RehabPhase) -> Int {
        switch phase {
        case .acute, .subacute:  4
        case .returnToFunction:  6
        case .returnToSport:     10
        }
    }

    /// Why a rehab or prehab row does not suit an injury's phase today, or nil.
    ///
    /// - **Impact** follows `therapeuticImpactCeiling` for injuries of the
    ///   spine and lower limb.
    /// - **Load** follows the phase's own ceiling on the catalog's joint-load
    ///   score (`RehabPhase.maxJointLoad`: gentle rows only while acute,
    ///   loaded rows from the subacute phase, everything from return to
    ///   function), for rows that work the injured joint or its muscles.
    /// - **The rehab catalog's own phase label** is honoured for those rows:
    ///   one filed under a later phase waits for it. (Nearly every row is
    ///   filed under subacute, so in practice this keeps an acute injury to
    ///   the rows filed as acute and holds a handful back until return to
    ///   function.)
    ///
    /// A row the diagnosis protocol prescribes for an injury's current phase
    /// is not second-guessed for that injury (`prescribedFor`): a calf
    /// strain's protocol brings bounding back at return to function.
    private func phaseViolation(_ exercise: Exercise, prescribedFor: UUID?) -> String? {
        for injury in injuries where injury.id != prescribedFor {
            let phase = phases[injury.id] ?? injury.currentPhase
            let region = injury.bodyPart.displayName.lowercased()
            if BodyRegionImpactMap.limitsImpact(injury.bodyPart),
               exercise.impactLoad > Self.therapeuticImpactCeiling(in: phase) {
                return "impact work returns later in rehab for the \(region)"
            }
            if exercise.jointLoadTier > phase.maxJointLoad, Self.works(exercise, on: injury) {
                return "too much load for the \(region) in the \(phase.displayName.lowercased()) phase"
            }
            if let label = exercise.rehabPhaseLabel, Self.rank(label) > Self.rank(phase), Self.works(exercise, on: injury) {
                return "\(label.displayName.lowercased()) work for the \(region), which is in the \(phase.displayName.lowercased()) phase"
            }
        }
        return nil
    }

    private static func rank(_ phase: RehabPhase) -> Int {
        switch phase {
        case .acute:            0
        case .subacute:         1
        case .returnToFunction: 2
        case .returnToSport:    3
        }
    }

    /// True when the exercise loads the injured joint or trains the muscles
    /// around the injury.
    private static func works(_ exercise: Exercise, on injury: Injury) -> Bool {
        let joints = ExerciseAnatomyService.profile(for: exercise).loadedJoints
        if joints.contains(where: { $0.joint.bodyParts.contains(injury.bodyPart) }) { return true }
        return !Set(exercise.primaryMuscleGroups).isDisjoint(with: injury.affectedMuscleGroups)
    }

    // MARK: - Verdicts

    /// The verdict for one exercise. `scope` is the subset of injuries that
    /// concern the day being built (a knee does not change an upper-body
    /// day); the token gate still runs over every active injury.
    /// `prescribedFor` names the injury whose diagnosis protocol prescribes
    /// this row for its current phase, when one does.
    func verdict(for exercise: Exercise, scope: [Injury]? = nil, prescribedFor: UUID? = nil) -> Verdict {
        guard !injuries.isEmpty else {
            return exercise.isTherapeutic ? .therapeutic : .allowed
        }
        // Callers pass injuries as the person reported them; the gates read
        // the phase-adjusted copies held here.
        let relevant: [Injury]
        if let scope {
            let ids = Set(scope.map(\.id))
            relevant = injuries.filter { ids.contains($0.id) }
        } else {
            relevant = injuries
        }

        // Gate 0 and 1
        if let violation = InjuryContraindicationGuard.violation(exercise, injuries: injuries) {
            return keepOrBlock(exercise, reason: violation)
        }
        if exercise.isTherapeutic {
            // Dosed for the injured joint, so the load gates below do not
            // apply; what applies is whether the row suits the phase.
            if let reason = phaseViolation(exercise, prescribedFor: prescribedFor) { return .blocked(reason) }
            return .therapeutic
        }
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

    func isUsable(_ exercise: Exercise, scope: [Injury]? = nil, prescribedFor: UUID? = nil) -> Bool {
        verdict(for: exercise, scope: scope, prescribedFor: prescribedFor).isUsable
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

extension Exercise {
    /// The phase the rehab catalog files this row under, when it comes from
    /// that catalog (the conversion carries the label in the tags).
    var rehabPhaseLabel: RehabPhase? {
        for tag in movementTags {
            if let phase = RehabPhase(serverValue: tag) { return phase }
        }
        return nil
    }

    /// The catalog's joint-load score: 1 gentle, 2 loaded, 3 heavy. (The
    /// score is carried in `impactLevel`, which predates the 0 to 10
    /// `impactLoad` and is not about impact.)
    var jointLoadTier: Int {
        switch impactLevel.lowercased() {
        case "high":     3
        case "moderate": 2
        default:         1
        }
    }
}
