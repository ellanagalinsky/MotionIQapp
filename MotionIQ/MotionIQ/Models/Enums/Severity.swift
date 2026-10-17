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

    /// Maps a 0–10 pain score to a severity tier.
    /// 0–3 = mild, 4–6 = moderate, 7–10 = severe.
    static func fromPainScore(_ score: Int) -> Severity {
        switch score {
        case 0...3: return .mild
        case 4...6: return .moderate
        default:    return .severe
        }
    }
}
