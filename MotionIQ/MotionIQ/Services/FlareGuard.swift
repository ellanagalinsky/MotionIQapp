import Foundation

/// Keeps a flare-up's consequences out of the programme for two weeks: the
/// exercise that set it off, strength work on the same primary muscles, and
/// anything contraindicated for the injury that flared. Rehab, prehab and
/// mobility exercises are the treatment, so the muscle rule never touches
/// them and a rehab day is never emptied.
struct FlareGuard {
    let flares: [FlareUp]
    let injuries: [Injury]
    /// Catalog contraindication rows keyed by the exercise's UUID string, lowercased.
    let contraindications: [String: [ContraindicationRow]]
    /// Resolves the injuries to the clinical ids the rows are keyed by.
    let ruleIndex: InjuryRuleIndex

    init(
        flares: [FlareUp],
        injuries: [Injury],
        contraindications: [String: [ContraindicationRow]],
        ruleIndex: InjuryRuleIndex = .empty
    ) {
        self.flares = flares.filter(\.isActive)
        self.injuries = injuries
        self.contraindications = contraindications
        self.ruleIndex = ruleIndex
    }

    var isEmpty: Bool { flares.isEmpty }

    /// Why `exercise` has to stay out for now, or nil when it's fine to use.
    func exclusionReason(for exercise: Exercise) -> String? {
        let primary = Set(exercise.primaryMuscles.map { $0.lowercased() })
        let rows = contraindications[exercise.id.uuidString.lowercased()] ?? []
        let name = exercise.name.lowercased()

        for flare in flares {
            let back = "Back after \(Self.dayLabel(flare.restUntil))."

            // The one exercise that hurt is paused whatever kind it is. Some
            // rehab days build exercises on the fly with fresh ids, so match
            // the name as well.
            if exercise.id == flare.exerciseId || name == flare.exerciseName.lowercased() {
                return "Flared up your \(flare.injuryName) on \(Self.dayLabel(flare.reportedAt)). \(back)"
            }

            // Strength work on the same muscles rests; rehab, prehab and
            // mobility keep going
            if !exercise.isTherapeutic {
                let shared = primary.intersection(flare.primaryMuscles)
                if !shared.isEmpty {
                    let muscles = shared.sorted().map { $0.replacingOccurrences(of: "_", with: " ") }.joined(separator: ", ")
                    return "Strength work on \(muscles), which flared up your \(flare.injuryName) on \(flare.exerciseName). \(back)"
                }
            }

            // Anything the catalog marks moderate or severe for the flared injury
            if let injury = injuries.first(where: { $0.id == flare.injuryId }),
               let match = ruleIndex.match(for: injury),
               rows.contains(where: {
                   match.injuryIDs.contains($0.injuryId) && ExerciseFilterService.parseSeverity($0.minSeverity) >= 2
               }) {
                return "Contraindicated for your \(flare.injuryName) while it settles. \(back)"
            }
        }
        return nil
    }

    func isExcluded(_ exercise: Exercise) -> Bool {
        exclusionReason(for: exercise) != nil
    }

    func excludedIDs(in exercises: [Exercise]) -> Set<UUID> {
        guard !isEmpty else { return [] }
        return Set(exercises.filter(isExcluded).map(\.id))
    }

    /// Rewrites one scheduled workout without the excluded exercises. Returns
    /// nil when nothing in the workout is affected. (The catalog's
    /// modification rows describe how to adjust a lift, not a different lift
    /// to swap in, so an excluded exercise is dropped for the rest period.)
    func rewrite(_ workout: Workout) -> Workout? {
        let kept = workout.exercises.filter { exclusionReason(for: $0.exercise) == nil }
        guard kept.count != workout.exercises.count else { return nil }

        var result = workout
        result.exercises = kept.enumerated().map { index, item in
            var renumbered = item
            renumbered.order = index
            return renumbered
        }
        return result
    }

    private static func dayLabel(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }
}
