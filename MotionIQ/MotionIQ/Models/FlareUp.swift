import Foundation

/// One flare-up reported at the end of a workout: which injury, which exercise
/// set it off, and the muscles that exercise works. For `restDays` after the
/// report the program keeps out that exercise, anything that works the same
/// primary muscles, and anything contraindicated for the injury.
struct FlareUp: Codable, Identifiable, Equatable, Hashable {
    static let restDays = 14

    let id: UUID
    /// The injury it set off; nil when the person wasn't sure which.
    let injuryId: UUID?
    let injuryName: String
    let exerciseId: UUID
    let exerciseName: String
    /// The exercise's muscles, kept with the report so the rule still holds
    /// if the catalog changes.
    let primaryMuscles: [String]
    let secondaryMuscles: [String]
    /// 0–10 during the exercise.
    let painLevel: Int
    let workoutId: UUID?
    let reportedAt: Date
    var note: String?
    /// Set when the person ends the rest period early.
    var clearedAt: Date?

    init(
        id: UUID = UUID(),
        injuryId: UUID?,
        injuryName: String,
        exercise: Exercise,
        painLevel: Int,
        workoutId: UUID?,
        reportedAt: Date = Date(),
        note: String? = nil
    ) {
        self.id = id
        self.injuryId = injuryId
        self.injuryName = injuryName
        self.exerciseId = exercise.id
        self.exerciseName = exercise.name
        self.primaryMuscles = exercise.primaryMuscles.map { $0.lowercased() }
        self.secondaryMuscles = exercise.secondaryMuscles.map { $0.lowercased() }
        self.painLevel = painLevel
        self.workoutId = workoutId
        self.reportedAt = reportedAt
        self.note = note
    }

    var restUntil: Date {
        Calendar.current.date(byAdding: .day, value: Self.restDays, to: reportedAt) ?? reportedAt
    }

    var isActive: Bool { clearedAt == nil && Date() < restUntil }

    var daysRemaining: Int {
        max(0, Calendar.current.dateComponents([.day], from: Date(), to: restUntil).day ?? 0)
    }

    /// "quadriceps, glutes" for labels.
    var primaryMusclesLabel: String {
        primaryMuscles.map { $0.replacingOccurrences(of: "_", with: " ") }.joined(separator: ", ")
    }
}

/// What the end-of-workout question collects for one exercise.
struct FlareReport: Equatable {
    let exerciseId: UUID
    let painLevel: Int
    let injuryId: UUID?
    let note: String?
}
