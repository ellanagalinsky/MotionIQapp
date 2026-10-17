import Foundation

enum ExperienceLevel: String, Codable, CaseIterable, Identifiable, Hashable {
    case beginner
    case intermediate
    case advanced
    case elite
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .beginner: "Beginner"
        case .intermediate: "Intermediate"
        case .advanced: "Advanced"
        case .elite: "Elite"
        }
    }
    
    var description: String {
        switch self {
        case .beginner: "New to structured training (0-1 years)"
        case .intermediate: "Consistent training experience (1-3 years)"
        case .advanced: "Significant training history (3-5+ years)"
        case .elite: "Competitive athlete or professional"
        }
    }
    
    var icon: String {
        switch self {
        case .beginner: "figure.walk"
        case .intermediate: "figure.run"
        case .advanced: "figure.strengthtraining.traditional"
        case .elite: "trophy"
        }
    }

    /// Numeric rank for comparison — used by Goal.isAvailable() to gate
    /// intermediate+ programs (athletic performance, return to sport).
    var rank: Int {
        switch self {
        case .beginner: 0
        case .intermediate: 1
        case .advanced: 2
        case .elite: 3
        }
    }
}
