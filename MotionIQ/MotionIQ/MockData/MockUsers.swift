import Foundation

enum MockUsers {
    static let sampleUser = User(
        name: "Ellana",
        email: "ellana@example.com",
        experienceLevel: .intermediate,
        goals: [.strength, .hypertrophy],
        injuries: [
            Injury(bodyPart: .lowerBack, severity: .moderate, notes: "Herniated disc L4-L5")
        ],
        equipment: [.bodyweight, .barbell, .dumbbell, .cable, .bench, .rack, .pullUpBar]
    )
    
    static let beginnerUser = User(
        name: "Alex",
        email: "alex@example.com",
        experienceLevel: .beginner,
        goals: [.generalFitness, .weightLoss],
        injuries: [],
        equipment: [.bodyweight, .dumbbell, .resistanceBands]
    )
    
    static let advancedUser = User(
        name: "Jordan",
        email: "jordan@example.com",
        experienceLevel: .advanced,
        goals: [.strength, .sport],
        injuries: [
            Injury(bodyPart: .shoulderRight, severity: .mild, notes: "Minor rotator cuff strain"),
            Injury(bodyPart: .kneeLeft, severity: .mild, notes: "Occasional patellar tendon discomfort")
        ],
        equipment: Equipment.allCases.map { $0 }
    )
}
