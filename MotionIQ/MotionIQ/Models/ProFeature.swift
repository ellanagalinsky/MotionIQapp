import Foundation

/// What MotionIQ Pro adds to the free app.
///
/// This file is the whole definition of the paid version: what the free app
/// includes (`ProLimits`) and what the purchase screen lists (`ProFeature`).
/// To move something between Free and Pro, change it here.
///
/// One rule is not up for change: safety is never paid. Injury restrictions,
/// the flare-up rule, the see-a-clinician notices, re-planning when an
/// injury changes, logging and saving are the same for everyone, and a load
/// the planner wants held or lowered is always shown
/// (`ProLimits.visibleLoad`).
///
/// The purchase screen lists these cases and nothing else, so it can only
/// promise what the app does today. Add a case when a Pro feature ships
/// (video form checks are next), not before: Apple rejects a purchase
/// screen that advertises something the app does not have.
enum ProFeature: String, CaseIterable, Identifiable {
    case programTypes
    case longPrograms
    case morePrograms
    case loadProgression

    var id: String { rawValue }

    var title: String {
        switch self {
        case .programTypes:    "All \(Goal.programOptions.count) programs"
        case .longPrograms:    "Longer programs"
        case .morePrograms:    "Up to \(ProLimits.proActivePrograms) programs at once"
        case .loadProgression: "Your next load, worked out"
        }
    }

    var detail: String {
        switch self {
        case .programTypes:
            let paid = Goal.programOptions.filter { !ProLimits.isFree($0) }.map(\.displayName)
            return "\(paid.formatted(.list(type: .and))), on top of the free programs."
        case .longPrograms:
            let paid = ProgramLength.allCases.filter { !ProLimits.isFree($0) }.map { "\($0.rawValue)" }
            return "\(paid.formatted(.list(type: .and))) weeks, for a full training cycle. Free programs run up to \(ProLimits.freeMaxWeeks) weeks."
        case .morePrograms:
            return "Run rehab next to your strength work. The free app runs one program at a time."
        case .loadProgression:
            return "After each session, what to lift next time and why. The free app shows a load when it should hold or come down."
        }
    }

    var icon: String {
        switch self {
        case .programTypes:    "square.grid.2x2.fill"
        case .longPrograms:    "calendar"
        case .morePrograms:    "square.stack.3d.up.fill"
        case .loadProgression: "chart.line.uptrend.xyaxis"
        }
    }

    /// What the purchase screen opens with when this is what the person
    /// just reached for.
    var prompt: String {
        switch self {
        case .programTypes:    "That program is part of Pro."
        case .longPrograms:    "Longer programs are part of Pro."
        case .morePrograms:    "More than one program at a time is part of Pro."
        case .loadProgression: "Load recommendations are part of Pro."
        }
    }
}

/// What the free app includes.
enum ProLimits {

    /// The programs the free app builds. Both work around injuries exactly
    /// as the paid ones do. The gentle ramp is free on purpose: it is the
    /// safest place for someone coming back from time off to start.
    static let freeProgramTypes: Set<Goal> = [.strength, .returnToWorkout]

    /// The longest program the free app builds, in weeks.
    static let freeMaxWeeks = 8

    /// Programs that can run at the same time.
    static let freeActivePrograms = 1
    static let proActivePrograms = 4

    static func isFree(_ goal: Goal) -> Bool {
        freeProgramTypes.contains(goal)
    }

    static func isFree(_ length: ProgramLength) -> Bool {
        length.rawValue <= freeMaxWeeks
    }

    static func maxActivePrograms(isPro: Bool) -> Int {
        isPro ? proActivePrograms : freeActivePrograms
    }

    /// What stands between this person and building a program of this type
    /// and length. Nil when they can build it.
    ///
    /// Only new programs are checked. A program someone already has keeps
    /// running, and keeps being re-planned around their injuries, whatever
    /// happens to their subscription.
    static func lock(goal: Goal?, length: ProgramLength?, isPro: Bool) -> ProFeature? {
        guard !isPro else { return nil }
        if let goal, !isFree(goal) { return .programTypes }
        if let length, !isFree(length) { return .longPrograms }
        return nil
    }

    /// The recommended load a person is shown for an exercise, in pounds.
    ///
    /// Pro shows every recommendation. The free app shows one only when it
    /// is no heavier than the last weight the person logged for that
    /// exercise: a hold or a drop is the planner being careful, and being
    /// careful is not a paid feature. An increase, or a first estimate for
    /// a lift with no history, is the coaching Pro pays for.
    ///
    /// When this hides a recommendation the set tracker starts on the last
    /// logged weight instead, which is never more than the recommendation.
    static func visibleLoad(recommended: Double?, lastLogged: Double?, isPro: Bool) -> Double? {
        guard let recommended else { return nil }
        if isPro { return recommended }
        guard let lastLogged, lastLogged > 0 else { return nil }
        return recommended <= lastLogged ? recommended : nil
    }
}
