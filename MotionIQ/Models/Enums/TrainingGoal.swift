import Foundation

enum TrainingGoal: String, CaseIterable, Identifiable, Hashable {
    case strength
    case hypertrophy
    case rehab
    case conditioning

    var id: String { rawValue }
}
