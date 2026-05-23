import SwiftUI

@Observable
class ProgramBuilderViewModel {
    enum BuilderStep: Int, CaseIterable {
        case duration
        case goal
        case generating
        case review
    }

    var builderStep: BuilderStep = .duration
    var selectedDuration: ProgramLength?
    var selectedGoal: Goal?
    var generatedProgram: Program?
    var isGenerating = false

    /// Exercises from Supabase — set by the view before generation.
    var exercises: [Exercise] = []

    /// User injuries — set by the view for injury-aware program generation.
    var injuries: [Injury] = []

    /// Clinical contraindication mapping from Supabase.
    var clinicalMapping: [BodyPart: Set<MuscleGroup>] = [:]

    var canAdvance: Bool {
        switch builderStep {
        case .duration: selectedDuration != nil
        case .goal: selectedGoal != nil
        case .generating: false
        case .review: generatedProgram != nil
        }
    }

    func advance() {
        switch builderStep {
        case .duration:
            withAnimation { builderStep = .goal }
        case .goal:
            withAnimation { builderStep = .generating }
            generateProgram()
        case .generating:
            break
        case .review:
            break
        }
    }

    func goBack() {
        switch builderStep {
        case .duration: break
        case .goal: withAnimation { builderStep = .duration }
        case .generating: withAnimation { builderStep = .goal }
        case .review: withAnimation { builderStep = .goal }
        }
    }

    func generateProgram() {
        isGenerating = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))

            guard let duration = selectedDuration, let goal = selectedGoal else { return }

            generatedProgram = buildProgram(
                exercises: exercises,
                duration: duration,
                goal: goal,
                injuries: injuries
            )
            isGenerating = false
            withAnimation { builderStep = .review }
        }
    }

    // MARK: - Program Builder

    /// Builds a `Program` from real Supabase exercises using `WorkoutGenerator`.
    private func buildProgram(
        exercises: [Exercise],
        duration: ProgramLength,
        goal: Goal,
        injuries: [Injury] = []
    ) -> Program {
        let programId = UUID()
        let trainingGoal = goal.trainingGoal
        let generator = WorkoutGenerator(clinicalMapping: clinicalMapping)
        let activeInjuries = injuries.filter(\.isActive)

        let splits: [WorkoutDay]
        let workoutNames: [String]

        switch goal {
        case .rehabilitation:
            // Rehab program: alternating rehab days with rest/mobility
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Rehab Session A", isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Rest", isRestDay: true),
                WorkoutDay(dayOfWeek: 3, workoutType: "Mobility & Recovery", isRestDay: false),
                WorkoutDay(dayOfWeek: 4, workoutType: "Rest", isRestDay: true),
                WorkoutDay(dayOfWeek: 5, workoutType: "Rehab Session B", isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Light Mobility", isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest", isRestDay: true),
            ]
            workoutNames = ["Rehab Session A", "Mobility & Recovery", "Rehab Session B", "Light Mobility"]

        case .rehabStrength:
            // Hybrid: alternating rehab+strength days with pure rehab days
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Rehab + Upper Strength", isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Rest", isRestDay: true),
                WorkoutDay(dayOfWeek: 3, workoutType: "Rehab + Lower Strength", isRestDay: false),
                WorkoutDay(dayOfWeek: 4, workoutType: "Mobility & Recovery", isRestDay: false),
                WorkoutDay(dayOfWeek: 5, workoutType: "Rehab + Full Strength", isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Light Rehab", isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest", isRestDay: true),
            ]
            workoutNames = ["Rehab + Upper Strength", "Rehab + Lower Strength",
                            "Mobility & Recovery", "Rehab + Full Strength", "Light Rehab"]

        case .strength, .hypertrophy:
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Push", isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Pull", isRestDay: false),
                WorkoutDay(dayOfWeek: 3, workoutType: "Legs", isRestDay: false),
                WorkoutDay(dayOfWeek: 4, workoutType: "Rest", isRestDay: true),
                WorkoutDay(dayOfWeek: 5, workoutType: "Upper Body", isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Lower Body", isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest", isRestDay: true),
            ]
            workoutNames = ["Push", "Pull", "Legs", "Upper Body", "Lower Body"]
        case .endurance, .weightLoss:
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Full Body A", isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Cardio", isRestDay: false),
                WorkoutDay(dayOfWeek: 3, workoutType: "Full Body B", isRestDay: false),
                WorkoutDay(dayOfWeek: 4, workoutType: "Rest", isRestDay: true),
                WorkoutDay(dayOfWeek: 5, workoutType: "Full Body C", isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Active Recovery", isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest", isRestDay: true),
            ]
            workoutNames = ["Full Body A", "Full Body B", "Full Body C", "Active Recovery"]
        default:
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Upper Body", isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Lower Body", isRestDay: false),
                WorkoutDay(dayOfWeek: 3, workoutType: "Rest", isRestDay: true),
                WorkoutDay(dayOfWeek: 4, workoutType: "Full Body", isRestDay: false),
                WorkoutDay(dayOfWeek: 5, workoutType: "Rest", isRestDay: true),
                WorkoutDay(dayOfWeek: 6, workoutType: "Mobility & Prehab", isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest", isRestDay: true),
            ]
            workoutNames = ["Upper Body", "Lower Body", "Full Body", "Mobility & Prehab"]
        }

        var workouts: [Workout] = []
        for (index, name) in workoutNames.enumerated() {
            let splitPool = Self.exercisesForSplit(name, from: exercises)
            let pool = (splitPool.isEmpty ? exercises : splitPool).shuffled()
            let items = generator.generateWorkout(
                from: pool,
                goal: trainingGoal,
                injuries: activeInjuries
            )

            let workoutExercises = items.enumerated().map { i, item in
                WorkoutExercise(
                    exercise: item.exercise,
                    sets: item.sets,
                    reps: item.reps,
                    restSeconds: 90,
                    order: i
                )
            }

            workouts.append(Workout(
                programId: programId,
                weekNumber: 1,
                dayNumber: index + 1,
                name: name,
                exercises: workoutExercises,
                estimatedDuration: 50
            ))
        }

        let programName: String
        switch goal {
        case .strength: programName = "\(duration.displayName) Strength Builder"
        case .hypertrophy: programName = "\(duration.displayName) Hypertrophy Program"
        case .endurance: programName = "\(duration.displayName) Endurance Plan"
        case .weightLoss: programName = "\(duration.displayName) Fat Loss Program"
        case .mobility: programName = "\(duration.displayName) Mobility Focus"
        case .sport: programName = "\(duration.displayName) Athletic Performance"
        case .generalFitness: programName = "\(duration.displayName) General Fitness"
        case .rehabilitation: programName = "\(duration.displayName) Rehab Program"
        case .rehabStrength: programName = "\(duration.displayName) Rehab + Strength"
        }

        return Program(
            id: programId,
            name: programName,
            lengthWeeks: duration,
            goal: goal,
            weeklySplit: splits,
            progressionScheme: ProgressionScheme(
                type: goal == .strength ? .linear : .undulating,
                weeklyVolumeIncrease: 5.0,
                deloadFrequency: 4
            ),
            experienceLevel: .intermediate,
            workouts: workouts,
            currentWeek: 1,
            isActive: false
        )
    }

    // MARK: - Split-Aware Exercise Filtering

    private static let pushMuscles: Set<MuscleGroup> = [.chest, .shoulders, .triceps]
    private static let pullMuscles: Set<MuscleGroup> = [.lats, .upperBack, .rhomboids, .biceps, .traps, .rotatorCuff]
    private static let pushPatterns: Set<MovementPattern> = [.push]
    private static let pullPatterns: Set<MovementPattern> = [.pull]
    private static let legPatterns: Set<MovementPattern> = [.squat, .hinge, .lunge]

    static func exercisesForSplit(_ splitName: String, from pool: [Exercise]) -> [Exercise] {
        let upperCategory = "Upper Body"
        let lowerCategory = "Lower Body"

        switch splitName {
        case "Push":
            return pool.filter { ex in
                pushPatterns.contains(ex.pattern)
                || ex.primaryMuscleGroups.contains(where: { pushMuscles.contains($0) })
            }

        case "Pull":
            return pool.filter { ex in
                pullPatterns.contains(ex.pattern)
                || ex.primaryMuscleGroups.contains(where: { pullMuscles.contains($0) })
            }

        case "Legs":
            return pool.filter { ex in
                legPatterns.contains(ex.pattern)
                || ex.primaryMuscleGroups.contains(where: { $0.isLowerBody })
                || ex.category == lowerCategory
            }

        case "Upper Body":
            return pool.filter { ex in
                pushPatterns.contains(ex.pattern) || pullPatterns.contains(ex.pattern)
                || ex.primaryMuscleGroups.contains(where: { $0.isUpperBody })
                || ex.category == upperCategory
            }

        case "Lower Body":
            return pool.filter { ex in
                legPatterns.contains(ex.pattern)
                || ex.primaryMuscleGroups.contains(where: { $0.isLowerBody })
                || ex.category == lowerCategory
            }

        case "Rehab + Upper Strength":
            return pool.filter { ex in
                ex.isRehab || ex.isPrehab || ex.pattern == .rehab || ex.pattern == .mobility
                || pushPatterns.contains(ex.pattern) || pullPatterns.contains(ex.pattern)
                || ex.primaryMuscleGroups.contains(where: { $0.isUpperBody })
                || ex.category == upperCategory
            }

        case "Rehab + Lower Strength":
            return pool.filter { ex in
                ex.isRehab || ex.isPrehab || ex.pattern == .rehab || ex.pattern == .mobility
                || legPatterns.contains(ex.pattern)
                || ex.primaryMuscleGroups.contains(where: { $0.isLowerBody })
                || ex.category == lowerCategory
            }

        case "Rehab Session A", "Rehab Session B", "Light Rehab":
            return pool.filter { ex in
                ex.isRehab || ex.isPrehab || ex.isIsometric
                || ex.pattern == .rehab || ex.pattern == .mobility
                || ex.category == "Rehab" || ex.category == "Mobility"
            }

        case "Mobility & Recovery", "Light Mobility", "Mobility & Prehab":
            return pool.filter { ex in
                ex.pattern == .mobility || ex.isPrehab || ex.isRehab
                || ex.category == "Mobility" || ex.category == "Rehab"
            }

        case "Active Recovery":
            return pool.filter { ex in
                ex.pattern == .mobility || ex.isPrehab
                || ex.category == "Mobility"
                || ex.impactLevel.lowercased() == "low"
            }

        default:
            return pool
        }
    }
}
