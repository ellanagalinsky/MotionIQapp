import Foundation

/// What the person feels, in their words. Stored on the injury so the daily
/// check-in can ask about the same things later.
enum InjurySymptom: String, CaseIterable, Codable, Identifiable {
    case painAtRest = "pain_at_rest"
    case painWithMovement = "pain_with_movement"
    case stiffness
    case swelling
    case weakness
    case numbnessTingling = "numbness_tingling"
    case instability
    case clickingLocking = "clicking_locking"
    case limitedRange = "limited_range"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .painAtRest:        "Pain at rest"
        case .painWithMovement:  "Pain when I move"
        case .stiffness:         "Stiffness"
        case .swelling:          "Swelling"
        case .weakness:          "Weakness"
        case .numbnessTingling:  "Numbness or tingling"
        case .instability:       "Gives way or feels unstable"
        case .clickingLocking:   "Clicking or locking"
        case .limitedRange:      "Can't move it fully"
        }
    }
}
