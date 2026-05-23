import Foundation

enum Goal: String, Codable, CaseIterable, Identifiable, Hashable {
    case strength
    case hypertrophy
    case endurance
    case weightLoss = "weight_loss"
    case mobility
    case sport
    case generalFitness = "general_fitness"
    case rehabilitation
    case rehabStrength = "rehab_strength"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .strength: "Strength"
        case .hypertrophy: "Muscle Growth"
        case .endurance: "Endurance"
        case .weightLoss: "Weight Loss"
        case .mobility: "Mobility"
        case .sport: "Sport Performance"
        case .generalFitness: "General Fitness"
        case .rehabilitation: "Rehabilitation"
        case .rehabStrength: "Rehab + Strength"
        }
    }

    var description: String {
        switch self {
        case .strength: "Build maximal strength and power"
        case .hypertrophy: "Maximize muscle size and definition"
        case .endurance: "Improve stamina and cardiovascular fitness"
        case .weightLoss: "Optimize body composition and fat loss"
        case .mobility: "Enhance flexibility and range of motion"
        case .sport: "Train for athletic performance"
        case .generalFitness: "Well-rounded health and fitness"
        case .rehabilitation: "Recover from injury safely"
        case .rehabStrength: "Rehab your injury while building strength"
        }
    }

    var icon: String {
        switch self {
        case .strength: "dumbbell"
        case .hypertrophy: "figure.strengthtraining.traditional"
        case .endurance: "heart.circle"
        case .weightLoss: "flame"
        case .mobility: "figure.flexibility"
        case .sport: "sportscourt"
        case .generalFitness: "figure.mixed.cardio"
        case .rehabilitation: "cross.circle"
        case .rehabStrength: "figure.strengthtraining.functional"
        }
    }

    /// Maps to the `TrainingGoal` used by `WorkoutGenerator`.
    var trainingGoal: TrainingGoal {
        switch self {
        case .strength:        .strength
        case .hypertrophy:     .hypertrophy
        case .endurance:       .conditioning
        case .weightLoss:      .conditioning
        case .mobility:        .rehab
        case .sport:           .strength
        case .generalFitness:  .hypertrophy
        case .rehabilitation:  .rehab
        case .rehabStrength:   .rehabStrength
        }
    }
}
