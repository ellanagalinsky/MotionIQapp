import Foundation

/// Exercises the catalog does not hold: running blocks for the Hyrox
/// programme and their low-impact stand-ins. Ids are stable so pain
/// reports and flare rules recognise them across programmes.
enum SyntheticExercises {

    /// A run block as a prescribed workout item, or a bike/rower block when
    /// running is contraindicated for the person's injuries.
    static func runItem(_ block: RunBlock, experience: ExperienceLevel, injuries: [Injury]) -> WorkoutExercise {
        let run = runExercise(block)
        let blocked = InjuryContraindicationGuard.isContraindicated(run, injuries: injuries)
            || WorkoutGenerator.isExerciseTraitUnsafe(run, for: injuries)
        let exercise = blocked ? lowImpactExercise(block) : run
        let rx = prescription(block, experience: experience, lowImpact: blocked)
        return WorkoutExercise(
            exercise: exercise,
            sets: rx.sets,
            reps: rx.reps,
            restSeconds: rx.rest,
            notes: rx.note,
            order: 0
        )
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
            movementPattern: "gait_locomotion",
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

    private static func prescription(_ block: RunBlock, experience: ExperienceLevel, lowImpact: Bool) -> RunRx {
        let advanced = experience == .advanced || experience == .elite
        let elite = experience == .elite
        switch block {
        case .intervals:
            let reps = elite ? 8 : (advanced ? 6 : 4)
            return RunRx(sets: reps,
                         reps: lowImpact ? "4 min hard" : "1 km @ 5K pace",
                         rest: 90,
                         note: lowImpact ? "Running is off the table for your injury for now: match the effort on a bike or rower."
                                         : "Hyrox is 8 × 1 km. Hold an even pace; the last one should feel like the first.")
        case .compromised:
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
