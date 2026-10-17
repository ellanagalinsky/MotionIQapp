import Foundation

/// A user's report that an exercise caused pain or discomfort. The exercise
/// is hidden from programs and workouts until `suppressedUntil` passes.
struct PainReport: Codable, Identifiable, Equatable, Hashable {
    static let suppressionDays = 14

    let id: UUID
    let exerciseId: UUID
    let exerciseName: String
    /// 1–10 pain/discomfort level reported by the user.
    var painLevel: Int
    var note: String?
    let reportedAt: Date

    init(
        id: UUID = UUID(),
        exerciseId: UUID,
        exerciseName: String,
        painLevel: Int,
        note: String? = nil,
        reportedAt: Date = Date()
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.exerciseName = exerciseName
        self.painLevel = painLevel
        self.note = note
        self.reportedAt = reportedAt
    }

    var suppressedUntil: Date {
        Calendar.current.date(byAdding: .day, value: Self.suppressionDays, to: reportedAt) ?? reportedAt
    }

    var isActive: Bool { Date() < suppressedUntil }

    var daysRemaining: Int {
        max(0, Calendar.current.dateComponents([.day], from: Date(), to: suppressedUntil).day ?? 0)
    }
}
