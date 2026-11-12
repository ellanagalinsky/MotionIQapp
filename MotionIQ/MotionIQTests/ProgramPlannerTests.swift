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
    static let prehab: [SupabasePrehabExercise] = load("prehab")
    static let rehab: [SupabaseRehabExercise] = load("rehab")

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
            "\(goal.displayName) · \(days)d × \(minutes)m · \(level.displayName) · \(injuries.map(\.name).joined(separator: ",").ifEmpty("no injury"))"
        }
    }

    func build(_ s: Scenario, programID: UUID = UUID()) async -> Program {
        let vm = ProgramBuilderViewModel()
        vm.exercises = Self.catalog
        vm.injuries = s.injuries
        vm.injuryCatalog = Self.injuryCatalog
        vm.rehabProtocols = Self.protocols
        vm.prehabCatalog = Self.prehab
        vm.rehabCatalog = Self.rehab
        vm.currentUser = User(name: "Test", experienceLevel: s.level, equipment: s.equipment)
        vm.selectedDaysPerWeek = s.days
        vm.selectedSessionMinutes = s.minutes
        return await vm.buildProgram(
            exercises: Self.catalog, duration: s.length, goal: s.goal, injuries: s.injuries, programID: programID
        )
    }

    /// One line per workout: enough to tell two plans apart.
    func fingerprint(_ program: Program) -> [String] {
        program.workouts.map { workout in
            "w\(workout.weekNumber)d\(workout.dayNumber) \(workout.name): "
                + workout.exercises.map { "\($0.exercise.name) \($0.sets)x\($0.reps)" }.joined(separator: " | ")
        }
    }

    func engine(for injuries: [Injury]) -> InjurySafetyEngine {
        InjurySafetyEngine(
            injuries: injuries,
            ruleIndex: InjuryRuleIndex(injuries: injuries, catalog: Self.injuryCatalog),
            contraindications: [:], modifications: []
        )
    }

    /// "Foundation · Upper A (Deload)" → "Upper A": the template's day name.
    static func dayName(of workout: Workout) -> String {
        let plain = workout.name.replacingOccurrences(of: " (Deload)", with: "")
        return plain.components(separatedBy: " · ").last ?? plain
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
        let strengthDays = Set(
            ProgramTemplates.phases(for: s.goal, days: s.days, totalWeeks: weeks, hasInjury: !s.injuries.isEmpty)
                .flatMap(\.days).filter { $0.kind == .strength }.map(\.name)
        )
        for workout in program.workouts {
            #expect(!workout.exercises.isEmpty, "\(s.label): '\(workout.name)' wk \(workout.weekNumber) is empty")
            let names = workout.exercises.map { $0.exercise.name.lowercased() }
            #expect(Set(names).count == names.count, "\(s.label): '\(workout.name)' repeats an exercise: \(names)")
            // The same movement under two implements is still a repeat
            let movements = workout.exercises.map { $0.exercise.movementKey }
            #expect(Set(movements).count == movements.count,
                    "\(s.label): '\(workout.name)' wk \(workout.weekNumber) has one movement twice: \(names)")
            // A strength day takes at most two lunges, hinges or squats (the
            // rehab opener is the injury's own dose and is not counted; skill
            // and station days are built from slots that ask for more)
            if strengthDays.contains(Self.dayName(of: workout)) {
                let planned = workout.exercises.filter {
                    !$0.exercise.isTherapeutic && $0.coachNote?.contains("protocol") != true
                        && $0.exercise.rawPattern != "gait_locomotion"
                }
                for pattern in [MovementPattern.squat, .lunge, .hinge] {
                    let count = planned.filter { $0.exercise.pattern == pattern }.count
                    #expect(count <= 2, "\(s.label): '\(workout.name)' wk \(workout.weekNumber) has \(count) \(pattern) lifts: \(names)")
                }
            }
            // Every week fits the session length the person chose (the
            // planner's own tolerance is five minutes)
            #expect(workout.estimatedDuration <= s.minutes + 5,
                    "\(s.label): '\(workout.name)' wk \(workout.weekNumber) is \(workout.estimatedDuration) min for a \(s.minutes) min session")
            for item in workout.exercises {
                #expect(item.sets >= 1, "\(s.label): \(item.exercise.name) has \(item.sets) sets")
                #expect(!item.reps.isEmpty, "\(s.label): \(item.exercise.name) has no reps")
                if !s.injuries.isEmpty {
                    // A row the diagnosis protocol prescribes is judged as prescribed
                    let prescribedFor = item.coachNote?.contains("protocol") == true ? s.injuries.first?.id : nil
                    #expect(safety.isUsable(item.exercise, prescribedFor: prescribedFor),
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

    @Test("Every session length the picker offers is honoured, in every week")
    func sessionLengths() async {
        let goals: [Goal] = [.strength, .rehabStrength, .rehabilitation, .calisthenics, .hyroxConditioning]
        for minutes in [30, 45, 75] {
            for goal in goals {
                // The longest prescriptions belong to the most experienced
                for level in [ExperienceLevel.beginner, .intermediate, .elite] {
                    for injuries in [[], [Self.moderateKnee]] as [[Injury]] {
                        if goal.requiresActiveInjury && injuries.isEmpty { continue }
                        if let minimum = goal.minimumExperience, level.rank < minimum.rank { continue }
                        let s = Scenario(goal: goal, days: 4, level: level, injuries: injuries, minutes: minutes)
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
            let fromProtocol = rehabDay.exercises.filter { $0.coachNote?.contains("protocol") == true }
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

    // MARK: The six walkthrough problems (2026-11-10)

    @Test("Upper days end with triceps and biceps work, whatever the draw")
    func upperDaysGetArmAccessories() async {
        for _ in 0..<6 {
            let s = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [])
            let program = await build(s)
            let upperA = program.workouts.first { $0.weekNumber == 1 && $0.name == "Upper A" }
            #expect(upperA != nil)
            guard let upperA else { continue }
            let names = upperA.exercises.map(\.exercise.name)
            #expect(upperA.exercises.contains { SlotFamily.isolation(.triceps).matches($0.exercise) }, "no triceps accessory: \(names)")
            #expect(upperA.exercises.contains { SlotFamily.isolation(.biceps).matches($0.exercise) }, "no biceps accessory: \(names)")
        }
    }

    @Test("Lower days keep their isolation work")
    func lowerDaysGetAccessories() async {
        for _ in 0..<6 {
            let s = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [])
            let program = await build(s)
            for (day, muscles) in [("Lower A", [MuscleGroup.hamstrings, .calves]), ("Lower B", [.quadriceps, .glutes])] {
                guard let workout = program.workouts.first(where: { $0.weekNumber == 1 && $0.name == day }) else {
                    Issue.record("no \(day) in week 1")
                    continue
                }
                let names = workout.exercises.map(\.exercise.name)
                #expect(muscles.contains { muscle in
                    workout.exercises.contains { SlotFamily.isolation(muscle).matches($0.exercise) }
                }, "\(day) has no isolation work for \(muscles): \(names)")
            }
        }
    }

    @Test("A movement is one movement whatever the implement")
    func movementKeys() {
        func key(_ name: String) -> String { Exercise(name: name).movementKey }
        #expect(key("Barbell Reverse Lunge") == key("Reverse Lunge"))
        #expect(key("Reverse Lunge (Dumbbell)") == key("Reverse Lunge"))
        #expect(key("Banded Hip Thrust") == key("Barbell Hip Thrust"))
        #expect(key("Standing Calf Raise (Dumbbell)") == key("Standing Barbell Calf Raise"))
        #expect(key("Single-Leg Calf Raise (Dumbbell)") == key("Single Leg Calf Raise"))
        #expect(key("Clamshell with Band") == key("Banded Clamshell"))
        #expect(key("Clock Lunge") != key("Reverse Lunge"))
        #expect(key("Seated Calf Raise") != key("Standing Calf Raise"))
        #expect(key("Incline Dumbbell Press") != key("Dumbbell Bench Press"))
        #expect(key("Romanian Deadlift") != key("Single-Leg Romanian Deadlift"))
    }

    @Test("Every catalog row has its own id")
    func exerciseIDsAreUnique() {
        var seen: [UUID: String] = [:]
        for exercise in Self.catalog {
            if let other = seen[exercise.id] {
                Issue.record("\(exercise.name) and \(other) share the id \(exercise.id)")
            }
            seen[exercise.id] = exercise.name
        }
        let rehabIDs = Self.rehab.map { $0.toExercise().id }
        #expect(Set(rehabIDs).count == rehabIDs.count, "rehab rows share ids")
        // Short ids keep the mapping they always had
        #expect(SupabaseService.stableUUID(from: "EX0061").uuidString == "45583030-3631-4000-8000-000000000000")
        #expect(SupabaseService.stableUUID(from: "REHAB_QUADRICEP_004") != SupabaseService.stableUUID(from: "REHAB_QUADRICEP_006"))
        #expect(SupabaseService.stableUUID(from: "REHAB_QUADRICEP_004") == SupabaseService.stableUUID(from: "REHAB_QUADRICEP_004"))
    }

    @Test("Kilogram lifters are stepped in kilogram plates and told so in kilograms")
    func kilogramProgression() {
        let rdl = Self.catalog.first { $0.name == "Romanian Deadlift" }!
        let bench = Self.catalog.first { $0.name == "Barbell Bench Press" }!
        let kg = WeightUnit.kilograms
        func sets(_ kilos: Double, _ reps: Int, _ count: Int = 4) -> [(weight: Double, reps: Int)] {
            Array(repeating: (weight: kg.toLbs(kilos), reps: reps), count: count)
        }

        // The walkthrough case: 60 kg for four sets of 8 on a 6-8 lift
        let up = ProgressiveOverloadService.nextLoad(exercise: rdl, prescribedReps: "6-8", completedSets: sets(60, 8), unit: kg)
        #expect(up?.change == .increase)
        #expect(abs(kg.display(lbs: up?.weight ?? 0) - 62.5) < 0.01, "next load was \(kg.display(lbs: up?.weight ?? 0)) kg")
        #expect(up?.note.contains("62.5 kg") == true && up?.note.contains("60 kg") == true, "note: \(up?.note ?? "")")
        #expect(up?.note.contains("lb") == false, "note still in pounds: \(up?.note ?? "")")
        #expect(kg.format(lbs: up?.weight ?? 0) == "62.5 kg")

        // Upper body at a barbell weight moves 2.5 kg; a light dumbbell moves 1 kg
        let benchUp = ProgressiveOverloadService.nextLoad(exercise: bench, prescribedReps: "3-6", completedSets: sets(60, 6), unit: kg)
        #expect(abs(kg.display(lbs: benchUp?.weight ?? 0) - 62.5) < 0.01)
        let curl = Self.catalog.first { $0.name == "Hammer Curl" }!
        let curlUp = ProgressiveOverloadService.nextLoad(exercise: curl, prescribedReps: "6-10", completedSets: sets(8, 10, 3), unit: kg)
        #expect(abs(kg.display(lbs: curlUp?.weight ?? 0) - 9) < 0.01, "light dumbbell went to \(kg.display(lbs: curlUp?.weight ?? 0)) kg")

        // Pounds behave as they always did
        let pounds = ProgressiveOverloadService.nextLoad(
            exercise: rdl, prescribedReps: "6-8",
            completedSets: Array(repeating: (weight: 130.0, reps: 8), count: 4)
        )
        #expect(pounds?.weight == 135 && pounds?.note.contains("135 lb") == true)

        // Halves show, whole numbers stay whole
        #expect(WeightUnit.pounds.format(lbs: 137.5) == "137.5 lb")
        #expect(WeightUnit.pounds.format(lbs: 135) == "135 lb")
        #expect(kg.format(lbs: kg.toLbs(60)) == "60 kg")
    }

    @Test("The planner's advice, the load note and the person's own note are separate fields")
    func notesAreSeparate() async throws {
        // Old saved workouts, which have neither new field, still decode
        let exercise = Self.catalog.first { $0.name == "Walking Lunge" }!
        let old = WorkoutExercise(exercise: exercise, notes: "mine")
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        json.removeValue(forKey: "coachNote")
        json.removeValue(forKey: "loadNote")
        let decoded = try JSONDecoder().decode(WorkoutExercise.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.notes == "mine" && decoded.coachNote == nil && decoded.loadNote == nil)

        // The planner writes advice to coachNote and leaves notes to the person
        let s = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [Self.moderateKnee])
        let program = await build(s)
        let items = program.workouts.flatMap(\.exercises)
        #expect(items.allSatisfy { $0.notes == nil }, "the planner wrote into the person's notes")
        #expect(items.contains { $0.coachNote?.contains("protocol") == true }, "no protocol advice on any lift")
    }

    @Test("The same programme id plans the same programme")
    func sameSeedSamePlan() async {
        let id = UUID()
        let s = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [Self.moderateKnee])
        let first = fingerprint(await build(s, programID: id))
        let second = fingerprint(await build(s, programID: id))
        #expect(first == second)
        let other = fingerprint(await build(s, programID: UUID()))
        #expect(first != other, "two programme ids drew the same plan")
    }

    @Test("The gates follow the rehab phase")
    func phaseMovesTheGates() {
        func knee(daysAgo: Double, pain: Int, phase: RehabPhase? = nil) -> Injury {
            Injury(name: "ACL Sprain / Tear", bodyPart: .kneeLeft, side: .left, severity: .moderate,
                   dateReported: Date().addingTimeInterval(-daysAgo * 86_400), painScore: pain,
                   catalogId: "KNEE_ACL", phaseOverride: phase)
        }
        let squat = Self.catalog.first { $0.name == "Back Squat" }!
        let lunge = Self.catalog.first { $0.name == "Walking Lunge" }!
        let deadlift = Self.catalog.first { $0.name == "Romanian Deadlift" }!

        let acute = knee(daysAgo: 21, pain: 8)
        #expect(acute.currentPhase == .acute)
        #expect(InjurySafetyEngine.gatingSeverity(for: acute) == .severe)
        #expect(!engine(for: [acute]).isUsable(lunge) && !engine(for: [acute]).isUsable(squat))
        #expect(engine(for: [acute]).isUsable(deadlift))

        let subacute = knee(daysAgo: 21, pain: 3)
        #expect(subacute.currentPhase == .subacute)
        #expect(InjurySafetyEngine.gatingSeverity(for: subacute) == .moderate)
        #expect(engine(for: [subacute]).isUsable(lunge) && !engine(for: [subacute]).isUsable(squat))

        let returning = knee(daysAgo: 60, pain: 1)
        #expect(returning.currentPhase == .returnToFunction)
        #expect(InjurySafetyEngine.gatingSeverity(for: returning) == .mild)
        #expect(engine(for: [returning]).isUsable(squat), "loaded squats should be back at return to function")

        // The signature the re-planner watches moves with the phase, not with pain alone
        var samePhase = subacute
        samePhase.painScore = 4
        #expect(ProgramReplanner.signature(for: [subacute]) == ProgramReplanner.signature(for: [samePhase]))
        var nextPhase = subacute
        nextPhase.painScore = 1
        nextPhase.dateReported = Date().addingTimeInterval(-60 * 86_400)
        #expect(ProgramReplanner.signature(for: [subacute]) != ProgramReplanner.signature(for: [nextPhase]))
        var resolved = subacute
        resolved.isActive = false
        #expect(ProgramReplanner.signature(for: [resolved]).isEmpty)
    }

    @Test("Rehab rows suit the phase: gentle first, loaded later, hops and jumps last")
    func rehabRowsFollowThePhase() async {
        func knee(_ phase: RehabPhase) -> Injury {
            Injury(name: "ACL Sprain / Tear", bodyPart: .kneeLeft, side: .left, severity: .moderate,
                   dateReported: Date().addingTimeInterval(-21 * 86_400), painScore: 3,
                   catalogId: "KNEE_ACL", phaseOverride: phase)
        }
        let pogo = Self.catalog.first { $0.name == "Single Leg Pogo Hop" }!
        let rope = Self.catalog.first { $0.name == "Jump Rope" }!
        let boxJump = Self.catalog.first { $0.name == "Box Jump" }!
        let extension_ = Self.catalog.first { $0.name == "Terminal Knee Extension" }!
        #expect(pogo.isTherapeutic && rope.isTherapeutic && boxJump.isTherapeutic)

        // The engine: nothing above a bridge or a shuffle until return to
        // function, jump rope from there, hops and jumps at return to sport
        for phase in [RehabPhase.acute, .subacute] {
            let safety = engine(for: [knee(phase)])
            #expect(!safety.isUsable(pogo) && !safety.isUsable(rope) && !safety.isUsable(boxJump), "\(phase)")
            #expect(safety.isUsable(extension_), "\(phase)")
        }
        let function = engine(for: [knee(.returnToFunction)])
        #expect(function.isUsable(rope) && !function.isUsable(pogo))
        let sport = engine(for: [knee(.returnToSport)])
        #expect(sport.isUsable(pogo) && sport.isUsable(rope) && sport.isUsable(boxJump))

        // Load: while acute, only gentle rows work the injured joint
        let splitSquat = Self.catalog.first { $0.name == "Rear Foot Elevated Split Squat" }!
        let sled = Self.catalog.first { $0.name == "Sled Push" }!
        let miniSquat = Self.catalog.first { $0.name == "Mini Squat" }!
        #expect(splitSquat.isTherapeutic && splitSquat.jointLoadTier == 2 && miniSquat.jointLoadTier == 1)
        let acute = engine(for: [knee(.acute)])
        #expect(!acute.isUsable(splitSquat) && !acute.isUsable(sled))
        #expect(acute.isUsable(miniSquat))
        let subacute = engine(for: [knee(.subacute)])
        #expect(subacute.isUsable(splitSquat) && subacute.isUsable(sled))

        // The rehab catalog's copy of a row keeps the main row's scores and
        // gains its own phase label, and the engine reads both
        let scored = Dictionary(Self.catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        func rehabCopy(_ name: String) -> Exercise {
            ProgramBuilderViewModel.rehabRow(Self.rehab.first { $0.name == name }!, scored: scored)
        }
        let splitSquatCopy = rehabCopy("Rear Foot Elevated Split Squat")
        #expect(splitSquatCopy.jointLoadTier == 2 && splitSquatCopy.rehabPhaseLabel == .subacute)
        #expect(rehabCopy("Box Jump").exerciseType == "plyometric" && rehabCopy("Box Jump").impactLoad == 8)
        #expect(!acute.isUsable(splitSquatCopy) && subacute.isUsable(splitSquatCopy))
        // Filed as subacute, scored gentle: the label keeps it out of the acute phase
        let stepDown = rehabCopy("Step Down (Eccentric)")
        #expect(stepDown.jointLoadTier == 1 && !acute.isUsable(stepDown) && subacute.isUsable(stepDown))
        // Filed as acute: there from the first day
        #expect(acute.isUsable(rehabCopy("Supine Knee Extension ROM")))
        // Filed as return to function: waits for it, unless the protocol prescribes it
        let legPress = rehabCopy("Single-Leg Leg Press")
        #expect(legPress.rehabPhaseLabel == .returnToFunction)
        #expect(!subacute.isUsable(legPress) && function.isUsable(legPress))

        // An arm injury does not hold back a hop drill
        let shoulder = Injury(name: "Shoulder pain", bodyPart: .shoulderLeft, side: .left, severity: .moderate,
                              dateReported: Date().addingTimeInterval(-21 * 86_400), painScore: 3)
        #expect(engine(for: [shoulder]).isUsable(pogo))

        // The diagnosis protocol is not second-guessed for its own injury
        // (a calf strain's brings bounding back at return to function), but
        // a second injury still has its say
        let calf = Injury(name: "Calf strain", bodyPart: .lowerLegLeft, side: .left, severity: .moderate,
                          dateReported: Date().addingTimeInterval(-60 * 86_400), painScore: 2,
                          catalogId: "CALF_STRAIN", phaseOverride: .returnToFunction)
        #expect(!engine(for: [calf]).isUsable(boxJump))
        #expect(engine(for: [calf]).isUsable(boxJump, prescribedFor: calf.id))
        #expect(!engine(for: [calf, knee(.subacute)]).isUsable(boxJump, prescribedFor: calf.id))

        // The plans: every row of an acute knee's programmes passes the engine
        for goal in [Goal.rehabilitation, .rehabStrength, .strength, .hyroxConditioning] {
            let s = Scenario(goal: goal, days: 4, level: .intermediate, injuries: [knee(.acute)])
            checkInvariants(await build(s), s)
        }

        // A subacute knee meets no impact drill in a rehab programme
        let early = await build(Scenario(goal: .rehabilitation, days: 4, level: .intermediate, injuries: [knee(.subacute)]))
        let jolts = early.workouts.flatMap(\.exercises).filter { $0.exercise.impactLoad > 4 }
        #expect(jolts.isEmpty, "impact work for a subacute knee: \(Set(jolts.map(\.exercise.name)))")

        // At return to sport the protocol's hop work arrives on the rehab
        // days, from the protocol and from nowhere else; mobility days never
        // hold power or impact drills
        let late = await build(Scenario(goal: .rehabilitation, days: 4, level: .intermediate, injuries: [knee(.returnToSport)]))
        let hops = late.workouts.filter { $0.name.contains("Rehab Session") }.flatMap(\.exercises)
            .filter { $0.exercise.impactLoad >= 7 }
        #expect(!hops.isEmpty, "no hop work at return to sport")
        #expect(hops.allSatisfy { $0.coachNote?.contains("protocol") == true },
                "hop work from outside the protocol: \(Set(hops.map(\.exercise.name)))")
        for programme in [early, late] {
            let mobility = programme.workouts.filter { $0.name.contains("Mobility") }.flatMap(\.exercises)
            #expect(!mobility.isEmpty)
            let power = mobility.filter { $0.exercise.impactLoad > 4 || $0.exercise.exerciseType == "plyometric" }
            #expect(power.isEmpty, "power drills on a mobility day: \(Set(power.map(\.exercise.name)))")
        }
    }

    @Test("Running gives way to a bike or rower, kept steady while the injury is fresh")
    func cardioStandIn() {
        func ankle(_ phase: RehabPhase) -> Injury {
            Injury(name: "Ankle sprain", bodyPart: .ankleFootLeft, side: .left, severity: .moderate,
                   dateReported: Date().addingTimeInterval(-21 * 86_400), painScore: 3, phaseOverride: phase)
        }
        for phase in [RehabPhase.acute, .subacute] {
            let injuries = [ankle(phase)]
            let safety = engine(for: injuries)
            let item = SyntheticExercises.runItem(.intervals, experience: .intermediate, injuries: injuries,
                                                  isBlocked: { !safety.isUsable($0) })
            #expect(item.exercise.name == "Bike or Rower Intervals", "\(phase): \(item.exercise.name)")
            // The stand-in is seated cardio, not gait: the engine lets it through
            #expect(safety.isUsable(item.exercise), "the stand-in is blocked in the \(phase) phase")
            #expect(item.reps.contains(phase == .acute ? "steady" : "hard"), "\(phase): \(item.reps)")
        }
        let run = SyntheticExercises.runItem(.intervals, experience: .intermediate, injuries: [])
        #expect(run.exercise.name == "Run Intervals" && run.reps.contains("km"))
    }

    @Test("A re-plan follows the injury and keeps what the person has done")
    func replanFollowsTheInjury() async {
        let id = UUID()
        let injuryID = UUID()
        func knee(daysAgo: Double, pain: Int) -> Injury {
            Injury(id: injuryID, name: "ACL Sprain / Tear", bodyPart: .kneeLeft, side: .left, severity: .moderate,
                   dateReported: Date().addingTimeInterval(-daysAgo * 86_400), painScore: pain, catalogId: "KNEE_ACL")
        }
        let before = knee(daysAgo: 21, pain: 3)      // subacute
        let after = knee(daysAgo: 60, pain: 1)       // return to function

        var current = await build(Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [before]), programID: id)
        #expect(current.injurySignature == ProgramReplanner.signature(for: [before]))
        // Week 1 is done; week 2 carries a logged load, its note and the person's own note
        current.currentWeek = 2
        for index in current.workouts.indices where current.workouts[index].weekNumber == 1 {
            current.workouts[index].isCompleted = true
        }
        var marked: (workout: Int, exercise: Int)?
        outer: for w in current.workouts.indices where current.workouts[w].weekNumber == 2 {
            for e in current.workouts[w].exercises.indices where current.workouts[w].exercises[e].exercise.name.contains("Deadlift") {
                current.workouts[w].exercises[e].prescribedWeightLbs = 137.8
                current.workouts[w].exercises[e].loadNote = "Up from 60 kg"
                current.workouts[w].exercises[e].notes = "use straps"
                marked = (w, e)
                break outer
            }
        }
        #expect(marked != nil, "no deadlift in week 2 to mark")
        let weekOne = current.workouts.filter { $0.weekNumber == 1 }
        let lowerBefore = current.workouts.filter { $0.weekNumber >= 2 && $0.name.contains("Lower") }
        #expect(!lowerBefore.contains { $0.exercises.contains { $0.exercise.pattern == .squat && !$0.exercise.isTherapeutic } },
                "a subacute moderate knee was given a loaded squat")

        let fresh = await build(Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [after]), programID: id)
        let outcome = ProgramReplanner.merge(current: current, fresh: fresh)
        let merged = outcome.program

        // What is done stays exactly as it was
        #expect(merged.workouts.filter { $0.weekNumber == 1 } == weekOne)
        #expect(merged.workouts.map(\.id) == current.workouts.map(\.id))
        #expect(!outcome.changedWorkouts.isEmpty && outcome.changedWorkouts.allSatisfy { $0.weekNumber >= 2 })

        // What is ahead follows the injury: loaded squats are back, the opener is the new phase's
        let lowerAfter = merged.workouts.filter { $0.weekNumber >= 2 && $0.name.contains("Lower") }
        #expect(lowerAfter.contains { $0.exercises.contains { $0.exercise.pattern == .squat && !$0.exercise.isTherapeutic } },
                "no loaded squat came back at return to function")
        let advice = lowerAfter.flatMap(\.exercises).compactMap(\.coachNote)
        #expect(advice.contains { $0.contains("Return to Function protocol") }, "opener advice: \(Set(advice))")
        #expect(!advice.contains { $0.contains("Subacute protocol") })

        // The lift the person logged keeps its load, its load note and their own note
        if let marked {
            let name = current.workouts[marked.workout].exercises[marked.exercise].exercise.name
            let kept = merged.workouts[marked.workout].exercises.first { $0.exercise.name == name }
            #expect(kept != nil, "\(name) left week 2 after the re-plan")
            #expect(kept?.prescribedWeightLbs == 137.8 && kept?.loadNote == "Up from 60 kg" && kept?.notes == "use straps")
        }

        // Planning again with nothing changed changes nothing
        let again = await build(Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [after]), programID: id)
        #expect(ProgramReplanner.merge(current: merged, fresh: again).changedWorkouts.isEmpty)
    }

    @Test("The activation pair rotates between the days that open with one")
    func openerRotates() async {
        let s = Scenario(goal: .strength, days: 4, level: .intermediate, injuries: [Self.moderateKnee])
        let program = await build(s)
        func activation(_ day: String) -> [String] {
            program.workouts.first { $0.weekNumber == 1 && $0.name == day }?
                .exercises.filter { $0.coachNote?.hasPrefix("Activation") == true }.map(\.exercise.name) ?? []
        }
        let a = activation("Lower A"), b = activation("Lower B")
        #expect(a.count == 2 && b.count == 2, "openers were \(a) and \(b)")
        #expect(a != b, "both lower days opened with \(a)")
    }

    @Test("A session is counted once however many sets it has")
    func sessionsAreCountedOnce() {
        let profile = UserStrengthProfileService(userID: "test")
        let exercise = UUID(), workout = UUID()
        for set in 1...4 {
            profile.recordSet(ExerciseSetLog(exerciseId: exercise, workoutId: workout, setNumber: set, repsCompleted: 8, weightUsedLbs: 135))
        }
        #expect(profile.record(for: exercise)?.totalSessions == 1)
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
