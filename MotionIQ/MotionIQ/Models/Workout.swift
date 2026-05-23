import Foundation

struct Workout: Codable, Identifiable, Equatable, Hashable {
    let id: UUID
    var programId: UUID
    var weekNumber: Int
    var dayNumber: Int
    var name: String
    var exercises: [WorkoutExercise]
    var estimatedDuration: Int // minutes
    var isCompleted: Bool
    var completedAt: Date?
    var isFavorite: Bool
    var isCustom: Bool

    init(
        id: UUID = UUID(),
        programId: UUID = UUID(),
        weekNumber: Int = 1,
        dayNumber: Int = 1,
        name: String,
        exercises: [WorkoutExercise] = [],
        estimatedDuration: Int = 60,
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        isFavorite: Bool = false,
        isCustom: Bool = false
    ) {
        self.id = id
        self.programId = programId
        self.weekNumber = weekNumber
        self.dayNumber = dayNumber
        self.name = name
        self.exercises = exercises
        self.estimatedDuration = estimatedDuration
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.isFavorite = isFavorite
        self.isCustom = isCustom
    }
}

struct WorkoutExercise: Codable, Identifiable, Equatable, Hashable {
    let id: UUID
    var exercise: Exercise
    var sets: Int
    var reps: String // "8-12" or "30 sec" or "AMRAP"
    var restSeconds: Int
    var notes: String?
    var order: Int
    
    init(
        id: UUID = UUID(),
        exercise: Exercise,
        sets: Int = 3,
        reps: String = "8-12",
        restSeconds: Int = 90,
        notes: String? = nil,
        order: Int = 0
    ) {
        self.id = id
        self.exercise = exercise
        self.sets = sets
        self.reps = reps
        self.restSeconds = restSeconds
        self.notes = notes
        self.order = order
    }
}

struct WorkoutDay: Codable, Equatable, Hashable {
    var dayOfWeek: Int // 1 = Monday
    var workoutType: String
    var isRestDay: Bool
    
    var dayName: String {
        switch dayOfWeek {
        case 1: "Monday"
        case 2: "Tuesday"
        case 3: "Wednesday"
        case 4: "Thursday"
        case 5: "Friday"
        case 6: "Saturday"
        case 7: "Sunday"
        default: "Day \(dayOfWeek)"
        }
    }
}
