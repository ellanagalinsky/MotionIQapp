import Foundation

struct Program: Codable, Identifiable, Equatable, Hashable {
    let id: UUID
    var name: String
    var lengthWeeks: ProgramLength
    var goal: Goal
    var weeklySplit: [WorkoutDay]
    var progressionScheme: ProgressionScheme
    var experienceLevel: ExperienceLevel
    var workouts: [Workout]
    var currentWeek: Int
    var createdAt: Date
    var isActive: Bool
    
    init(
        id: UUID = UUID(),
        name: String,
        lengthWeeks: ProgramLength = .eightWeeks,
        goal: Goal = .generalFitness,
        weeklySplit: [WorkoutDay] = [],
        progressionScheme: ProgressionScheme = ProgressionScheme(),
        experienceLevel: ExperienceLevel = .beginner,
        workouts: [Workout] = [],
        currentWeek: Int = 1,
        createdAt: Date = Date(),
        isActive: Bool = false
    ) {
        self.id = id
        self.name = name
        self.lengthWeeks = lengthWeeks
        self.goal = goal
        self.weeklySplit = weeklySplit
        self.progressionScheme = progressionScheme
        self.experienceLevel = experienceLevel
        self.workouts = workouts
        self.currentWeek = currentWeek
        self.createdAt = createdAt
        self.isActive = isActive
    }
    
    /// Workouts for a specific week
    func workouts(forWeek week: Int) -> [Workout] {
        workouts.filter { $0.weekNumber == week }
    }
    
    /// Overall completion percentage
    var completionPercentage: Double {
        guard !workouts.isEmpty else { return 0 }
        let completed = workouts.filter(\.isCompleted).count
        return Double(completed) / Double(workouts.count)
    }
}

struct ProgressionScheme: Codable, Equatable, Hashable {
    var type: ProgressionType
    var weeklyVolumeIncrease: Double // percentage
    var deloadFrequency: Int // every N weeks
    
    init(
        type: ProgressionType = .linear,
        weeklyVolumeIncrease: Double = 5.0,
        deloadFrequency: Int = 6
    ) {
        self.type = type
        self.weeklyVolumeIncrease = weeklyVolumeIncrease
        self.deloadFrequency = deloadFrequency
    }
}

enum ProgressionType: String, Codable, CaseIterable, Identifiable, Hashable {
    case linear
    case undulating
    case block
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .linear: "Linear"
        case .undulating: "Undulating"
        case .block: "Block"
        }
    }
    
    var description: String {
        switch self {
        case .linear: "Double progression: fill the rep range, then add load; sets build over the block"
        case .undulating: "Vary load and reps across the week"
        case .block: "Focus on one quality per training block"
        }
    }
}
