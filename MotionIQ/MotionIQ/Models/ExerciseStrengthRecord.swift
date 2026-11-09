import Foundation

/// Per-exercise weight memory across all programs. Persisted to the
/// Supabase `user_strength_profile` table so loads carry over between
/// programs — users never have to re-enter their weights.
struct ExerciseStrengthRecord: Codable, Equatable, Hashable {
    let exerciseId: UUID

    /// All-time personal best working weight (lbs).
    var personalBestWeight: Double

    /// Most recent working weight used (lbs).
    var lastUsedWeight: Double

    /// Reps performed in the last set (raw, not the prescribed range).
    var lastUsedReps: Int

    /// Sets completed in the most recent session.
    var lastUsedSets: Int

    /// Lifetime sessions logged for this exercise.
    var totalSessions: Int

    /// Rolling average of RPE across the last 5 sessions. Nil if user
    /// hasn't been logging RPE yet.
    var averageRPE: Double?

    /// Last 5 pain readings (0–10). Used by the rehab progression rules:
    /// if any recent value > 3, freeze auto-increments and flag for PT review.
    var painHistory: [Double]

    /// Timestamp of the most recent log entry.
    var lastPerformedAt: Date?

    /// Sessions in a row where a working set fell below the prescribed rep
    /// range. Double progression drops the load on the second miss, not the
    /// first (one bad day is noise). Optional so records saved before the
    /// field existed still decode.
    var shortSessionStreak: Int?

    /// Estimated 1RM via Epley: weight × (1 + reps/30).
    /// Returns nil if no usable data yet.
    var estimated1RM: Double? {
        guard lastUsedReps > 0 && lastUsedWeight > 0 else { return nil }
        return lastUsedWeight * (1.0 + Double(lastUsedReps) / 30.0)
    }

    /// True if any of the last 3 pain values exceed 3 — auto-progression
    /// should pause and the user should be flagged for review.
    var requiresPTReview: Bool {
        painHistory.suffix(3).contains { $0 > 3 }
    }

    init(
        exerciseId: UUID,
        personalBestWeight: Double = 0,
        lastUsedWeight: Double = 0,
        lastUsedReps: Int = 0,
        lastUsedSets: Int = 0,
        totalSessions: Int = 0,
        averageRPE: Double? = nil,
        painHistory: [Double] = [],
        lastPerformedAt: Date? = nil
    ) {
        self.exerciseId = exerciseId
        self.personalBestWeight = personalBestWeight
        self.lastUsedWeight = lastUsedWeight
        self.lastUsedReps = lastUsedReps
        self.lastUsedSets = lastUsedSets
        self.totalSessions = totalSessions
        self.averageRPE = averageRPE
        self.painHistory = painHistory
        self.lastPerformedAt = lastPerformedAt
    }
}

/// One performed set — what gets POSTed to user_exercise_logs.
struct ExerciseSetLog: Codable, Identifiable {
    let id: UUID
    let exerciseId: UUID
    let workoutId: UUID
    let setNumber: Int
    let repsCompleted: Int
    /// Working weight in lbs. Nil for bodyweight / band / time-based work.
    let weightUsedLbs: Double?
    let rpe: Int?
    /// Subjective pain DURING the set (0–10). Gates auto-progression and
    /// drives rehab phase advancement.
    let painDuring: Double?
    let loggedAt: Date

    init(
        id: UUID = UUID(),
        exerciseId: UUID,
        workoutId: UUID,
        setNumber: Int,
        repsCompleted: Int,
        weightUsedLbs: Double? = nil,
        rpe: Int? = nil,
        painDuring: Double? = nil,
        loggedAt: Date = Date()
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.workoutId = workoutId
        self.setNumber = setNumber
        self.repsCompleted = repsCompleted
        self.weightUsedLbs = weightUsedLbs
        self.rpe = rpe
        self.painDuring = painDuring
        self.loggedAt = loggedAt
    }
}
