import Foundation

/// When an injury started, as the person answers it.
///
/// The rehab phase reads the injury's age: under two weeks is acute, two to
/// six is subacute, and from six weeks loading builds back up
/// (`RehabPhaseEngine.phase`). Without this answer every injury counted as
/// brand new on the day it was entered, so a knee that had been sore for a
/// year was held to acute rules for a fortnight. The choices are cut at the
/// engine's own thresholds; each one places the start in the middle of its
/// window, and `Injury.dateReported` carries that date.
enum InjuryOnset: String, CaseIterable, Identifiable {
    case lastTwoWeeks
    case twoToSixWeeks
    case sixWeeksToThreeMonths
    case overThreeMonths

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lastTwoWeeks:          "In the last 2 weeks"
        case .twoToSixWeeks:         "2 to 6 weeks ago"
        case .sixWeeksToThreeMonths: "6 weeks to 3 months ago"
        case .overThreeMonths:       "More than 3 months ago"
        }
    }

    /// How many days back the injury is taken to have started.
    var daysAgo: Int {
        switch self {
        case .lastTwoWeeks:          7
        case .twoToSixWeeks:         28
        case .sixWeeksToThreeMonths: 63
        case .overThreeMonths:       180
        }
    }

    /// The start date this answer stands for.
    func date(from now: Date = Date()) -> Date {
        now.addingTimeInterval(-Double(daysAgo) * 86_400)
    }

    /// The answer that matches an injury which started on `started`.
    init(started: Date, now: Date = Date()) {
        let days = now.timeIntervalSince(started) / 86_400
        switch days {
        case ..<14: self = .lastTwoWeeks
        case ..<42: self = .twoToSixWeeks
        case ..<91: self = .sixWeeksToThreeMonths
        default:    self = .overThreeMonths
        }
    }
}

extension Injury {
    /// When this injury started, as one of the four answers.
    var onset: InjuryOnset { InjuryOnset(started: dateReported) }
}
