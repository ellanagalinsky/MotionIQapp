import Foundation

/// Deterministic double-progression engine (Plotkin 2022; Helms 2018):
/// fill the rep range at the target effort, then add load. Runs locally
/// the moment a session is logged so recommendations never depend on the
/// network, and applies the same rule set the AI coach is prompted with.
///
/// Loads are stored in pounds everywhere. The arithmetic here runs in the
/// person's own unit, so a kilogram lifter is stepped in kilogram plates
/// (60 kg → 62.5 kg) rather than in pound steps shown as kilograms (61 kg).
enum ProgressiveOverloadService {

    enum Change { case increase, hold, decrease }

    struct Decision {
        /// Next session's load, in pounds.
        let weight: Double
        let change: Change
        /// Plain-language reason, written in the person's unit.
        let note: String
        /// True when a working set fell below the rep range this session.
        var fellShort: Bool = false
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

    /// Smallest practical jump, in `unit`, for a load of `load` (also in `unit`).
    ///
    /// - Pounds: 5 lb on lower-body lifts, 2.5 lb on upper-body lifts.
    /// - Kilograms: 2.5 kg, the smallest standard plate pair. Upper-body
    ///   loads under 20 kg move in 1 kg steps, as light dumbbells do; a
    ///   2.5 kg jump on an 8 kg lateral raise would be a third more weight.
    static func step(for exercise: Exercise, unit: WeightUnit = .pounds, load: Double = .greatestFiniteMagnitude) -> Double {
        let lower = isLowerBody(exercise)
        switch unit {
        case .pounds:    return lower ? 5 : 2.5
        case .kilograms: return (lower || load >= 20) ? 2.5 : 1
        }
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
    /// strength history, in pounds and rounded to a loadable weight in
    /// `unit`. Nil when there is no history: the app then asks the user to
    /// log a weight so a recommendation can be generated.
    static func startingLoad(
        for exercise: Exercise,
        prescribedReps: String,
        record: ExerciseStrengthRecord?,
        unit: WeightUnit = .pounds
    ) -> Double? {
        guard let record, record.lastUsedWeight > 0 else { return nil }
        var targetLbs = record.lastUsedWeight
        if let oneRM = record.estimated1RM, let range = repRange(from: prescribedReps) {
            targetLbs = load(fromOneRM: oneRM, targetReps: range.upperBound)
        }
        let target = unit.display(lbs: targetLbs)
        let step = step(for: exercise, unit: unit, load: target)
        return unit.toLbs(max(step, rounded(target, step: step)))
    }

    /// Next-session load after a logged session.
    /// - All sets at/above the top of the range → +2.5% upper / +5% lower (≥ one step).
    /// - Any set below the bottom of the range → hold the first time (a
    ///   single bad session is noise: sleep, stress, a long day), −5% the
    ///   second session in a row (≥ one step). `priorShortSessions` is the
    ///   streak before this session.
    /// - Otherwise hold and keep pushing reps.
    /// Rehab/therapeutic exercises never auto-increase (reps/holds only).
    ///
    /// `completedSets` weights are in pounds; the steps and the note are in `unit`.
    static func nextLoad(
        exercise: Exercise,
        prescribedReps: String,
        completedSets: [(weight: Double, reps: Int)],
        priorShortSessions: Int = 0,
        unit: WeightUnit = .pounds
    ) -> Decision? {
        let working = completedSets.filter { $0.weight > 0 }
        guard let topLbs = working.map(\.weight).max(), !working.isEmpty else { return nil }
        let top = unit.display(lbs: topLbs)
        let step = step(for: exercise, unit: unit, load: top)
        let current = rounded(top, step: step)
        func show(_ value: Double) -> String { "\(WeightUnit.trimmed(value)) \(unit.symbol)" }
        func decision(_ value: Double, _ change: Change, _ note: String, fellShort: Bool = false) -> Decision {
            Decision(weight: unit.toLbs(value), change: change, note: note, fellShort: fellShort)
        }

        if exercise.isRehab || exercise.isPrehab || exercise.pattern == .rehab || exercise.pattern == .mobility {
            return decision(current, .hold, "Rehab load held at \(show(current)) — progress reps/holds, not weight")
        }
        guard let range = repRange(from: prescribedReps) else {
            return decision(current, .hold, "Last used \(show(current))")
        }

        let minReps = working.map(\.reps).min() ?? 0
        let allHitTop = working.allSatisfy { $0.reps >= range.upperBound }
        let pct = isLowerBody(exercise) ? 0.05 : 0.025

        if allHitTop {
            let next = max(current + step, rounded(current * (1 + pct), step: step))
            return decision(next, .increase,
                            "Up from \(show(current)) — every set hit \(range.upperBound)+ reps. Aim for \(range.lowerBound) reps at \(show(next))")
        }
        if minReps < range.lowerBound {
            if priorShortSessions < 1 {
                return decision(current, .hold,
                                "Hold \(show(current)) — a set fell below \(range.lowerBound) reps. One more short session and the load comes down",
                                fellShort: true)
            }
            let next = max(step, min(current - step, rounded(current * (1 - pct), step: step)))
            return decision(next, .decrease,
                            "Down from \(show(current)) — sets fell below \(range.lowerBound) reps two sessions running. Rebuild to \(range.upperBound) reps",
                            fellShort: true)
        }
        return decision(current, .hold,
                        "Hold \(show(current)) — add reps until every set reaches \(range.upperBound)")
    }
}
