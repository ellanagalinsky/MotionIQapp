import Foundation

enum MockPrograms {

    // MARK: - Helpers

    /// Look up an exercise by name, falling back to the first exercise if not found.
    private static func exercise(named name: String) -> Exercise {
        MockExercises.all.first { $0.name == name } ?? MockExercises.all[0]
    }

    // MARK: - Sample Programs

    static let sampleActive: Program = {
        let weeklySplit = [
            WorkoutDay(dayOfWeek: 1, workoutType: "Upper Body A", isRestDay: false),
            WorkoutDay(dayOfWeek: 2, workoutType: "Lower Body A", isRestDay: false),
            WorkoutDay(dayOfWeek: 3, workoutType: "Rest", isRestDay: true),
            WorkoutDay(dayOfWeek: 4, workoutType: "Upper Body B", isRestDay: false),
            WorkoutDay(dayOfWeek: 5, workoutType: "Lower Body B", isRestDay: false),
            WorkoutDay(dayOfWeek: 6, workoutType: "Active Recovery", isRestDay: false),
            WorkoutDay(dayOfWeek: 7, workoutType: "Rest", isRestDay: true),
        ]

        let programId = UUID()

        let week1Workouts = [
            Workout(programId: programId, weekNumber: 1, dayNumber: 1, name: "Upper Body A", exercises: [
                WorkoutExercise(exercise: exercise(named: "Barbell Bench Press"), sets: 4, reps: "6-8", restSeconds: 120, order: 0),
                WorkoutExercise(exercise: exercise(named: "Barbell Row"), sets: 4, reps: "8-10", restSeconds: 90, order: 1),
                WorkoutExercise(exercise: exercise(named: "Overhead Press (Barbell)"), sets: 3, reps: "10-12", restSeconds: 90, order: 2),
                WorkoutExercise(exercise: exercise(named: "Lateral Raise (Dumbbell)"), sets: 3, reps: "12-15", restSeconds: 60, order: 3),
                WorkoutExercise(exercise: exercise(named: "Bicep Curl (Barbell)"), sets: 3, reps: "10-12", restSeconds: 60, order: 4),
                WorkoutExercise(exercise: exercise(named: "Tricep Pushdown (Cable)"), sets: 3, reps: "10-12", restSeconds: 60, order: 5),
            ], estimatedDuration: 55),

            Workout(programId: programId, weekNumber: 1, dayNumber: 2, name: "Lower Body A", exercises: [
                WorkoutExercise(exercise: exercise(named: "Barbell Back Squat"), sets: 4, reps: "6-8", restSeconds: 150, order: 0),
                WorkoutExercise(exercise: exercise(named: "Romanian Deadlift"), sets: 3, reps: "8-10", restSeconds: 120, order: 1),
                WorkoutExercise(exercise: exercise(named: "Bulgarian Split Squat"), sets: 3, reps: "10-12", restSeconds: 90, order: 2),
                WorkoutExercise(exercise: exercise(named: "Leg Extension"), sets: 3, reps: "12-15", restSeconds: 60, order: 3),
                WorkoutExercise(exercise: exercise(named: "Leg Curl"), sets: 3, reps: "12-15", restSeconds: 60, order: 4),
                WorkoutExercise(exercise: exercise(named: "Eccentric Calf Raise"), sets: 4, reps: "15-20", restSeconds: 45, order: 5),
            ], estimatedDuration: 60),

            Workout(programId: programId, weekNumber: 1, dayNumber: 4, name: "Upper Body B", exercises: [
                WorkoutExercise(exercise: exercise(named: "Incline Dumbbell Press"), sets: 3, reps: "8-10", restSeconds: 90, order: 0),
                WorkoutExercise(exercise: exercise(named: "Pull-Up"), sets: 3, reps: "6-10", restSeconds: 120, order: 1),
                WorkoutExercise(exercise: exercise(named: "Cable Fly"), sets: 3, reps: "12-15", restSeconds: 60, order: 2),
                WorkoutExercise(exercise: exercise(named: "Face Pull"), sets: 3, reps: "15-20", restSeconds: 60, order: 3),
                WorkoutExercise(exercise: exercise(named: "Hammer Curl"), sets: 3, reps: "10-12", restSeconds: 60, order: 4),
                WorkoutExercise(exercise: exercise(named: "Skull Crusher"), sets: 3, reps: "8-10", restSeconds: 60, order: 5),
            ], estimatedDuration: 50),

            Workout(programId: programId, weekNumber: 1, dayNumber: 5, name: "Lower Body B", exercises: [
                WorkoutExercise(exercise: exercise(named: "Hip Thrust"), sets: 3, reps: "10-12", restSeconds: 90, order: 0),
                WorkoutExercise(exercise: exercise(named: "Leg Press"), sets: 3, reps: "10-12", restSeconds: 90, order: 1),
                WorkoutExercise(exercise: exercise(named: "Walking Lunge"), sets: 3, reps: "12-15", restSeconds: 60, order: 2),
                WorkoutExercise(exercise: exercise(named: "Leg Curl"), sets: 3, reps: "12-15", restSeconds: 60, order: 3),
                WorkoutExercise(exercise: exercise(named: "Plank"), sets: 3, reps: "45 sec", restSeconds: 30, order: 4),
                WorkoutExercise(exercise: exercise(named: "Dead Bug"), sets: 3, reps: "10/side", restSeconds: 30, order: 5),
            ], estimatedDuration: 55),

            Workout(programId: programId, weekNumber: 1, dayNumber: 6, name: "Active Recovery", exercises: [
                WorkoutExercise(exercise: exercise(named: "Bird Dog"), sets: 2, reps: "10", restSeconds: 30, order: 0),
                WorkoutExercise(exercise: exercise(named: "Cat-Cow"), sets: 2, reps: "10", restSeconds: 30, order: 1),
                WorkoutExercise(exercise: exercise(named: "Glute Bridge"), sets: 2, reps: "15", restSeconds: 30, order: 2),
                WorkoutExercise(exercise: exercise(named: "Wall Slide"), sets: 2, reps: "10", restSeconds: 30, order: 3),
                WorkoutExercise(exercise: exercise(named: "Clamshell"), sets: 2, reps: "15/side", restSeconds: 30, order: 4),
            ], estimatedDuration: 25),
        ]

        return Program(
            id: programId,
            name: "Strength & Hypertrophy",
            lengthWeeks: .eightWeeks,
            goal: .hypertrophy,
            weeklySplit: weeklySplit,
            progressionScheme: ProgressionScheme(type: .linear, weeklyVolumeIncrease: 5.0, deloadFrequency: 4),
            experienceLevel: .intermediate,
            workouts: week1Workouts,
            currentWeek: 1,
            isActive: true
        )
    }()

    static let all: [Program] = [sampleActive]

    // MARK: - Generator

    static func generate(duration: ProgramLength, goal: Goal) -> Program {
        let programId = UUID()

        let splits: [WorkoutDay]
        let workoutNames: [String]

        switch goal {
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
            let exercisePool = MockExercises.all.shuffled().prefix(6)
            let workoutExercises = exercisePool.enumerated().map { i, ex in
                WorkoutExercise(exercise: ex, sets: 3, reps: "10-12", restSeconds: 90, order: i)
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
}
