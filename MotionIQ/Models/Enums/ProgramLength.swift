import Foundation

enum ProgramLength: Int, Codable, CaseIterable, Identifiable, Hashable {
    case fourWeeks = 4
    case eightWeeks = 8
    case twelveWeeks = 12
    case sixteenWeeks = 16
    
    var id: Int { rawValue }
    
    var displayName: String {
        "\(rawValue) Weeks"
    }
    
    var description: String {
        switch self {
        case .fourWeeks: "Quick training block — great for a focused goal"
        case .eightWeeks: "Standard mesocycle — solid strength or hypertrophy gains"
        case .twelveWeeks: "Full training cycle — significant progress"
        case .sixteenWeeks: "Extended program — ideal for competition prep"
        }
    }
    
    var icon: String {
        switch self {
        case .fourWeeks: "4.circle"
        case .eightWeeks: "8.circle"
        case .twelveWeeks: "12.circle"
        case .sixteenWeeks: "16.circle"
        }
    }
}
