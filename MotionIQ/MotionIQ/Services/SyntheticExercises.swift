import Foundation

/// Exercises the catalog does not hold: running blocks for the Hyrox
/// programme and their low-impact stand-ins. Ids are stable so pain
/// reports and flare rules recognise them across programmes.
enum SyntheticExercises {

    /// A run block as a prescribed workout item, or a bike/rower block when
    /// running is contraindicated for the person's injuries. `isBlocked` is
    /// the programme's safety engine, so a run is judged by the same gates
    /// as every other exercise.
    static func runItem(
        _ block: RunBlock, experience: ExperienceLevel, injuries: [Injury],
        isBlocked: (Exercise) -> Bool = { _ in false }
    ) -> WorkoutExercise {
        let run = runExercise(block)
        let blocked = isBlocked(run)
            || InjuryContraindicationGuard.isContraindicated(run, injuries: injuries)
            || WorkoutGenerator.isExerciseTraitUnsafe(run, for: injuries)
        let exercise = blocked ? lowImpactExercise(block) : run
        // A fresh or flared injury of the leg or spine keeps the stand-in
        // steady: hard efforts wait until the acute phase has passed
        let gentle = blocked && injuries.contains {
            $0.isActive && BodyRegionImpactMap.limitsImpact($0.bodyPart) && $0.currentPhase == .acute
        }
        let rx = prescription(block, experience: experience, lowImpact: blocked, gentle: gentle)
        return WorkoutExercise(
            exercise: exercise,
            sets: rx.sets,
            reps: rx.reps,
            restSeconds: rx.rest,
            order: 0,
            coachNote: rx.note
        )
    }

    /// True for the run blocks and their low-impact stand-ins.
    static func isRunBlock(_ exercise: Exercise) -> Bool {
        guard let id = exercise.sourceId else { return false }
        return id.hasPrefix("RUN_") || id.hasPrefix("CARDIO_")
    }

    /// Week-to-week progression for a run block. Interval sessions add one
    /// effort from week 3 of the block; a continuous run adds a kilometre
    /// (or four minutes) a week from week 3, which is the usual 10 percent
    /// or so; a deload week halves the efforts or takes a third off the
    /// distance. Runs are effort-paced, so the RPE is the block's own.
    static func progressed(_ item: WorkoutExercise, weekInBlock: Int, isDeload: Bool) -> WorkoutExercise {
        var we = item
        let id = we.exercise.sourceId ?? ""
        let easy = id.hasSuffix("_LONG") || id.hasSuffix("_EASY") || we.reps.lowercased().contains("steady")
        we.targetRPE = easy ? 5 : 8

        if we.sets > 1 {
            if isDeload {
                we.sets = max(2, we.sets / 2)
            } else if weekInBlock >= 3 {
                we.sets += weekInBlock - 2
            }
            return we
        }

        // "6 km easy" / "24 min easy": scale the leading number
        let lower = we.reps.lowercased()
        guard let match = lower.range(of: #"^\d+"#, options: .regularExpression),
              let base = Int(lower[match]) else { return we }
        let unit = lower.contains("km") ? 1 : 4
        let value: Int
        if isDeload {
            value = max(unit, Int((Double(base) * 2 / 3).rounded()))
        } else {
            value = base + max(0, weekInBlock - 2) * unit
        }
        we.reps = we.reps.replacingCharacters(in: we.reps.range(of: #"^\d+"#, options: .regularExpression)!, with: String(value))
        return we
    }

    /// A shorter version of a run block, for a session that would overrun
    /// its length: one effort fewer (never below two), or a kilometre or
    /// four minutes less (never below 2 km or 8 minutes). Nil at the floor.
    static func shortened(_ item: WorkoutExercise) -> WorkoutExercise? {
        var we = item
        if we.sets > 1 {
            guard we.sets > 2 else { return nil }
            we.sets -= 1
            return we
        }
        guard let match = we.reps.range(of: #"^\d+"#, options: .regularExpression),
              let value = Int(we.reps[match]) else { return nil }
        let unit = we.reps.lowercased().contains("km") ? 1 : 4
        guard value - unit >= 2 * unit else { return nil }
        we.reps = we.reps.replacingCharacters(in: match, with: String(value - unit))
        return we
    }

    private static func runExercise(_ block: RunBlock) -> Exercise {
        let (id, name) = switch block {
        case .intervals:   ("RUN_INTERVALS", "Run Intervals")
        case .compromised: ("RUN_COMPROMISED", "Compromised Run")
        case .long:        ("RUN_LONG", "Long Easy Run")
        case .easy:        ("RUN_EASY", "Easy Run")
        }
        return Exercise(
            id: SupabaseService.stableUUID(from: id),
            name: name,
            category: "Conditioning",
            movementPattern: "gait_locomotion",
            movementTags: ["cardio", "running", "compound"],
            primaryMuscles: ["quadriceps", "hamstrings", "glutes"],
            secondaryMuscles: ["calves", "hip_flexors"],
            equipment: ["Bodyweight"],
            difficulty: "Intermediate",
            impactLevel: "High",
            spinalLoad: "Low",
            lumbarLoad: 2,
            axialCompression: 3,
            stabilityDemand: 3,
            impactLoad: 7,
            balanceComplexity: 2,
            sourceId: id,
            exerciseType: "conditioning"
        )
    }

    private static func lowImpactExercise(_ block: RunBlock) -> Exercise {
        let (id, name) = switch block {
        case .intervals:   ("CARDIO_INTERVALS", "Bike or Rower Intervals")
        case .compromised: ("CARDIO_COMPROMISED", "Rower Efforts Between Stations")
        case .long:        ("CARDIO_LONG", "Long Easy Bike or Row")
        case .easy:        ("CARDIO_EASY", "Easy Bike or Row")
        }
        return Exercise(
            id: SupabaseService.stableUUID(from: id),
            name: name,
            category: "Conditioning",
            movementPattern: "cardio",
            movementTags: ["cardio", "compound"],
            primaryMuscles: ["quadriceps", "glutes"],
            secondaryMuscles: ["hamstrings", "calves"],
            equipment: ["Cardio Machine"],
            difficulty: "Beginner",
            impactLevel: "Low",
            spinalLoad: "Low",
            lumbarLoad: 1,
            axialCompression: 1,
            stabilityDemand: 1,
            impactLoad: 1,
            balanceComplexity: 1,
            sourceId: id,
            exerciseType: "conditioning"
        )
    }

    private struct RunRx {
        let sets: Int
        let reps: String
        let rest: Int
        let note: String?
    }

    private static func prescription(
        _ block: RunBlock, experience: ExperienceLevel, lowImpact: Bool, gentle: Bool = false
    ) -> RunRx {
        let advanced = experience == .advanced || experience == .elite
        let elite = experience == .elite
        let steadyNote = "Keep these steady and comfortable on a bike or rower: light resistance, pain no higher than 3 out of 10. Hard efforts come back once the injury has settled."
        switch block {
        case .intervals:
            let reps = elite ? 8 : (advanced ? 6 : 4)
            if gentle {
                return RunRx(sets: reps, reps: "4 min steady", rest: 90, note: steadyNote)
            }
            return RunRx(sets: reps,
                         reps: lowImpact ? "4 min hard" : "1 km @ 5K pace",
                         rest: 90,
                         note: lowImpact ? "Running is off the table for your injury for now: match the effort on a bike or rower."
                                         : "Hyrox is 8 × 1 km. Hold an even pace; the last one should feel like the first.")
        case .compromised:
            if gentle {
                return RunRx(sets: advanced ? 5 : 4, reps: "3 min steady", rest: 60, note: steadyNote)
            }
            return RunRx(sets: advanced ? 5 : 4,
                         reps: lowImpact ? "3 min hard" : "1 km @ race pace",
                         rest: 60,
                         note: "Do a station straight after each effort, then run again on tired legs.")
        case .long:
            let km = elite ? 10 : (advanced ? 8 : 6)
            return RunRx(sets: 1, reps: lowImpact ? "\(km * 4) min easy" : "\(km) km easy", rest: 0,
                         note: "Conversational pace throughout.")
        case .easy:
            let km = advanced ? 5 : 4
            return RunRx(sets: 1, reps: lowImpact ? "\(km * 4) min easy" : "\(km) km easy", rest: 0, note: nil)
        }
    }
}
