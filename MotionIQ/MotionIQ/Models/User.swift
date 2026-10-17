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
    /// Exercises the user flagged as painful; each suppresses that exercise
    /// for `PainReport.suppressionDays` after `reportedAt`.
    var painReports: [PainReport]

    init(
        id: UUID = UUID(),
        name: String,
        email: String = "",
        experienceLevel: ExperienceLevel = .beginner,
        goals: [Goal] = [],
        injuries: [Injury] = [],
        equipment: [Equipment] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        painReports: [PainReport] = []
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
        self.painReports = painReports
    }

    // MARK: - Codable (painReports is absent in profiles saved before it existed)

    enum CodingKeys: CodingKey {
        case id, name, email, experienceLevel, goals, injuries, equipment,
             createdAt, updatedAt, painReports
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        email = try c.decode(String.self, forKey: .email)
        experienceLevel = try c.decode(ExperienceLevel.self, forKey: .experienceLevel)
        goals = try c.decode([Goal].self, forKey: .goals)
        injuries = try c.decode([Injury].self, forKey: .injuries)
        equipment = try c.decode([Equipment].self, forKey: .equipment)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        painReports = try c.decodeIfPresent([PainReport].self, forKey: .painReports) ?? []
    }

    /// Pain reports whose 2-week suppression window is still open.
    var activePainReports: [PainReport] {
        painReports.filter(\.isActive)
    }

    var suppressedExerciseIDs: Set<UUID> {
        Set(activePainReports.map(\.exerciseId))
    }
}
