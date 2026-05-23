import Foundation

enum TrainingGoal: String, CaseIterable, Identifiable, Hashable {
    case strength
    case hypertrophy
    case rehab
    case conditioning
    case rehabStrength = "rehab_strength"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .strength:      "Strength"
        case .hypertrophy:   "Hypertrophy"
        case .rehab:         "Rehab"
        case .conditioning:  "Conditioning"
        case .rehabStrength: "Rehab + Strength"
        }
    }
}
