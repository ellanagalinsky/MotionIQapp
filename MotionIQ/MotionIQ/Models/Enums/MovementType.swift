import Foundation

enum MovementType: String, Codable, CaseIterable, Identifiable, Hashable {
    case compound
    case isolation
    case cardio
    case mobility
    case rehab
    case plyometric
    case isometric
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .compound: "Compound"
        case .isolation: "Isolation"
        case .cardio: "Cardio"
        case .mobility: "Mobility"
        case .rehab: "Rehab"
        case .plyometric: "Plyometric"
        case .isometric: "Isometric"
        }
    }
    
    var description: String {
        switch self {
        case .compound: "Multi-joint movements targeting multiple muscle groups"
        case .isolation: "Single-joint movements targeting one muscle"
        case .cardio: "Cardiovascular endurance training"
        case .mobility: "Range of motion and flexibility work"
        case .rehab: "Rehabilitative and corrective exercises"
        case .plyometric: "Explosive power and speed training"
        case .isometric: "Static hold exercises"
        }
    }
}
