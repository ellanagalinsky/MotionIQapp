import Foundation

enum BodySide: String, CaseIterable, Identifiable, Hashable, Codable {
    case left
    case right
    case both

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .left:  "Left"
        case .right: "Right"
        case .both:  "Both"
        }
    }
}
