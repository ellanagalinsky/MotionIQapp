import SwiftUI

enum Severity: String, Codable, CaseIterable, Identifiable, Hashable {
    case mild
    case moderate
    case severe
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .mild: "Mild"
        case .moderate: "Moderate"
        case .severe: "Severe"
        }
    }
    
    var description: String {
        switch self {
        case .mild: "Minor discomfort, can train with modifications"
        case .moderate: "Noticeable pain, needs significant exercise modifications"
        case .severe: "Significant limitation, avoid loading this area"
        }
    }
    
    var color: Color {
        switch self {
        case .mild: MIQColors.severityMild
        case .moderate: MIQColors.severityModerate
        case .severe: MIQColors.severitySevere
        }
    }
    
    var icon: String {
        switch self {
        case .mild: "exclamationmark.circle"
        case .moderate: "exclamationmark.triangle"
        case .severe: "xmark.octagon"
        }
    }
}
