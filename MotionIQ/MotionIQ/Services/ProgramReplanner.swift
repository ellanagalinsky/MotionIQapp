import Foundation

/// Keeps a programme in step with the injuries it was built around.
///
/// A programme is planned once, for the injuries as they were that day. When
/// they change (a new rehab phase after a check-in, a severity edit, a new
/// injury, one that has resolved), the sessions not yet done are planned
/// again from the current state and folded into the programme: what the
/// person has already done stays as it was, and so do their logged loads and
/// their own notes on lifts that are still in the plan.
///
/// The fresh plan comes from `ProgramBuilderViewModel.buildProgram` with the
/// programme's own id, which fixes the order the catalog is drawn in, so the
/// only differences are the ones the injury change causes.
enum ProgramReplanner {

    // MARK: - Signature

    /// What the planner reads from the person's injuries: which are active,
    /// where and how severe they are, their diagnosis and their phase today.
    /// Pain scores are not in it; they matter only through the phase.
    static func signature(for injuries: [Injury]) -> String {
        injuries
            .filter(\.isActive)
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .map { injury in
                [
                    injury.id.uuidString,
                    injury.bodyPart.rawValue,
                    injury.side.rawValue,
                    injury.severity.rawValue,
                    injury.catalogId ?? "-",
                    injury.currentPhase.rawValue,
                ].joined(separator: "|")
            }
            .joined(separator: ";")
    }

    /// One line for the person: what changed about their injuries since the
    /// programme was last planned. `before` and `after` are signatures.
    static func summary(before: String, after: String, injuries: [Injury]) -> String {
        func parse(_ signature: String) -> [String: [String]] {
            var result: [String: [String]] = [:]
            for entry in signature.split(separator: ";") {
                let parts = entry.split(separator: "|").map(String.init)
                if let id = parts.first { result[id] = parts }
            }
            return result
        }
        let old = parse(before), new = parse(after)
        var changes: [String] = []
        for injury in injuries.filter(\.isActive) {
            let id = injury.id.uuidString
            guard let now = new[id] else { continue }
            guard let was = old[id] else {
                changes.append("\(injury.spokenName) was added")
                continue
            }
            if was.last != now.last {
                changes.append("\(injury.spokenName) is now in the \(injury.currentPhase.displayName) phase")
            } else if was != now {
                changes.append("\(injury.spokenName) was updated")
            }
        }
        if old.keys.contains(where: { new[$0] == nil }) {
            changes.append(new.isEmpty ? "No active injuries now" : "An injury is no longer active")
        }
        let what = changes.isEmpty ? "Your injuries changed" : changes.joined(separator: ". ")
        return "\(what). The sessions you have not done yet were re-planned to match."
    }

    // MARK: - Merge

    struct Outcome {
        var program: Program
        /// Workouts whose content changed, for saving.
        var changedWorkouts: [Workout]
    }

    /// Folds `fresh` (the same programme planned again today) into `current`.
    ///
    /// - Completed workouts and weeks already behind the person are kept.
    /// - Workouts the person added themselves are kept.
    /// - Every other workout takes the fresh plan for its week and day. A
    ///   lift that is in both keeps its logged load, its load note and the
    ///   person's own note; the planner's advice comes from the fresh plan.
    static func merge(current: Program, fresh: Program) -> Outcome {
        struct Slot: Hashable { let week: Int; let day: Int }
        let freshBySlot = Dictionary(
            fresh.workouts.map { (Slot(week: $0.weekNumber, day: $0.dayNumber), $0) },
            uniquingKeysWith: { first, _ in first }
        )
        // Before version 3 the planner's advice lived in `notes`; carrying
        // those forward would keep advice the new plan may have withdrawn.
        let carriesNotes = (current.plannerVersion ?? 0) >= 3

        var result = current
        var changed: [Workout] = []
        for index in result.workouts.indices {
            let old = result.workouts[index]
            guard !old.isCompleted, !old.isCustom, old.weekNumber >= current.currentWeek,
                  let new = freshBySlot[Slot(week: old.weekNumber, day: old.dayNumber)] else { continue }

            var previous: [String: WorkoutExercise] = [:]
            for item in old.exercises where previous[key(item.exercise)] == nil {
                previous[key(item.exercise)] = item
            }
            let exercises = new.exercises.enumerated().map { order, item -> WorkoutExercise in
                var merged = item
                if let before = previous[key(item.exercise)] {
                    merged = WorkoutExercise(
                        id: before.id,
                        exercise: item.exercise,
                        sets: item.sets,
                        reps: item.reps,
                        restSeconds: item.restSeconds,
                        notes: carriesNotes ? before.notes : nil,
                        order: order,
                        prescribedWeightLbs: before.prescribedWeightLbs ?? item.prescribedWeightLbs,
                        targetRPE: item.targetRPE,
                        tempo: item.tempo,
                        coachNote: item.coachNote,
                        loadNote: before.loadNote
                    )
                }
                merged.order = order
                return merged
            }

            guard !sameContent(old.exercises, exercises) || old.name != new.name else { continue }
            result.workouts[index].exercises = exercises
            result.workouts[index].name = new.name
            result.workouts[index].estimatedDuration = WorkoutEngine.estimateDuration(exercises: exercises)
            changed.append(result.workouts[index])
        }
        result.plannerVersion = max(current.plannerVersion ?? 0, fresh.plannerVersion ?? 0)
        return Outcome(program: result, changedWorkouts: changed)
    }

    /// Identity of a lift inside one workout: the catalog id when it has
    /// one, the name otherwise (rehab rows built in the app have fresh ids).
    private static func key(_ exercise: Exercise) -> String {
        (exercise.sourceId ?? "") + "|" + exercise.name.lowercased()
    }

    private static func sameContent(_ a: [WorkoutExercise], _ b: [WorkoutExercise]) -> Bool {
        guard a.count == b.count else { return false }
        for (x, y) in zip(a, b) {
            if key(x.exercise) != key(y.exercise) || x.sets != y.sets || x.reps != y.reps
                || x.restSeconds != y.restSeconds || x.targetRPE != y.targetRPE
                || x.coachNote != y.coachNote || x.notes != y.notes {
                return false
            }
        }
        return true
    }
}
