import Testing
import Foundation
@testable import MotionIQ

/// Generates programmes from a snapshot of the live catalog
/// (`Fixtures/exercises.json`, 2026-11-09) and checks the coaching and
/// safety rules the planner promises: every day has work in it, no lift
/// repeats within a session, sessions fit the chosen length, nothing the
/// safety engine blocks reaches an injured person, deloads land where they
/// should, runs progress by distance, beginners start on the right
/// implements, and a knee injury no longer removes every hinge.
@MainActor
struct ProgramPlannerTests {

    // MARK: Fixtures

    static let catalog: [Exercise] = {
        let rows: [SupabaseExercise] = load("exercises")
        return rows.map { $0.toExercise() }
    }()
    static let injuryCatalog: [SupabaseInjury] = load("injuries")
    static let protocols: [SupabaseRehabProtocol] = load("rehab_protocols")

    static func load<T: Decodable>(_ name: String) -> [T] {
        let bundle = Bundle(for: FixtureToken.self)
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            fatalError("Fixture \(name).json is missing from the test bundle")
        }
        do {
            return try JSONDecoder().decode([T].self, from: Data(contentsOf: url))
        } catch {
            fatalError("Fixture \(name).json did not decode: \(error)")
        }
    }

    static let fullGym: [Equipment] = [
        .bodyweight, .barbell, .dumbbell, .kettlebell, .cable, .machine,
        .resistanceBands, .pullUpBar, .bench, .rack,
    ]

    static let moderateKnee = Injury(
        name: "ACL Sprain / Tear", bodyPart: .kneeLeft, side: .left, severity: .moderate,
        dateReported: Date().addingTimeInterval(-21 * 86_400), painScore: 3, catalogId: "KNEE_ACL"
    )
    static let mildBack = Injury(
        name: "Lower back pain", bodyPart: .lowerBack, side: .center, severity: .mild,
        dateReported: Date().addingTimeInterval(-60 * 86_400), painScore: 2
    )

    // MARK: Building

    struct Scenario {
        let goal: Goal
        let days: Int
        let level: ExperienceLevel
        let injuries: [Injury]
        var minutes = 60
        var length: ProgramLength = .eightWeeks
        var equipment: [Equipment] = ProgramPlannerTests.fullGym

        var label: String {
            "\(goal.displayName) · \(days)d · \(level.displayName) · \(injuries.map(\.name).joined(separator: ",").ifEmpty("no injury"))"
        }
    }

    func build(_ s: Scenario) async -> Program {
        let vm = ProgramBuilderViewModel()
        vm.exercises = Self.catalog
        vm.injuries = s.injuries
        vm.injuryCatalog = Self.injuryCatalog
        vm.rehabProtocols = Self.protocols
        vm.currentUser = User(name: "Test", experienceLevel: s.level, equipment: s.equipment)
        vm.selectedDaysPerWeek = s.days
        vm.selectedSessionMinutes = s.minutes
        return await vm.buildProgram(exercises: Self.catalog, duration: s.length, goal: s.goal, injuries: s.injuries)
    }

    func engine(for injuries: [Injury]) -> InjurySafetyEngine {
        InjurySafetyEngine(
            injuries: injuries,
            ruleIndex: InjuryRuleIndex(injuries: injuries, catalog: Self.injuryCatalog),
            contraindications: [:], modifications: []
        )
    }

    /// The rules every programme must satisfy.
    func checkInvariants(_ program: Program, _ s: Scenario) {
        let weeks = s.length.rawValue
        #expect(!program.workouts.isEmpty, "\(s.label): no workouts")
        for week in 1...weeks {
            let inWeek = program.workouts.filter { $0.weekNumber == week }
            #expect(inWeek.count >= min(s.days, 2) && inWeek.count <= s.days,
                    "\(s.label): week \(week) has \(inWeek.count) workouts for \(s.days) days")
        }
        let safety = engine(for: s.injuries)
        for workout in program.workouts {
            #expect(!workout.exercises.isEmpty, "\(s.label): '\(workout.name)' wk \(workout.weekNumber) is empty")
            let names = workout.exercises.map { $0.exercise.name.lowercased() }
            #expect(Set(names).count == names.count, "\(s.label): '\(workout.name)' repeats an exercise: \(names)")
            #expect(workout.estimatedDuration <= s.minutes + 15,
                    "\(s.label): '\(workout.name)' is \(workout.estimatedDuration) min for a \(s.minutes) min session")
            for item in workout.exercises {
                #expect(item.sets >= 1, "\(s.label): \(item.exercise.name) has \(item.sets) sets")
                #expect(!item.reps.isEmpty, "\(s.label): \(item.exercise.name) has no reps")
                if !s.injuries.isEmpty {
                    #expect(safety.isUsable(item.exercise),
                            "\(s.label): '\(workout.name)' contains \(item.exercise.name), which the safety engine blocks")
                }
            }
        }
    }

    // MARK: Tests

    @Test("Every goal, day count and experience level builds a complete, safe programme")
    func matrix() async {
        let goals: [Goal] = [.strength, .rehabStrength, .returnToWorkout, .rehabilitation, .calisthenics, .hyroxConditioning]
        let injurySets: [[Injury]] = [[], [Self.moderateKnee], [Self.mildBack]]
        for goal in goals {
            for days in [3, 4, 5] {
                for level in [ExperienceLevel.beginner, .intermediate] {
                    for injuries in injurySets {
                        if goal.requiresActiveInjury && injuries.isEmpty { continue }
                        if let minimum = goal.minimumExperience, level.rank < minimum.rank { continue }
                        let s = Scenario(goal: goal, days: days, level: level, injuries: injuries)
                        checkInvariants(await build(s), s)
                    }
                }
            }
        }
    }

    @Test("Strength days carry real volume and the week deloads once in eight weeks, never on the last week")
    func strengthStructure() async {
        let s = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [])
        let program = await build(s)
        for workout in program.workouts where workout.weekNumber == 1 {
            #expect(workout.exercises.count >= 4, "'\(workout.name)' has only \(workout.exercises.count) exercises")
        }
        let deloadWeeks = Set(program.workouts.filter { $0.name.contains("(Deload)") }.map(\.weekNumber))
        #expect(deloadWeeks == [4], "deload weeks were \(deloadWeeks.sorted())")

        let long = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [], length: .sixteenWeeks)
        let longProgram = await build(long)
        let longDeloads = Set(longProgram.workouts.filter { $0.name.contains("(Deload)") }.map(\.weekNumber))
        #expect(longDeloads == [4, 8, 12], "16-week deload weeks were \(longDeloads.sorted())")
    }

    @Test("The same primary lift anchors a family all week; a secondary slot does not take it first")
    func primariesAreFixed() async {
        let s = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [])
        let program = await build(s)
        let week1 = program.workouts.filter { $0.weekNumber == 1 }
        let upperB = week1.first { $0.name == "Upper B" }
        let upperA = week1.first { $0.name == "Upper A" }
        #expect(upperA != nil && upperB != nil)
        // Upper B's vertical push primary is the barbell overhead press, not the dumbbell variant
        if let upperB {
            let names = upperB.exercises.map { $0.exercise.name.lowercased() }
            #expect(names.contains { $0.contains("overhead press") && !$0.contains("dumbbell") },
                    "Upper B primaries were \(names)")
        }
    }

    @Test("A moderate knee injury keeps hinges and removes loaded squats")
    func kneeKeepsHinges() async {
        let s = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [Self.moderateKnee])
        let program = await build(s)
        let lowerDays = program.workouts.filter { $0.weekNumber == 1 && $0.name.contains("Lower") }
        #expect(lowerDays.count == 2)
        for day in lowerDays {
            let names = day.exercises.map { $0.exercise.name.lowercased() }
            #expect(names.contains { $0.contains("deadlift") || $0.contains("hip thrust") || $0.contains("good morning") },
                    "'\(day.name)' has no hinge: \(names)")
            #expect(!names.contains { $0.contains("back squat") || $0.contains("front squat") || $0.contains("overhead squat") },
                    "'\(day.name)' loads the knee with a barbell squat: \(names)")
        }
    }

    @Test("Beginners start on implements that are easier to learn")
    func beginnerImplements() async {
        let s = Scenario(goal: .strength, days: 4, level: .beginner, injuries: [])
        let program = await build(s)
        let lowerA = program.workouts.first { $0.weekNumber == 1 && $0.name == "Lower A" }
        #expect(lowerA != nil)
        if let first = lowerA?.exercises.first?.exercise.name.lowercased() {
            #expect(!first.contains("back squat") && !first.contains("front squat"), "a beginner's first squat was \(first)")
        }
        for workout in program.workouts where workout.weekNumber == 1 {
            for item in workout.exercises where !item.exercise.isTherapeutic && item.exercise.isCompound {
                #expect(!item.reps.hasPrefix("3-6"), "\(item.exercise.name) is prescribed \(item.reps) for a beginner")
            }
        }
    }

    @Test("Calisthenics stays on bodyweight kit")
    func calisthenicsEquipment() async {
        let s = Scenario(goal: .calisthenics, days: 3, level: .intermediate, injuries: [])
        let program = await build(s)
        for workout in program.workouts where workout.weekNumber == 1 {
            for item in workout.exercises {
                #expect(item.exercise.isCalisthenicsFriendly, "\(item.exercise.name) needs \(item.exercise.equipment)")
            }
        }
    }

    @Test("Runs progress by distance and efforts, not by sets")
    func runProgression() async {
        let s = Scenario(goal: .hyroxConditioning, days: 5, level: .intermediate, injuries: [])
        let program = await build(s)
        func run(week: Int, day: String) -> WorkoutExercise? {
            program.workouts.first { $0.weekNumber == week && $0.name.contains(day) }?
                .exercises.first { SyntheticExercises.isRunBlock($0.exercise) }
        }
        let long1 = run(week: 1, day: "Long Run"), long3 = run(week: 3, day: "Long Run")
        #expect(long1 != nil && long3 != nil)
        if let long1, let long3 {
            #expect(long1.sets == 1 && long3.sets == 1, "a long run is one effort, got \(long1.sets) and \(long3.sets)")
            #expect(leadingNumber(long3.reps) > leadingNumber(long1.reps), "long run did not progress: \(long1.reps) → \(long3.reps)")
        }
        let intervals1 = run(week: 1, day: "Run Intervals"), intervals3 = run(week: 3, day: "Run Intervals")
        if let intervals1, let intervals3 {
            #expect(intervals3.sets > intervals1.sets, "intervals did not progress: \(intervals1.sets) → \(intervals3.sets)")
        }
    }

    @Test("Rehab days open with the diagnosis protocol when the injury is linked to one")
    func protocolOpensRehabDay() async {
        let s = Scenario(goal: .rehabilitation, days: 3, level: .intermediate, injuries: [Self.moderateKnee])
        let program = await build(s)
        let rehabDay = program.workouts.first { $0.weekNumber == 1 && $0.name.contains("Rehab Session") }
        #expect(rehabDay != nil)
        if let rehabDay {
            let fromProtocol = rehabDay.exercises.filter { $0.notes?.contains("protocol") == true }
            #expect(!fromProtocol.isEmpty, "no protocol exercises on '\(rehabDay.name)': \(rehabDay.exercises.map(\.exercise.name))")
            #expect(rehabDay.exercises.count <= 6)
        }
    }

    // MARK: Unit rules

    @Test("Double progression drops the load on the second short session, not the first")
    func twoStrikeRule() {
        let bench = Self.catalog.first { $0.name == "Barbell Bench Press" }!
        let short = [(weight: 135.0, reps: 5), (weight: 135.0, reps: 4), (weight: 135.0, reps: 3)]
        let first = ProgressiveOverloadService.nextLoad(exercise: bench, prescribedReps: "6-10", completedSets: short, priorShortSessions: 0)
        #expect(first?.change == .hold && first?.fellShort == true && first?.weight == 135)
        let second = ProgressiveOverloadService.nextLoad(exercise: bench, prescribedReps: "6-10", completedSets: short, priorShortSessions: 1)
        #expect(second?.change == .decrease && (second?.weight ?? 0) < 135)
        let hit = [(weight: 135.0, reps: 10), (weight: 135.0, reps: 10), (weight: 135.0, reps: 10)]
        let up = ProgressiveOverloadService.nextLoad(exercise: bench, prescribedReps: "6-10", completedSets: hit)
        #expect(up?.change == .increase && up?.fellShort == false)
    }

    @Test("Muscle keys map to the right group")
    func muscleMapping() {
        #expect(MuscleGroup.from("peroneus_longus") == .tibialis)
        #expect(MuscleGroup.from("extensor_carpi_radialis_longus") == .forearms)
        #expect(MuscleGroup.from("abductor_pollicis_longus") == .forearms)
        #expect(MuscleGroup.from("pronator_teres") == .forearms)
        #expect(MuscleGroup.from("longus_colli") == .neck)
        #expect(MuscleGroup.from("posterior_shoulder") == .shoulders)
        #expect(MuscleGroup.from("lower_leg") == .calves)
        #expect(MuscleGroup.from("gluteus_medius") == .glutes)
        #expect(MuscleGroup.from("flexor_digitorum_brevis") == .calves)
    }

    @Test("Protocol doses parse")
    func protocolDoses() {
        let row = SupabaseRehabProtocol(
            protocolId: "T", catalogId: "KNEE_ACL", rehabPhase: "acute",
            exerciseNames: ["A", "B", "C", "D"],
            setRepPrescription: ["3×10 RPE 2", "5×10 s RPE 3", "30 s each RPE 1", "3×1 min"],
            weeksTypical: 2
        )
        let a = row.prescription(at: 0)
        #expect(a?.sets == 3 && a?.reps == "10" && a?.rpe == 2)
        let b = row.prescription(at: 1)
        #expect(b?.sets == 5 && b?.reps == "10 sec" && b?.rpe == 3)
        let c = row.prescription(at: 2)
        #expect(c?.sets == 1 && c?.reps == "30 sec each" && c?.rpe == 1)
        let d = row.prescription(at: 3)
        #expect(d?.sets == 3 && d?.reps == "1 min" && d?.rpe == nil)
        #expect(row.prescription(at: 9) == nil)
    }

    @Test("A sore knee is judged on knee load, so a deadlift passes and a loaded squat does not")
    func jointSpecificGates() {
        let deadlift = Self.catalog.first { $0.name == "Conventional Deadlift" }!
        let squat = Self.catalog.first { $0.name == "Back Squat" }!
        let safety = engine(for: [Self.moderateKnee])
        #expect(safety.isUsable(deadlift), "deadlift blocked for a moderate knee")
        #expect(!safety.isUsable(squat), "back squat allowed for a moderate knee")
        let back = engine(for: [Self.mildBack])
        #expect(!back.isUsable(deadlift), "conventional deadlift allowed for a sore back")
    }

    // MARK: Helpers

    private func leadingNumber(_ text: String) -> Int {
        Int(text.prefix { $0.isNumber }) ?? 0
    }
}

private final class FixtureToken {}

private extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
