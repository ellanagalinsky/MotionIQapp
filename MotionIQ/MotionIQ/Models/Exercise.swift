import Foundation

struct Exercise: Codable, Identifiable, Equatable, Hashable {
    let id: UUID
    var name: String
    var category: String
    var movementPattern: String
    var movementTags: [String]
    var primaryMuscles: [String]
    var secondaryMuscles: [String]
    var equipment: [String]
    var difficulty: String
    var unilateral: Bool
    var impactLevel: String
    var spinalLoad: String
    var contraindications: [String]
    var injuryTags: [String]
    var videoURL: String
    var isRehab: Bool
    var isPrehab: Bool

    init(
        id: UUID = UUID(),
        name: String,
        category: String = "",
        movementPattern: String = "",
        movementTags: [String] = [],
        primaryMuscles: [String] = [],
        secondaryMuscles: [String] = [],
        equipment: [String] = ["Bodyweight"],
        difficulty: String = "Beginner",
        unilateral: Bool = false,
        impactLevel: String = "Low",
        spinalLoad: String = "Low",
        contraindications: [String] = [],
        injuryTags: [String] = [],
        videoURL: String = "",
        isRehab: Bool = false,
        isPrehab: Bool = false
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.movementPattern = movementPattern
        self.movementTags = movementTags
        self.primaryMuscles = primaryMuscles
        self.secondaryMuscles = secondaryMuscles
        self.equipment = equipment
        self.difficulty = difficulty
        self.unilateral = unilateral
        self.impactLevel = impactLevel
        self.spinalLoad = spinalLoad
        self.contraindications = contraindications
        self.injuryTags = injuryTags
        self.videoURL = videoURL
        self.isRehab = isRehab
        self.isPrehab = isPrehab
    }
    
    // MARK: - Typed Relationships
    
    /// The movement pattern as a typed enum.
    var pattern: MovementPattern {
        MovementPattern.from(movementPattern)
    }
    
    /// Primary muscles resolved to typed MuscleGroup values.
    /// Maps the granular JSON muscle names (e.g. "Anterior Deltoid") to their
    /// canonical MuscleGroup (e.g. .shoulders).
    var primaryMuscleGroups: [MuscleGroup] {
        let groups = primaryMuscles.compactMap { MuscleGroup.from($0) }
        return Array(Set(groups)).sorted { $0.displayName < $1.displayName }
    }
    
    /// Secondary muscles resolved to typed MuscleGroup values.
    var secondaryMuscleGroups: [MuscleGroup] {
        let groups = secondaryMuscles.compactMap { MuscleGroup.from($0) }
        return Array(Set(groups)).sorted { $0.displayName < $1.displayName }
    }
    
    /// All muscle groups involved (primary + secondary), deduplicated.
    var allMuscleGroups: [MuscleGroup] {
        let all = Set(primaryMuscleGroups + secondaryMuscleGroups)
        return Array(all).sorted { $0.displayName < $1.displayName }
    }
    
    /// Body regions on the front diagram that this exercise targets.
    var frontBodyParts: [BodyPart] {
        let parts = allMuscleGroups.flatMap(\.frontBodyParts)
        return Array(Set(parts))
    }
    
    /// Body regions on the back diagram that this exercise targets.
    var backBodyParts: [BodyPart] {
        let parts = allMuscleGroups.flatMap(\.backBodyParts)
        return Array(Set(parts))
    }
    
    /// Whether this exercise is a compound movement.
    var isCompound: Bool { movementTags.contains("compound") }
    
    /// Whether this exercise is an isolation movement.
    var isIsolation: Bool { movementTags.contains("isolation") }
    
    /// Whether this exercise is isometric (static hold).
    var isIsometric: Bool { movementTags.contains("isometric") }
}
