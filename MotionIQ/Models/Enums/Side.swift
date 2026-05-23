import Foundation

enum Side: String, Codable, CaseIterable, Identifiable, Hashable {
    case left
    case right
    case both
    case center
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .left: "Left"
        case .right: "Right"
        case .both: "Both Sides"
        case .center: "Center"
        }
    }
}
