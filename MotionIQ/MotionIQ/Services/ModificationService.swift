import Foundation

// MARK: - Exercise Modification

/// A catalog instruction for keeping a lift in the programme by changing how
/// it is done for a given injury, e.g. "Back Squat – Seated Variant: perform
/// seated to reduce axial load on spine". The rows describe variants of the
/// base exercise, not other catalog exercises, so they are applied as coaching
/// notes on the lift rather than as swaps.
struct ExerciseModification {
    /// Base exercise id as a lowercased UUID string (matches `Exercise.id`).
    let baseExerciseId: String
    /// Clinical injury id ("INJ042") the instruction was written for.
    let injuryId: String
    let name: String
    let instruction: String
    let loadChange: Int?
    let stabilityChange: Int?

    /// "Seated variant: perform seated to reduce axial load on spine"
    var note: String {
        let parts = name.components(separatedBy: " – ")
        let variant = parts.count > 1 ? parts.dropFirst().joined(separator: " – ") : name
        let head = variant.prefix(1).uppercased() + variant.dropFirst()
        let detail = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !detail.isEmpty else { return head }
        return "\(head): \(detail.prefix(1).lowercased() + detail.dropFirst())"
    }
}

// MARK: - Substitution

/// An exercise kept in the pool with a documented change. `exercise` is the
/// base lift itself (`isInPlace`); the name is historical, from when the
/// pipeline tried to swap in a different catalog exercise.
struct Substitution {
    let exercise: Exercise
    let originalExerciseId: UUID
    let originalExerciseName: String
    let reason: String

    var isInPlace: Bool { exercise.id == originalExerciseId }
}

// MARK: - Filter Result

/// The output of the exercise filter pipeline.
struct FilterResult {
    /// Safe exercises sorted by safety score (best first), including the
    /// ones kept with a modification note.
    let exercises: [Exercise]

    /// Modification notes keyed by exercise id. An exercise listed here must
    /// be performed as the note says.
    let substitutions: [UUID: Substitution]
}

// MARK: - Modification Service

/// Looks up the catalog's modification instruction for an exercise and the
/// person's injuries.
struct ModificationService {

    /// The coaching note that keeps `exercise` usable for the person's
    /// injuries, or nil when the catalog has no instruction for them. A note
    /// written for the person's own diagnosis wins; otherwise one written for
    /// another diagnosis in the same region and side, at or below the
    /// person's severity, is used (the catalog has one or two rows per
    /// diagnosis, so the region is what gives real coverage).
    func note(
        for exercise: Exercise,
        modifications: [ExerciseModification],
        ruleIndex: InjuryRuleIndex
    ) -> String? {
        let key = exercise.id.uuidString.lowercased()
        let forExercise = modifications.filter { $0.baseExerciseId == key }
        guard !forExercise.isEmpty else { return nil }
        let exact = forExercise.filter { ruleIndex.covers($0.injuryId) }
        let applicable = exact.isEmpty ? forExercise.filter { ruleIndex.coversRegion($0.injuryId) } : exact
        // Prefer the instruction that unloads the most, then a stable order
        let best = applicable.min { a, b in
            let la = a.loadChange ?? 0, lb = b.loadChange ?? 0
            if la != lb { return la < lb }
            return a.name < b.name
        }
        return best?.note
    }
}
