import Foundation

/// Deterministic double-progression engine (Plotkin 2022; Helms 2018):
/// fill the rep range at the target effort, then add load. Runs locally
/// the moment a session is logged so recommendations never depend on the
/// network, and applies the same rule set the AI coach is prompted with.
enum ProgressiveOverloadService {

    enum Change { case increase, hold, decrease }

    struct Decision {
        let weight: Double
        let change: Change
        let note: String
    }

    // MARK: - Parsing

    /// "6-10", "8-12 (1-3 RIR)", "5" → 6...10, 8...12, 5...5. Time/AMRAP → nil.
    static func repRange(from reps: String) -> ClosedRange<Int>? {
        let lowered = reps.lowercased()
        if lowered.contains("sec") || lowered.contains("min") || lowered.contains("amrap") || lowered.contains(" m") {
            return nil
        }
        let digits = lowered.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard let first = digits.first else { return nil }
        // "8-12 (1-3 RIR)" → take the first pair only
        if digits.count >= 2, let second = digits.dropFirst().first, second >= first {
            return first...second
        }
        return first...first
    }

    // MARK: - Load math

    static func isLowerBody(_ exercise: Exercise) -> Bool {
        if ["squat", "hinge", "lunge"].contains(exercise.movementPattern.lowercased()) { return true }
        return exercise.primaryMuscleGroups.contains(where: \.isLowerBody)
    }

    /// Smallest practical plate/dumbbell jump.
    static func step(for exercise: Exercise) -> Double {
        isLowerBody(exercise) ? 5 : 2.5
    }

    static func rounded(_ weight: Double, step: Double) -> Double {
        (weight / step).rounded() * step
    }

    /// Epley: load that reaches `reps` with ~2 reps in reserve from an e1RM.
    static func load(fromOneRM oneRM: Double, targetReps: Int, rir: Int = 2) -> Double {
        oneRM / (1.0 + Double(targetReps + rir) / 30.0)
    }

    // MARK: - Recommendations

    /// Starting recommendation for a lift in a new program, from the user's
    /// strength history. Nil when there is no history — the app then asks the
    /// user to log a weight so a recommendation can be generated.
    static func startingLoad(for exercise: Exercise, prescribedReps: String, record: ExerciseStrengthRecord?) -> Double? {
        guard let record, record.lastUsedWeight > 0 else { return nil }
        let step = step(for: exercise)
        if let oneRM = record.estimated1RM, let range = repRange(from: prescribedReps) {
            let target = load(fromOneRM: oneRM, targetReps: range.upperBound)
            return max(step, rounded(target, step: step))
        }
        return max(step, rounded(record.lastUsedWeight, step: step))
    }

    /// Next-session load after a logged session.
    /// - All sets at/above the top of the range → +2.5% upper / +5% lower (≥ one step).
    /// - Any set below the bottom of the range → −5% (≥ one step).
    /// - Otherwise hold and keep pushing reps.
    /// Rehab/therapeutic exercises never auto-increase (reps/holds only).
    static func nextLoad(
        exercise: Exercise,
        prescribedReps: String,
        completedSets: [(weight: Double, reps: Int)]
    ) -> Decision? {
        let working = completedSets.filter { $0.weight > 0 }
        guard let top = working.map(\.weight).max(), !working.isEmpty else { return nil }
        let step = step(for: exercise)
        let current = rounded(top, step: step)

        if exercise.isRehab || exercise.isPrehab || exercise.pattern == .rehab || exercise.pattern == .mobility {
            return Decision(weight: current, change: .hold,
                            note: "Rehab load held at \(fmt(current)) lb — progress reps/holds, not weight")
        }
        guard let range = repRange(from: prescribedReps) else {
            return Decision(weight: current, change: .hold, note: "Last used \(fmt(current)) lb")
        }

        let minReps = working.map(\.reps).min() ?? 0
        let allHitTop = working.allSatisfy { $0.reps >= range.upperBound }
        let pct = isLowerBody(exercise) ? 0.05 : 0.025

        if allHitTop {
            let next = max(current + step, rounded(current * (1 + pct), step: step))
            return Decision(weight: next, change: .increase,
                            note: "Up from \(fmt(current)) lb — every set hit \(range.upperBound)+ reps. Aim for \(range.lowerBound) reps at \(fmt(next)) lb")
        }
        if minReps < range.lowerBound {
            let next = max(step, min(current - step, rounded(current * (1 - pct), step: step)))
            return Decision(weight: next, change: .decrease,
                            note: "Down from \(fmt(current)) lb — a set fell below \(range.lowerBound) reps. Rebuild to \(range.upperBound) reps")
        }
        return Decision(weight: current, change: .hold,
                        note: "Hold \(fmt(current)) lb — add reps until every set reaches \(range.upperBound)")
    }

    private static func fmt(_ w: Double) -> String {
        w == w.rounded() ? String(Int(w)) : String(format: "%.1f", w)
    }
}
