import Foundation

// MARK: - Slots

/// A running block in a conditioning programme.
enum RunBlock: Hashable {
    case intervals      // 1 km repeats at 5K pace
    case compromised    // 1 km efforts between stations, Hyrox style
    case long           // one easy long run
    case easy           // a short easy run
}

/// What an exercise slot in a day plan asks for. The planner fills each
/// slot from the day's safety-filtered pool.
enum SlotFamily: Hashable {
    case squat, hinge, lunge
    case horizontalPush, verticalPush, horizontalPull, verticalPull
    case core, carry
    case isolation(MuscleGroup)
    /// Calisthenics ladders: the rung is chosen by experience and block.
    case skillPush, skillPull, skillLower, skillCore
    /// Hyrox: a synthesised run block, or a station from the catalog.
    case run(RunBlock), station

    var isSkill: Bool {
        switch self {
        case .skillPush, .skillPull, .skillLower, .skillCore: true
        default: false
        }
    }

    /// True when `exercise` can fill this slot.
    func matches(_ exercise: Exercise) -> Bool {
        let therapeutic = exercise.isTherapeutic
        switch self {
        case .squat:
            return !therapeutic && exercise.pattern == .squat && !exercise.unilateral
        case .hinge:
            return !therapeutic && exercise.pattern == .hinge
        case .lunge:
            return !therapeutic && exercise.rawPattern != "gait_locomotion"
                && (exercise.pattern == .lunge || (exercise.pattern == .squat && exercise.unilateral))
        case .horizontalPush:
            return !therapeutic && exercise.pattern == .push && !exercise.isVerticalPush
        case .verticalPush:
            return !therapeutic && exercise.pattern == .push && exercise.isVerticalPush
        case .horizontalPull:
            return !therapeutic && exercise.pattern == .pull && !exercise.isVerticalPull && !exercise.isHangingCore
        case .verticalPull:
            return !therapeutic && exercise.pattern == .pull && exercise.isVerticalPull && !exercise.isHangingCore
        case .core:
            return !therapeutic && !exercise.isCarry
                && (exercise.pattern == .core || exercise.pattern == .rotation || exercise.isHangingCore)
        case .carry:
            return !therapeutic && exercise.isCarry
        case .isolation(let muscle):
            // Rehab-flagged rows that carry a strength tier (calf raises,
            // leg curls) double as accessories; untiered rehab rows do not.
            return (!therapeutic || exercise.strengthTier != nil)
                && exercise.pattern != .core && exercise.pattern != .rotation
                && exercise.primaryMuscleGroups.contains(muscle)
                && (exercise.effectiveStrengthTier >= 3 || !exercise.isCompound)
        case .skillPush:
            return !therapeutic && exercise.isCalisthenicsFriendly && exercise.pattern == .push
        case .skillPull:
            return !therapeutic && exercise.isCalisthenicsFriendly && exercise.pattern == .pull && !exercise.isHangingCore
        case .skillLower:
            return !therapeutic && exercise.isCalisthenicsFriendly
                && [MovementPattern.squat, .lunge, .hinge].contains(exercise.pattern)
                && exercise.rawPattern != "gait_locomotion"
        case .skillCore:
            return !therapeutic && exercise.isCalisthenicsFriendly
                && (exercise.pattern == .core || exercise.pattern == .rotation || exercise.isHangingCore)
        case .run:
            return exercise.sourceId?.hasPrefix("RUN_") == true
        case .station:
            return exercise.isHyroxStation
        }
    }
}

enum SlotRole: Hashable {
    /// The lift the day is built around. Fixed across the week and the
    /// block so double progression can track it.
    case primary
    /// A second compound in the same family, a different variant.
    case secondary
    /// Single-joint or light work; rotates every block.
    case accessory
}

struct ExerciseSlot: Hashable {
    let family: SlotFamily
    let role: SlotRole

    static func p(_ family: SlotFamily) -> ExerciseSlot { ExerciseSlot(family: family, role: .primary) }
    static func s(_ family: SlotFamily) -> ExerciseSlot { ExerciseSlot(family: family, role: .secondary) }
    static func a(_ family: SlotFamily) -> ExerciseSlot { ExerciseSlot(family: family, role: .accessory) }
}

// MARK: - Days, phases

enum DayKind: Hashable {
    case strength       // slots filled from the strength pool
    case rehab          // the rehab generator builds the whole day
    case mobility       // the rehab generator, mobility rows
    case conditioning   // runs and stations
    case skill          // calisthenics ladders
}

struct DayPlan: Hashable {
    let dayOfWeek: Int          // 1 = Monday
    let name: String
    let kind: DayKind
    /// Drives which injuries count for the day and which rehab rows fit.
    let focus: SplitFocus
    let slots: [ExerciseSlot]
    /// Open with activation and rehab work for injuries that affect the day.
    let rehabBlock: Bool
    /// On a mobility day, how many of its five rows are gentle activation
    /// rather than range-of-motion work. One for a recovery day; two for the
    /// day that is named for prehab as well.
    let prehabRows: Int

    init(_ dayOfWeek: Int, _ name: String, kind: DayKind = .strength, focus: SplitFocus = .general,
         slots: [ExerciseSlot] = [], rehabBlock: Bool = false, prehabRows: Int = 1) {
        self.dayOfWeek = dayOfWeek
        self.name = name
        self.kind = kind
        self.focus = focus
        self.slots = slots
        self.rehabBlock = rehabBlock
        self.prehabRows = prehabRows
    }

    func renamed(_ name: String) -> DayPlan {
        DayPlan(dayOfWeek, name, kind: kind, focus: focus, slots: slots, rehabBlock: rehabBlock, prehabRows: prehabRows)
    }

    func on(_ dayOfWeek: Int) -> DayPlan {
        DayPlan(dayOfWeek, name, kind: kind, focus: focus, slots: slots, rehabBlock: rehabBlock, prehabRows: prehabRows)
    }

    func withRehabBlock(_ on: Bool) -> DayPlan {
        DayPlan(dayOfWeek, name, kind: kind, focus: focus, slots: slots, rehabBlock: on, prehabRows: prehabRows)
    }

    /// Drops the last `n` accessory slots: hybrid days spend their opening
    /// minutes on rehab.
    func droppingAccessories(_ n: Int) -> DayPlan {
        var kept = slots
        var removed = 0
        while removed < n, let index = kept.lastIndex(where: { $0.role == .accessory }) {
            kept.remove(at: index)
            removed += 1
        }
        return DayPlan(dayOfWeek, name, kind: kind, focus: focus, slots: kept, rehabBlock: rehabBlock, prehabRows: prehabRows)
    }
}

/// How a phase of a programme is dosed relative to the goal's prescription.
struct PhaseTuning: Hashable {
    /// Multiplies the set count (0.67 = two sets where the goal says three).
    var setScale: Double = 1
    /// Added to the week's target RPE.
    var rpeOffset: Int = 0
    /// Whether the last week of a 4-week block is a deload.
    var deloads: Bool = true
    /// Progress reps week to week instead of load (bodyweight work).
    var repProgression: Bool = false
    /// Prefer machines, seated and low-stability lifts for the primaries.
    var preferStable: Bool = false
}

struct ProgramPhase {
    /// Shown before each day name ("Foundation · Upper A"); nil for a
    /// single-phase programme.
    let name: String?
    let weeks: ClosedRange<Int>
    let days: [DayPlan]
    let tuning: PhaseTuning
}

// MARK: - Templates

enum ProgramTemplates {

    /// The weekday slots for a given number of sessions.
    static func weekdays(for days: Int) -> [Int] {
        switch days {
        case ...2: [1, 4]
        case 3:    [1, 3, 5]
        case 4:    [1, 2, 4, 5]
        case 5:    [1, 2, 3, 5, 6]
        default:   [1, 2, 3, 4, 5, 6]
        }
    }

    /// One line for the schedule picker: what a week looks like.
    static func weekSummary(goal: Goal?, days: Int) -> String {
        switch goal ?? .strength {
        case .rehabilitation, .mobility:
            switch days {
            case ...2: return "Two rehab sessions"
            case 3:    return "Two rehab sessions and a mobility day"
            case 4:    return "Two rehab sessions, mobility and a light day"
            default:   return "Three rehab sessions and two mobility days"
            }
        case .rehabStrength, .returnToSport:
            switch days {
            case ...2: return "Two rehab and full-body sessions"
            case 3:    return "Rehab with upper, lower and full-body strength"
            case 4:    return "Rehab with upper, lower and full-body strength, plus mobility"
            default:   return "Rehab strength days, mobility and a light rehab day"
            }
        case .returnToWorkout:
            switch days {
            case ...3: return "Three full-body sessions, building up over three phases"
            case 4:    return "Full body first, then upper and lower days"
            default:   return "Full body first, building to five sessions"
            }
        case .calisthenics:
            switch days {
            case ...2: return "Upper skill and lower skill"
            case 3:    return "Push skill, pull skill, lower skill"
            case 4:    return "Push, pull, lower and a core and skill day"
            default:   return "Push, pull, lower, core and mobility"
            }
        case .hyroxConditioning:
            switch days {
            case ...3: return "Run intervals, strength and stations, long run"
            case 4:    return "Run intervals, strength, stations, long run"
            default:   return "Intervals, strength, compromised run, stations, long run"
            }
        default:
            switch days {
            case ...2: return "Two full-body sessions"
            case 3:    return "Full body three times, every lift twice a week"
            case 4:    return "Upper and lower, twice each"
            case 5:    return "Push, pull, legs, then upper and lower"
            default:   return "Push, pull, legs, twice through"
            }
        }
    }

    /// The phases (one for most goals) that make up the programme.
    static func phases(
        for goal: Goal,
        days requested: Int,
        totalWeeks: Int,
        hasInjury: Bool
    ) -> [ProgramPhase] {
        let days = max(2, min(6, requested))
        let all = 1...totalWeeks
        switch goal {
        case .rehabilitation, .mobility:
            return [ProgramPhase(name: nil, weeks: all, days: rehabDays(days), tuning: PhaseTuning(deloads: false))]
        case .rehabStrength, .returnToSport:
            return [ProgramPhase(name: nil, weeks: all, days: rehabStrengthDays(days), tuning: PhaseTuning(deloads: false))]
        case .returnToWorkout:
            return returnToWorkoutPhases(days: days, totalWeeks: totalWeeks, hasInjury: hasInjury)
        case .calisthenics:
            return [ProgramPhase(name: nil, weeks: all, days: calisthenicsDays(days, rehab: hasInjury),
                                 tuning: PhaseTuning(repProgression: true))]
        case .hyroxConditioning:
            return [ProgramPhase(name: nil, weeks: all, days: hyroxDays(days, rehab: hasInjury), tuning: PhaseTuning())]
        default:
            return [ProgramPhase(name: nil, weeks: all, days: strengthDays(days, rehab: hasInjury), tuning: PhaseTuning())]
        }
    }

    // MARK: Strength

    static let fullBodyA = DayPlan(1, "Full Body A", focus: .general, slots: [
        .p(.squat), .p(.horizontalPush), .s(.horizontalPull), .a(.isolation(.hamstrings)), .a(.core)
    ])
    static let fullBodyB = DayPlan(3, "Full Body B", focus: .general, slots: [
        .p(.hinge), .p(.verticalPull), .s(.verticalPush), .s(.lunge), .a(.isolation(.biceps)), .a(.core)
    ])
    static let fullBodyC = DayPlan(5, "Full Body C", focus: .general, slots: [
        .s(.squat), .s(.horizontalPush), .p(.horizontalPull), .a(.isolation(.shoulders)), .a(.isolation(.triceps)), .a(.core)
    ])
    static let upperA = DayPlan(1, "Upper A", focus: .upperBody, slots: [
        .p(.horizontalPush), .p(.horizontalPull), .s(.verticalPush), .s(.verticalPull), .a(.isolation(.triceps)), .a(.isolation(.biceps))
    ])
    static let lowerA = DayPlan(2, "Lower A", focus: .lowerBody, slots: [
        .p(.squat), .s(.hinge), .s(.lunge), .a(.isolation(.hamstrings)), .a(.isolation(.calves)), .a(.core)
    ])
    static let upperB = DayPlan(4, "Upper B", focus: .upperBody, slots: [
        .p(.verticalPush), .p(.verticalPull), .s(.horizontalPush), .s(.horizontalPull), .a(.isolation(.shoulders)), .a(.isolation(.chest))
    ])
    static let lowerB = DayPlan(5, "Lower B", focus: .lowerBody, slots: [
        .p(.hinge), .s(.squat), .s(.lunge), .a(.isolation(.quadriceps)), .a(.isolation(.glutes)), .a(.core)
    ])
    static let push = DayPlan(1, "Push", focus: .push, slots: [
        .p(.horizontalPush), .p(.verticalPush), .s(.horizontalPush), .a(.isolation(.triceps)), .a(.isolation(.shoulders)), .a(.isolation(.chest))
    ])
    static let pull = DayPlan(2, "Pull", focus: .pull, slots: [
        .p(.horizontalPull), .p(.verticalPull), .s(.horizontalPull), .a(.isolation(.biceps)), .a(.isolation(.upperBack)), .a(.core)
    ])
    static let legs = DayPlan(3, "Legs", focus: .lowerBody, slots: [
        .p(.squat), .p(.hinge), .s(.lunge), .a(.isolation(.hamstrings)), .a(.isolation(.quadriceps)), .a(.isolation(.calves))
    ])
    static let upper = DayPlan(5, "Upper", focus: .upperBody, slots: [
        .s(.horizontalPush), .s(.horizontalPull), .s(.verticalPush), .s(.verticalPull), .a(.isolation(.biceps)), .a(.isolation(.triceps))
    ])
    static let lower = DayPlan(6, "Lower", focus: .lowerBody, slots: [
        .s(.hinge), .s(.squat), .s(.lunge), .a(.isolation(.glutes)), .a(.isolation(.calves)), .a(.core)
    ])

    /// Strength split for `days` sessions. With `rehab`, every day opens
    /// with rehab work for injuries that affect it and gives up one accessory.
    static func strengthDays(_ days: Int, rehab: Bool) -> [DayPlan] {
        let plans: [DayPlan]
        switch days {
        case ...2: plans = [fullBodyA.on(1), fullBodyB.on(4)]
        case 3:    plans = [fullBodyA, fullBodyB, fullBodyC]
        case 4:    plans = [upperA, lowerA, upperB, lowerB]
        case 5:    plans = [push, pull, legs, upper, lower]
        default:   plans = [push.on(1), pull.on(2), legs.on(3),
                            push.on(4).renamed("Push B"), pull.on(5).renamed("Pull B"), legs.on(6).renamed("Legs B")]
        }
        guard rehab else { return plans }
        return plans.map { $0.withRehabBlock(true).droppingAccessories(1) }
    }

    // MARK: Rehab + strength

    static func rehabStrengthDays(_ days: Int) -> [DayPlan] {
        let upperDay = DayPlan(1, "Rehab + Upper Strength", focus: .upperBody, slots: [
            .p(.horizontalPush), .p(.horizontalPull), .s(.verticalPush), .s(.verticalPull), .a(.isolation(.biceps))
        ], rehabBlock: true)
        let lowerDay = DayPlan(3, "Rehab + Lower Strength", focus: .lowerBody, slots: [
            .p(.squat), .s(.hinge), .s(.lunge), .a(.isolation(.glutes)), .a(.isolation(.calves))
        ], rehabBlock: true)
        let fullDay = DayPlan(5, "Rehab + Full Strength", focus: .rehabFullBody, slots: [
            .p(.hinge), .s(.squat), .p(.horizontalPush), .s(.horizontalPull), .a(.core)
        ], rehabBlock: true)
        let mobility = DayPlan(4, "Mobility & Recovery", kind: .mobility, focus: .mobility)
        let light = DayPlan(6, "Light Rehab", kind: .rehab, focus: .rehab)

        switch days {
        case ...2: return [fullDay.on(1).renamed("Rehab + Full Strength A"), fullDay.on(4).renamed("Rehab + Full Strength B")]
        case 3:    return [upperDay.on(1), lowerDay.on(3), fullDay.on(5)]
        case 4:    return [upperDay.on(1), lowerDay.on(2), mobility.on(4), fullDay.on(5)]
        case 5:    return [upperDay.on(1), lowerDay.on(2), mobility.on(3), fullDay.on(5), light.on(6)]
        default:   return [upperDay.on(1), lowerDay.on(2), mobility.on(3), fullDay.on(4), light.on(5),
                           lowerDay.on(6).renamed("Rehab + Lower Strength B")]
        }
    }

    // MARK: Rehab

    static func rehabDays(_ days: Int) -> [DayPlan] {
        let a = DayPlan(1, "Rehab Session A", kind: .rehab, focus: .rehab)
        let b = DayPlan(5, "Rehab Session B", kind: .rehab, focus: .rehab)
        let c = DayPlan(3, "Rehab Session C", kind: .rehab, focus: .rehab)
        let mobility = DayPlan(3, "Mobility & Recovery", kind: .mobility, focus: .mobility)
        let light = DayPlan(6, "Light Mobility", kind: .mobility, focus: .mobility)
        switch days {
        case ...2: return [a.on(1), b.on(4)]
        case 3:    return [a.on(1), mobility.on(3), b.on(5)]
        case 4:    return [a.on(1), mobility.on(2), b.on(4), light.on(5)]
        case 5:    return [a.on(1), mobility.on(2), c.on(3), light.on(5), b.on(6)]
        default:   return [a.on(1), mobility.on(2), c.on(3), light.on(4), b.on(5), mobility.on(6).renamed("Mobility & Recovery B")]
        }
    }

    // MARK: Return to working out

    /// Three phases: re-establish (full body, light), foundation (moderate,
    /// up to four days), progression (the full strength split).
    static func returnToWorkoutPhases(days: Int, totalWeeks: Int, hasInjury: Bool) -> [ProgramPhase] {
        let phase1Length = max(1, Int((Double(totalWeeks) * 0.25).rounded()))
        let phase2Length = max(1, Int((Double(totalWeeks) * 0.35).rounded()))
        let phase3Length = max(1, totalWeeks - phase1Length - phase2Length)
        let p1End = phase1Length
        let p2End = phase1Length + phase2Length
        let p3End = p2End + phase3Length

        let reestablish = DayPlan(1, "Full Body", focus: .general, slots: [
            .s(.squat), .s(.horizontalPush), .s(.horizontalPull), .a(.isolation(.hamstrings)), .a(.core)
        ], rehabBlock: hasInjury)
        let phase1Days = zip(weekdays(for: min(days, 3)), ["A", "B", "C"]).map { day, letter in
            reestablish.on(day).renamed("Full Body \(letter)")
        }

        return [
            ProgramPhase(name: "Re-establish", weeks: 1...p1End, days: phase1Days,
                         tuning: PhaseTuning(setScale: 0.67, rpeOffset: -2, deloads: false, preferStable: true)),
            ProgramPhase(name: "Foundation", weeks: (p1End + 1)...p2End, days: strengthDays(min(days, 4), rehab: hasInjury),
                         tuning: PhaseTuning(setScale: 0.8, rpeOffset: -1, deloads: false)),
            ProgramPhase(name: "Progression", weeks: (p2End + 1)...p3End, days: strengthDays(days, rehab: hasInjury),
                         tuning: PhaseTuning()),
        ]
    }

    // MARK: Calisthenics

    static func calisthenicsDays(_ days: Int, rehab: Bool) -> [DayPlan] {
        let pushSkill = DayPlan(1, "Push Skill", kind: .skill, focus: .push, slots: [
            .p(.skillPush), .s(.skillPush), .a(.isolation(.triceps)), .a(.skillCore), .a(.core)
        ])
        let pullSkill = DayPlan(2, "Pull Skill", kind: .skill, focus: .pull, slots: [
            .p(.skillPull), .s(.skillPull), .a(.skillCore), .a(.isolation(.biceps)), .a(.core)
        ])
        let lowerSkill = DayPlan(4, "Lower Skill", kind: .skill, focus: .lowerBody, slots: [
            .p(.skillLower), .s(.skillLower), .s(.hinge), .a(.isolation(.calves)), .a(.core)
        ])
        let coreSkill = DayPlan(5, "Core & Skill", kind: .skill, focus: .general, slots: [
            .p(.skillCore), .s(.skillCore), .s(.skillPush), .a(.core), .a(.core)
        ])
        let upperSkill = DayPlan(1, "Upper Skill", kind: .skill, focus: .upperBody, slots: [
            .p(.skillPush), .p(.skillPull), .s(.skillPush), .s(.skillPull), .a(.skillCore)
        ])
        let lowerCore = DayPlan(4, "Lower & Core Skill", kind: .skill, focus: .lowerBody, slots: [
            .p(.skillLower), .s(.skillLower), .s(.hinge), .a(.skillCore), .a(.core)
        ])
        let mobility = DayPlan(6, "Mobility & Prehab", kind: .mobility, focus: .mobility, prehabRows: 2)

        let plans: [DayPlan]
        switch days {
        case ...2: plans = [upperSkill.on(1), lowerCore.on(4)]
        case 3:    plans = [pushSkill.on(1), pullSkill.on(3), lowerSkill.on(5)]
        case 4:    plans = [pushSkill.on(1), pullSkill.on(2), lowerSkill.on(4), coreSkill.on(5)]
        case 5:    plans = [pushSkill.on(1), pullSkill.on(2), lowerSkill.on(3), coreSkill.on(5), mobility.on(6)]
        default:   plans = [pushSkill.on(1), pullSkill.on(2), lowerSkill.on(3), coreSkill.on(4), upperSkill.on(5), mobility.on(6)]
        }
        guard rehab else { return plans }
        return plans.map { $0.kind == .skill ? $0.withRehabBlock(true).droppingAccessories(1) : $0 }
    }

    // MARK: Hyrox

    static func hyroxDays(_ days: Int, rehab: Bool) -> [DayPlan] {
        let intervals = DayPlan(1, "Run Intervals", kind: .conditioning, focus: .general, slots: [
            .p(.run(.intervals)), .a(.core)
        ])
        let strength = DayPlan(2, "Hyrox Strength", focus: .general, slots: [
            .p(.squat), .p(.hinge), .s(.horizontalPush), .s(.horizontalPull), .s(.carry), .a(.core)
        ])
        let strengthStations = DayPlan(3, "Hyrox Strength + Stations", focus: .general, slots: [
            .p(.squat), .p(.hinge), .s(.horizontalPush), .s(.horizontalPull), .s(.station), .s(.station)
        ])
        let compromised = DayPlan(3, "Compromised Run", kind: .conditioning, focus: .general, slots: [
            .p(.run(.compromised)), .s(.station), .s(.station)
        ])
        let stations = DayPlan(5, "Station Circuit", kind: .conditioning, focus: .general, slots: [
            .p(.station), .p(.station), .s(.station), .s(.station), .a(.station), .a(.core)
        ])
        let longRun = DayPlan(6, "Long Run + Carries", kind: .conditioning, focus: .general, slots: [
            .p(.run(.long)), .s(.carry), .a(.carry)
        ])
        let easy = DayPlan(4, "Easy Run", kind: .conditioning, focus: .general, slots: [
            .p(.run(.easy)), .a(.core)
        ])

        let plans: [DayPlan]
        switch days {
        case ...2: plans = [intervals.on(1), strengthStations.on(4)]
        case 3:    plans = [intervals.on(1), strengthStations.on(3), longRun.on(5)]
        case 4:    plans = [intervals.on(1), strength.on(2), stations.on(4), longRun.on(6)]
        case 5:    plans = [intervals.on(1), strength.on(2), compromised.on(3), stations.on(5), longRun.on(6)]
        default:   plans = [intervals.on(1), strength.on(2), compromised.on(3), easy.on(4), stations.on(5), longRun.on(6)]
        }
        guard rehab else { return plans }
        return plans.map { $0.kind == .strength ? $0.withRehabBlock(true) : $0 }
    }
}

// MARK: - Exercise classification helpers

extension Exercise {
    /// The catalog's own pattern string, lowercased.
    var rawPattern: String { movementPattern.lowercased() }

    /// Words that name the implement rather than the movement. Longer
    /// phrases first so "trap bar" goes before a bare "bar" could matter.
    private static let implementPhrases = [
        "resistance band", "smith machine", "cable machine", "trap bar", "hex bar", "ez bar",
        "barbell", "dumbbells", "dumbbell", "kettlebell", "cable", "machine", "landmine",
        "banded", "band", "bodyweight", "weighted", "trx", "with", "db", "kb",
    ]

    /// The movement without its implement: "Barbell Reverse Lunge", "Reverse
    /// Lunge" and "Reverse Lunge (Dumbbell)" are one movement, "Clock Lunge"
    /// is another. The planner uses it so a session never holds the same
    /// movement twice under different names.
    var movementKey: String {
        var key = name.lowercased()
        for mark in ["(", ")", "-", "–", "—", ",", "/"] {
            key = key.replacingOccurrences(of: mark, with: " ")
        }
        key = " " + key.split(separator: " ").joined(separator: " ") + " "
        for phrase in Self.implementPhrases {
            key = key.replacingOccurrences(of: " \(phrase) ", with: " ")
        }
        let trimmed = key.split(separator: " ").joined(separator: " ")
        // A name made only of implement words ("Cable Machine") keeps itself
        return trimmed.isEmpty ? name.lowercased() : trimmed
    }

    /// Overhead pressing, as opposed to horizontal pressing.
    var isVerticalPush: Bool {
        if rawPattern == "overhead_press" { return true }
        let n = name.lowercased()
        return ["overhead", "shoulder press", "military", "push press", "pike", "handstand",
                "arnold", "z press", "landmine press", "jerk", "thruster"].contains { n.contains($0) }
    }

    /// Pull-ups, chin-ups and pulldowns, as opposed to rows.
    var isVerticalPull: Bool {
        let n = name.lowercased()
        return ["pull-up", "pullup", "pull up", "chin-up", "chinup", "chin up", "pulldown", "pull-down", "pull down"]
            .contains { n.contains($0) }
    }

    /// Hanging leg and knee raises: filed as pulls, trained as core.
    var isHangingCore: Bool {
        pattern == .pull && primaryMuscleGroups.contains(.hipFlexors)
    }

    var isCarry: Bool {
        let n = name.lowercased()
        return rawPattern == "carry" || rawPattern == "loaded_carry" || n.contains("carry") || n.contains("farmer")
    }

    /// Bodyweight, or bodyweight plus a bar, bench, box, rings or band.
    var isCalisthenicsFriendly: Bool {
        equipment.allSatisfy { item in
            switch EquipmentAvailability.requirement(for: item) {
            case nil, .pullUpBar?, .bench?, .resistanceBands?: true
            default: false
            }
        }
    }

    /// Sled work, carries, swings, jumps and lunges: the functional
    /// stations of a Hyrox-style circuit. Rehab-flagged sled rows count.
    var isHyroxStation: Bool {
        guard pattern != .mobility, rawPattern != "mobility" else { return false }
        let n = name.lowercased()
        return ["sled", "wall ball", "farmer", "carry", "sandbag", "burpee", "broad jump", "box jump",
                "walking lunge", "kettlebell swing", "jump rope", "rower", "rowing", "ski erg", "step-up", "step up"]
            .contains { n.contains($0) }
    }
}
