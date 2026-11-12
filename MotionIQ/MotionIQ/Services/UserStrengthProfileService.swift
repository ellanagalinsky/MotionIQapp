import Foundation

/// In-memory + Supabase-backed weight memory across all the user's programs.
///
/// Source of truth:
///   - Per-set logs live in `user_exercise_logs` (write-only history)
///   - Aggregated weight + 1RM estimate per exercise lives in
///     `user_strength_profile` (read-and-update)
///
/// When a new program is generated, `ProgramAlgorithmService` calls
/// `prescription(for:)` to seed `WorkoutExercise.prescribedWeightLbs`.
/// After each session, `recordSet(...)` rolls the log forward and the
/// record's totals are upserted.
@Observable
final class UserStrengthProfileService {

    /// In-memory cache. Keyed by Exercise.id (the deterministic stable UUID).
    private(set) var records: [UUID: ExerciseStrengthRecord] = [:]

    private let userID: String
    private let supabase: SupabaseService.Type

    init(
        userID: String,
        supabase: SupabaseService.Type = SupabaseService.self
    ) {
        self.userID = userID
        self.supabase = supabase
    }

    // MARK: Reads

    func record(for exerciseID: UUID) -> ExerciseStrengthRecord? {
        records[exerciseID]
    }

    /// Returns the last-used weight, or nil if no data yet. Callers should
    /// fall back to a sensible default (e.g. a beginner barbell load) when nil.
    func lastWeight(for exerciseID: UUID) -> Double? {
        records[exerciseID]?.lastUsedWeight
    }

    /// Convenience for seeding a new program's prescribed weights.
    /// Returns nil for bodyweight / band exercises where weight doesn't apply.
    func prescription(for exercise: Exercise) -> Double? {
        guard exerciseAcceptsWeight(exercise) else { return nil }
        return records[exercise.id]?.lastUsedWeight
    }

    /// Starting weight for a lift in a new program, derived from history
    /// (e1RM scaled to the prescribed rep range) and rounded to a weight
    /// that can be loaded in the person's unit. Nil until the user has
    /// logged this lift once.
    func recommendedStartingLoad(for exercise: Exercise, prescribedReps: String, unit: WeightUnit = .pounds) -> Double? {
        guard exerciseAcceptsWeight(exercise) else { return nil }
        return ProgressiveOverloadService.startingLoad(
            for: exercise, prescribedReps: prescribedReps, record: records[exercise.id], unit: unit
        )
    }

    /// True if this exercise should carry a numeric weight prescription.
    /// Bodyweight and band-only exercises return false.
    func exerciseAcceptsWeight(_ exercise: Exercise) -> Bool {
        let items = exercise.equipment.map { $0.lowercased().replacingOccurrences(of: "_", with: " ") }
        guard !items.isEmpty else { return false }
        // Bodyweight, bands, bars you hang from, boxes, balls and cardio
        // machines carry no plate load to log
        let unloaded = ["bodyweight", "band", "towel", "cardio", "foam", "rings", "parallette", "box",
                        "bench", "rack", "pull up bar", "pull-up bar", "trx", "suspension", "bosu", "stability ball"]
        return items.contains { item in !unloaded.contains { item.contains($0) } }
    }

    // MARK: Bootstrap from Supabase

    /// Populates the in-memory `records` cache from `user_strength_profile`
    /// on first launch or after reinstall so progressive overload has history.
    func loadFromSupabase() async {
        guard let rows = try? await supabase.fetchStrengthProfile(userID: userID) else { return }
        for row in rows {
            // The table keys by the catalog's text id; the app keys by the
            // stable UUID derived from it.
            guard let idString = row[UserStrengthProfileColumns.exerciseId] as? String else { continue }
            let uuid = SupabaseService.stableUUID(from: idString)
            var record = records[uuid] ?? ExerciseStrengthRecord(exerciseId: uuid)
            if let lbs = row[UserStrengthProfileColumns.lastUsedLbs] as? Double, lbs > 0 {
                record.lastUsedWeight = lbs
            }
            if let best = row[UserStrengthProfileColumns.personalBestLbs] as? Double {
                record.personalBestWeight = max(record.personalBestWeight, best)
            }
            // reps are stored as text like "10,10,8"; the last set is the one that matters
            if let repsText = row[UserStrengthProfileColumns.lastUsedReps] as? String,
               let last = repsText.split(separator: ",").last, let reps = Int(last.trimmingCharacters(in: .whitespaces)) {
                record.lastUsedReps = reps
            }
            if let sets = row[UserStrengthProfileColumns.lastUsedSets] as? Int { record.lastUsedSets = sets }
            if let sessions = row[UserStrengthProfileColumns.totalSessions] as? Int { record.totalSessions = sessions }
            if let rpe = row[UserStrengthProfileColumns.averageRPE] as? Double { record.averageRPE = rpe }
            if let pain = row[UserStrengthProfileColumns.avgPainDuring] as? Double, record.painHistory.isEmpty {
                record.painHistory = [pain]
            }
            if let updated = row[UserStrengthProfileColumns.updatedAt] as? String {
                record.lastPerformedAt = ISO8601DateFormatter().date(from: updated)
            }
            records[uuid] = record
        }
        print("[StrengthProfile] Loaded \(records.count) exercise records from Supabase")
    }

    // MARK: Writes

    /// Rolls one set into the local strength record: last used load, personal
    /// best, rolling RPE and pain. The server copy is written per session by
    /// `AppState.completeWorkout` (one exercise-log row per exercise), and a
    /// database trigger keeps `user_strength_profile` in step with it.
    func recordSet(_ set: ExerciseSetLog) {
        // Update local aggregate
        var existing = records[set.exerciseId]
            ?? ExerciseStrengthRecord(exerciseId: set.exerciseId)

        if let weight = set.weightUsedLbs {
            existing.lastUsedWeight = weight
            if weight > existing.personalBestWeight {
                existing.personalBestWeight = weight
            }
        }
        existing.lastUsedReps = set.repsCompleted
        existing.lastUsedSets = max(existing.lastUsedSets, set.setNumber)
        // One session per workout, not per set: the first set opens it
        if set.setNumber == 1 { existing.totalSessions += 1 }
        existing.lastPerformedAt = set.loggedAt

        if let rpe = set.rpe {
            let prior = existing.averageRPE ?? Double(rpe)
            // Exponential moving average — recent sessions weighted higher
            existing.averageRPE = (prior * 0.7) + (Double(rpe) * 0.3)
        }
        if let pain = set.painDuring {
            existing.painHistory.append(pain)
            if existing.painHistory.count > 5 {
                existing.painHistory.removeFirst(existing.painHistory.count - 5)
            }
        }
        records[set.exerciseId] = existing
    }

    // MARK: Session outcome

    /// How many sessions in a row this lift has fallen short of its rep range.
    func shortSessionStreak(for exerciseID: UUID) -> Int {
        records[exerciseID]?.shortSessionStreak ?? 0
    }

    /// Records whether the session hit its rep range; the streak feeds the
    /// two-strike rule in `ProgressiveOverloadService`.
    func recordSessionOutcome(exerciseID: UUID, fellShort: Bool) {
        var record = records[exerciseID] ?? ExerciseStrengthRecord(exerciseId: exerciseID)
        record.shortSessionStreak = fellShort ? (record.shortSessionStreak ?? 0) + 1 : 0
        records[exerciseID] = record
    }

    // MARK: Trend

    /// Direction of recent progression for UI indicators (↑ ↓ →).
    /// Compares average of last 2 sessions to the prior 2.
    func trend(for exerciseID: UUID) -> ProgressionTrend {
        guard let record = records[exerciseID],
              record.totalSessions >= 3 else {
            return .unknown
        }
        // Without per-session history we approximate: 1RM higher than
        // last used means user is heading up; static is plateau.
        guard let oneRM = record.estimated1RM else { return .stable }
        if record.lastUsedWeight >= oneRM * 0.90 { return .up }
        if record.lastUsedWeight <= oneRM * 0.70 { return .down }
        return .stable
    }
}

enum ProgressionTrend {
    case up
    case stable
    case down
    case unknown

    var icon: String {
        switch self {
        case .up:      "arrow.up.right"
        case .stable:  "arrow.right"
        case .down:    "arrow.down.right"
        case .unknown: "minus"
        }
    }
}
