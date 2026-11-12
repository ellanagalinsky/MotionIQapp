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
    /// Sessions per week the person asked for. Nil on programs built before
    /// schedules existed.
    var daysPerWeek: Int?
    /// Target session length in minutes.
    var sessionMinutes: Int?
    /// When the program was started. Weeks advance by calendar from here.
    var startedAt: Date?
    /// 2 = built by the slot planner: days carry an explicit focus and
    /// `dayNumber` is the day of the week, so no name-based repair applies.
    /// 3 = also keeps the planner's advice (`coachNote`) apart from the
    /// person's own notes, so a re-plan can carry the notes forward.
    var plannerVersion: Int?
    /// What the planner read from the person's injuries when it last planned
    /// this programme (see `ProgramReplanner.signature`). When the injuries
    /// no longer match it, the sessions not yet done are re-planned.
    var injurySignature: String?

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
        isActive: Bool = false,
        daysPerWeek: Int? = nil,
        sessionMinutes: Int? = nil,
        startedAt: Date? = nil,
        plannerVersion: Int? = nil,
        injurySignature: String? = nil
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
        self.daysPerWeek = daysPerWeek
        self.sessionMinutes = sessionMinutes
        self.startedAt = startedAt
        self.plannerVersion = plannerVersion
        self.injurySignature = injurySignature
    }

    /// Built by the slot planner (see `plannerVersion`).
    var isPlanned: Bool { (plannerVersion ?? 1) >= 2 }

    /// The week the calendar says the person is in, from `startedAt`.
    /// Nil before the program is started.
    func calendarWeek(on date: Date = Date()) -> Int? {
        guard let startedAt else { return nil }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: startedAt), to: calendar.startOfDay(for: date)
        ).day ?? 0
        return min(lengthWeeks.rawValue, max(1, days / 7 + 1))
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

/// How often and how long the person can train. Chosen in the program
/// builder; defaults follow experience level.
struct TrainingSchedule: Equatable, Hashable {
    var daysPerWeek: Int
    var sessionMinutes: Int

    static let dayOptions = [3, 4, 5]
    static let minuteOptions = [30, 45, 60, 75]

    static func suggested(for level: ExperienceLevel) -> TrainingSchedule {
        switch level {
        case .beginner:     TrainingSchedule(daysPerWeek: 3, sessionMinutes: 45)
        case .intermediate: TrainingSchedule(daysPerWeek: 4, sessionMinutes: 60)
        case .advanced:     TrainingSchedule(daysPerWeek: 5, sessionMinutes: 60)
        case .elite:        TrainingSchedule(daysPerWeek: 5, sessionMinutes: 75)
        }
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
