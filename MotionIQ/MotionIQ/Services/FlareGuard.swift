import Foundation

/// Keeps a flare-up's consequences out of the programme for two weeks: the
/// exercise that set it off, strength work on the same primary muscles, and
/// anything contraindicated for the injury that flared. Rehab and prehab
/// exercises are the treatment, so the muscle rule never touches them and a
/// rehab day is never emptied.
struct FlareGuard {
    let flares: [FlareUp]
    let injuries: [Injury]
    /// Catalog contraindication rows keyed by the exercise's UUID string, lowercased.
    let contraindications: [String: [ContraindicationRow]]

    init(flares: [FlareUp], injuries: [Injury], contraindications: [String: [ContraindicationRow]]) {
        self.flares = flares.filter(\.isActive)
        self.injuries = injuries
        self.contraindications = contraindications
    }

    var isEmpty: Bool { flares.isEmpty }

    /// Why `exercise` has to stay out for now, or nil when it's fine to use.
    func exclusionReason(for exercise: Exercise) -> String? {
        let primary = Set(exercise.primaryMuscles.map { $0.lowercased() })
        let rows = contraindications[exercise.id.uuidString.lowercased()] ?? []
        let isTherapeutic = exercise.isRehab || exercise.isPrehab
        let name = exercise.name.lowercased()

        for flare in flares {
            let back = "Back after \(Self.dayLabel(flare.restUntil))."

            // The one exercise that hurt is paused whatever kind it is. Some
            // rehab days build exercises on the fly with fresh ids, so match
            // the name as well.
            if exercise.id == flare.exerciseId || name == flare.exerciseName.lowercased() {
                return "Flared up your \(flare.injuryName) on \(Self.dayLabel(flare.reportedAt)). \(back)"
            }

            // Strength work on the same muscles rests; rehab and prehab keep going
            if !isTherapeutic {
                let shared = primary.intersection(flare.primaryMuscles)
                if !shared.isEmpty {
                    let muscles = shared.sorted().map { $0.replacingOccurrences(of: "_", with: " ") }.joined(separator: ", ")
                    return "Strength work on \(muscles), which flared up your \(flare.injuryName) on \(flare.exerciseName). \(back)"
                }
            }

            if let injury = injuries.first(where: { $0.id == flare.injuryId }) {
                let regions = ExerciseFilterService.injuredRegionKeys(from: [injury])
                if rows.contains(where: { regions.contains($0.injuryId.lowercased()) }) {
                    return "Contraindicated for your \(flare.injuryName) while it settles. \(back)"
                }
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

    /// Rewrites one scheduled workout: swaps excluded exercises for a safe
    /// alternative from the catalog's modification rules, or drops them when
    /// there is none. Returns nil when nothing in the workout is affected.
    func rewrite(_ workout: Workout, catalog: [Exercise], modifications: [ExerciseModification]) -> Workout? {
        let excluded = workout.exercises.filter { isExcluded($0.exercise) }
        guard !excluded.isEmpty else { return nil }

        let substitutions = ModificationService().findSubstitutions(
            for: excluded.map(\.exercise),
            modifications: modifications,
            allExercises: catalog.filter { !isExcluded($0) },   // a stand-in must itself be allowed
            injuredRegions: ExerciseFilterService.injuredRegionKeys(from: injuries),
            contraindications: contraindications,
            safeExerciseIDs: Set(workout.exercises.map(\.exercise.id))
        )
        let standIn = Dictionary(substitutions.map { ($0.originalExerciseId, $0) }, uniquingKeysWith: { first, _ in first })

        var kept: [WorkoutExercise] = []
        for item in workout.exercises {
            guard let reason = exclusionReason(for: item.exercise) else {
                kept.append(item)
                continue
            }
            if let sub = standIn[item.exercise.id] {
                var swapped = item
                swapped.exercise = sub.exercise
                swapped.prescribedWeightLbs = nil   // a different lift: let the person find the load
                swapped.notes = "Swapped in for \(item.exercise.name). \(reason)"
                kept.append(swapped)
            }
            // No stand-in: the exercise is dropped for now
        }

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
