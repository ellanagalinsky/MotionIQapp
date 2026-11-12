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
    /// The person's own note on this exercise. The planner's advice and the
    /// load decision have their own fields below, so neither can overwrite
    /// what the person typed, and logging a weight cannot erase injury advice.
    var notes: String?
    var order: Int

    /// Prescribed working weight in pounds. Nil = bodyweight/band exercise
    /// or a fresh exercise with no history. Driven by ProgressiveOverloadService
    /// from the user's logged sessions in user_exercise_logs.
    var prescribedWeightLbs: Double?

    /// Optional RPE target (1–10). Used by Elite/wave-loading prescriptions
    /// where intensity is anchored to perceived exertion instead of % 1RM.
    var targetRPE: Int?

    /// Movement tempo: eccentric-pause-concentric-top in seconds.
    /// e.g. "3-1-1-0" = 3s lower, 1s pause, 1s lift, 0s top.
    /// For rehab: "slow eccentric", "isometric hold", etc.
    var tempo: String?

    /// Advice from the planner for this lift: how to modify it around an
    /// injury, the easier version to use while healing, or the rehab
    /// protocol it comes from. Rewritten when the programme is re-planned.
    var coachNote: String?

    /// What the last logged session means for the load ("Up from 60 kg:
    /// every set hit 8 reps"). Written by the double-progression rule.
    var loadNote: String?

    init(
        id: UUID = UUID(),
        exercise: Exercise,
        sets: Int = 3,
        reps: String = "8-12",
        restSeconds: Int = 90,
        notes: String? = nil,
        order: Int = 0,
        prescribedWeightLbs: Double? = nil,
        targetRPE: Int? = nil,
        tempo: String? = nil,
        coachNote: String? = nil,
        loadNote: String? = nil
    ) {
        self.id = id
        self.exercise = exercise
        self.sets = sets
        self.reps = reps
        self.restSeconds = restSeconds
        self.notes = notes
        self.order = order
        self.prescribedWeightLbs = prescribedWeightLbs
        self.targetRPE = targetRPE
        self.tempo = tempo
        self.coachNote = coachNote
        self.loadNote = loadNote
    }

    /// Codable backward-compat — older payloads won't have the weight fields.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.exercise = try c.decode(Exercise.self, forKey: .exercise)
        self.sets = try c.decode(Int.self, forKey: .sets)
        self.reps = try c.decode(String.self, forKey: .reps)
        self.restSeconds = try c.decode(Int.self, forKey: .restSeconds)
        self.notes = try c.decodeIfPresent(String.self, forKey: .notes)
        self.order = try c.decode(Int.self, forKey: .order)
        self.prescribedWeightLbs = try c.decodeIfPresent(Double.self, forKey: .prescribedWeightLbs)
        self.targetRPE = try c.decodeIfPresent(Int.self, forKey: .targetRPE)
        self.tempo = try c.decodeIfPresent(String.self, forKey: .tempo)
        self.coachNote = try c.decodeIfPresent(String.self, forKey: .coachNote)
        self.loadNote = try c.decodeIfPresent(String.self, forKey: .loadNote)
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
