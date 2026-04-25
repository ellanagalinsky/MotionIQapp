import Foundation

struct User: Codable, Identifiable, Equatable, Hashable {
    let id: UUID
    var name: String
    var email: String
    var experienceLevel: ExperienceLevel
    var goals: [Goal]
    var injuries: [Injury]
    var equipment: [Equipment]
    var createdAt: Date
    var updatedAt: Date
    
    init(
        id: UUID = UUID(),
        name: String,
        email: String = "",
        experienceLevel: ExperienceLevel = .beginner,
        goals: [Goal] = [],
        injuries: [Injury] = [],
        equipment: [Equipment] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.email = email
        self.experienceLevel = experienceLevel
        self.goals = goals
        self.injuries = injuries
        self.equipment = equipment
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
