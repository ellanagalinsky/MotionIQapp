import SwiftUI

@Observable
class ProgramBuilderViewModel {
    enum BuilderStep: Int, CaseIterable {
        case duration
        case goal
        case schedule
        case generating
        case review
    }

    var builderStep: BuilderStep = .duration
    var selectedDuration: ProgramLength?
    var selectedGoal: Goal?
    var selectedDaysPerWeek: Int = 3
    var selectedSessionMinutes: Int = 45
    var generatedProgram: Program?
    var isGenerating = false

    /// Exercises from Supabase — set by the view before generation.
    var exercises: [Exercise] = []

    /// User injuries — set by the view for injury-aware program generation.
    var injuries: [Injury] = []

    /// Exercises paused by a recent pain report — excluded from every pool.
    var suppressedExerciseIDs: Set<UUID> = []

    /// Rule applied to every exercise of the finished program. Some rehab
    /// days build exercises on the fly with fresh ids, so the id set above
    /// can't catch everything; this can.
    var exclusionRule: ((Exercise) -> Bool)? = nil

    /// Recommended starting load from the user's strength history — set by the view.
    var startingLoad: ((Exercise, String) -> Double?)? = nil

    /// Clinical contraindication mapping from Supabase.
    var clinicalMapping: [BodyPart: Set<MuscleGroup>] = [:]

    /// Contraindication rows for the person's injuries, keyed by
    /// exercise.id.uuidString.lowercased().
    var contraindications: [String: [ContraindicationRow]] = [:]

    /// Catalog modification instructions (coaching notes per lift and injury).
    var modifications: [ExerciseModification] = []

    /// Prehab catalog from Supabase — used to build the activation
    /// Block A at the start of every generated session.
    var prehabCatalog: [SupabasePrehabExercise] = []

    /// Therapeutic rehab exercises. Injected into rehab and hybrid days.
    var rehabCatalog: [SupabaseRehabExercise] = []

    /// Progression catalog: easier and harder versions of a lift per injury.
    var progressionCatalog: [SupabaseProgression] = []

    /// Clinical injury catalog from Supabase. Drives per-diagnosis
    /// tolerances and the resolution of injuries to rule rows.
    var injuryCatalog: [SupabaseInjury] = []

    /// Current user profile: experience level and equipment.
    var currentUser: User? = nil

    private var experienceLevel: ExperienceLevel {
        currentUser?.experienceLevel ?? .intermediate
    }

    /// Starts the schedule from the person's experience level, once.
    private var didSuggestSchedule = false
    func suggestScheduleIfNeeded() {
        guard !didSuggestSchedule else { return }
        didSuggestSchedule = true
        let suggested = TrainingSchedule.suggested(for: experienceLevel)
        selectedDaysPerWeek = suggested.daysPerWeek
        selectedSessionMinutes = suggested.sessionMinutes
    }

    var canAdvance: Bool {
        switch builderStep {
        case .duration: selectedDuration != nil
        case .goal: selectedGoal != nil
        case .schedule: true
        case .generating: false
        case .review: generatedProgram != nil
        }
    }

    func advance() {
        switch builderStep {
        case .duration:
            withAnimation { builderStep = .goal }
        case .goal:
            withAnimation { builderStep = .schedule }
        case .schedule:
            withAnimation { builderStep = .generating }
            generateProgram()
        case .generating, .review:
            break
        }
    }

    func goBack() {
        switch builderStep {
        case .duration: break
        case .goal: withAnimation { builderStep = .duration }
        case .schedule: withAnimation { builderStep = .goal }
        case .generating, .review: withAnimation { builderStep = .schedule }
        }
    }

    func generateProgram() {
        isGenerating = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))

            guard let duration = selectedDuration, let goal = selectedGoal else { return }

            generatedProgram = applyExclusions(to: await buildProgram(
                exercises: exercises,
                duration: duration,
                goal: goal,
                injuries: injuries
            ))
            isGenerating = false
            withAnimation { builderStep = .review }
        }
    }

    /// Last line of defence: anything the exclusion rule rejects is dropped
    /// from every workout, whichever pool it came from.
    private func applyExclusions(to program: Program) -> Program {
        guard let rule = exclusionRule else { return program }
        var result = program
        for w in result.workouts.indices {
            let kept = result.workouts[w].exercises.filter { !rule($0.exercise) }
            guard kept.count != result.workouts[w].exercises.count else { continue }
            result.workouts[w].exercises = kept.enumerated().map { index, item in
                var renumbered = item
                renumbered.order = index
                return renumbered
            }
        }
        return result
    }

    // MARK: - Program Builder

    /// Builds a `Program` from the catalog: the goal and schedule pick a
    /// week template (`ProgramTemplates`), each day's pool runs through the
    /// injury safety pipeline, and `ProgramPlanner` fills the template's
    /// slots, balances weekly volume per muscle and expands the weeks.
    private func buildProgram(
        exercises allExercises: [Exercise],
        duration: ProgramLength,
        goal: Goal,
        injuries: [Injury] = []
    ) async -> Program {
        let programId = UUID()
        let trainingGoal = goal.trainingGoal
        let level = experienceLevel
        let generator = WorkoutGenerator(clinicalMapping: clinicalMapping)
        let activeInjuries = injuries.filter(\.isActive)
        // The clinical rule rows are keyed by diagnosis ids; resolve the
        // person's injuries to them once for the whole build.
        let ruleIndex = InjuryRuleIndex(injuries: activeInjuries, catalog: injuryCatalog)
        let schedule = TrainingSchedule(daysPerWeek: selectedDaysPerWeek, sessionMinutes: selectedSessionMinutes)
        print("[ProgramBuilder] \(goal.displayName) \(duration.rawValue)w, \(schedule.daysPerWeek) days × \(schedule.sessionMinutes) min, \(level.displayName); rule index: \(ruleIndex.allInjuryIDs.count) clinical rows for \(activeInjuries.count) injuries")

        // Only what the person can actually do. Calisthenics uses bodyweight
        // and the bars, bench or band they own, never loaded kit.
        var equipment = currentUser?.equipment ?? []
        if goal == .calisthenics {
            let allowed: Set<Equipment> = [.bodyweight, .pullUpBar, .bench, .resistanceBands]
            equipment = equipment.filter(allowed.contains)
            if equipment.isEmpty { equipment = [.bodyweight] }
        }
        let exercises = EquipmentAvailability.allowed(
            allExercises.filter { !suppressedExerciseIDs.contains($0.id) },
            equipment: equipment
        ).shuffled()

        let tolerance = InjuryToleranceBuilder.build(from: activeInjuries, catalog: injuryCatalog)

        // Block A prehab picks, shared by every hybrid day
        let prehabBlockPool: [Exercise] = activeInjuries.isEmpty
            ? []
            : Self.dedupedByName(PrehabSelector.selectBlockA(from: prehabCatalog, injuries: activeInjuries, limit: 4))

        // The rehab catalog, narrowed to the injured regions and the current
        // rehab phase (pain from check-ins, time since onset)
        let rehabExercises = EquipmentAvailability.allowed(
            rehabCatalog.map { $0.toExercise() }.filter { !suppressedExerciseIDs.contains($0.id) },
            equipment: equipment,
            floor: 1
        )
        let injuredRegionKeys = ExerciseFilterService.injuredRegionKeys(from: activeInjuries)
        let injuredRegionMatchTokens = Self.expandRegionSynonyms(injuredRegionKeys)
        let painByInjury = Dictionary(activeInjuries.compactMap { inj -> (UUID, [Double])? in
            guard let p = inj.painScore else { return nil }
            return (inj.id, [Double(p)])
        }, uniquingKeysWith: { first, _ in first })
        let currentRehabPhase = RehabPhaseEngine.worstPhase(across: activeInjuries, painByInjury: painByInjury)
        let regionFilteredRehab: [Exercise] = {
            let phaseFiltered = rehabExercises.filter { ex in
                if !injuredRegionMatchTokens.isEmpty, let focus = ex.injuryPreventionFocus?.lowercased() {
                    let matches = injuredRegionMatchTokens.contains(where: { focus.contains($0) })
                    if !matches { return false }
                }
                return RehabPhaseEngine.allows(ex, in: currentRehabPhase)
            }
            if phaseFiltered.isEmpty && !rehabExercises.isEmpty {
                return rehabExercises.filter { RehabPhaseEngine.allows($0, in: currentRehabPhase) }
            }
            return phaseFiltered
        }()
        print("[ProgramBuilder] regionFilteredRehab: \(regionFilteredRehab.count) / \(rehabExercises.count) (regions=\(injuredRegionMatchTokens.sorted()))")

        let phases = ProgramTemplates.phases(
            for: goal, days: schedule.daysPerWeek, totalWeeks: duration.rawValue, hasInjury: !activeInjuries.isEmpty
        )

        // Modification notes gathered while pools are classified; read back
        // when the planner prescribes a lift.
        var modificationNotes: [UUID: String] = [:]
        let progressions = progressionCatalog
        func injuriesAffecting(_ day: DayPlan) -> [Injury] {
            activeInjuries.filter { Self.injuryAffectsWorkout(injury: $0, focus: day.focus) }
        }

        let context = ProgramPlanner.Context(
            trainingGoal: trainingGoal,
            experience: level,
            schedule: schedule,
            injuries: activeInjuries,
            generator: generator,
            startingLoad: startingLoad,
            noteFor: { day, exercise in
                var notes: [String] = []
                if let note = modificationNotes[exercise.id] { notes.append(note) }
                if let regress = ProgressionSelector.regressionNote(
                    for: exercise, injuries: injuriesAffecting(day), catalog: progressions, ruleIndex: ruleIndex
                ) {
                    notes.append(regress)
                }
                return notes.isEmpty ? nil : notes.joined(separator: " ")
            }
        )
        let planner = ProgramPlanner(context: context)

        /// A day's strength pool: deduplicated, guarded against every active
        /// injury, then classified for the injuries that affect this day.
        func strengthPool(_ day: DayPlan) -> [Exercise] {
            let affecting = injuriesAffecting(day)
            let base: [Exercise]
            switch day.kind {
            case .conditioning:
                base = exercises                                    // stations include rehab-flagged sled rows
            case .skill:
                base = exercises.filter { !$0.isTherapeutic && $0.isCalisthenicsFriendly }
            default:
                // Strength rows, plus rehab-flagged rows the catalog also
                // rates as strength work (they carry a strength tier)
                base = exercises.filter { !$0.isTherapeutic || $0.strengthTier != nil }
            }
            let guarded = InjuryContraindicationGuard.filter(Self.dedupedByName(base), injuries: activeInjuries)
            guard !affecting.isEmpty else { return guarded }
            let classified = ExerciseClassifier.classifyExercises(
                exercises: guarded, injuries: affecting,
                contraindications: contraindications, modifications: modifications, ruleIndex: ruleIndex
            )
            for (exercise, note) in classified.modifiedExercises { modificationNotes[exercise.id] = note }
            print("[ProgramBuilder] '\(day.name)' classifier: \(classified.safeExercises.count) safe, \(classified.modifiedExercises.count) modified, \(classified.blockedExercises.count) blocked, \(classified.rehabExercises.count) rehab")
            var pool = classified.safeExercises + classified.modifiedExercises.map(\.0)
            // Rehab-flagged rows with a strength tier (calf raises, leg curls)
            // stay available as accessories; stations keep every rehab row
            pool += classified.rehabExercises.filter { day.kind == .conditioning || $0.strengthTier != nil }
            return pool
        }

        /// A whole rehab or mobility day from the PT pipeline.
        func therapeuticDay(_ day: DayPlan) -> [WorkoutExercise] {
            let isMobility = day.kind == .mobility
            let mainRows = exercises.filter { ex in
                isMobility ? (ex.pattern == .mobility || ex.isPrehab) : (ex.isTherapeutic || ex.isIsometric)
            }
            var pool = InjuryContraindicationGuard.filter(Self.dedupedByName(mainRows + regionFilteredRehab), injuries: activeInjuries)
            if !activeInjuries.isEmpty {
                let classified = ExerciseClassifier.classifyExercises(
                    exercises: pool, injuries: activeInjuries,
                    contraindications: contraindications, modifications: modifications, ruleIndex: ruleIndex
                )
                pool = classified.rehabExercises + classified.safeExercises
            }
            let items = generator.generateWorkout(
                from: FilterResult(exercises: pool.shuffled(), substitutions: [:]),
                goal: .rehab,
                injuries: activeInjuries,
                injuryTolerance: tolerance,
                splitFocus: isMobility ? .mobility : .rehab,
                excludedExerciseIDs: []
            )
            return items.enumerated().map { i, item in
                WorkoutExercise(exercise: item.exercise, sets: item.sets, reps: item.reps,
                                restSeconds: isMobility ? 30 : 60, notes: nil, order: i)
            }
        }

        /// Activation and rehab work that opens a hybrid day when one of the
        /// person's injuries affects it: two prehab picks, two rehab rows.
        func opener(_ day: DayPlan) -> [WorkoutExercise] {
            let affecting = injuriesAffecting(day)
            guard !affecting.isEmpty else { return [] }
            var items: [WorkoutExercise] = []
            for ex in prehabBlockPool.prefix(2) {
                items.append(WorkoutExercise(
                    exercise: ex,
                    sets: ex.defaultSets ?? 2,
                    reps: ex.defaultReps.map(WorkoutGenerator.normalizeReps) ?? "10-12",
                    restSeconds: 30,
                    notes: "Activation — prepare for the working set",
                    order: items.count
                ))
            }
            let rehabPool = Self.dedupedByName(WorkoutGenerator.ptProtocolExercises(for: affecting) + regionFilteredRehab)
            let safeRehab = InjuryContraindicationGuard.filter(rehabPool, injuries: activeInjuries)
                .filter { ex in !items.contains { $0.exercise.name.lowercased() == ex.name.lowercased() } }
            for item in generator.rehabBlock(from: safeRehab, injuries: affecting, limit: 2) {
                items.append(WorkoutExercise(exercise: item.exercise, sets: item.sets, reps: item.reps,
                                             restSeconds: 45, notes: nil, order: items.count))
            }
            return items
        }

        // Plan each block once, then expand its weeks. Primaries stay fixed
        // across blocks; accessories rotate; calisthenics ladders move up.
        var workouts: [Workout] = []
        for phase in phases {
            let phaseLength = phase.weeks.count
            var planned: [ProgramPlanner.PlannedDay] = []
            var previousAccessories: Set<UUID> = []
            for week in phase.weeks {
                let weekInPhase = week - phase.weeks.lowerBound + 1
                let blockIndex = (weekInPhase - 1) / 4
                let weekInBlock = (weekInPhase - 1) % 4 + 1
                if weekInBlock == 1 || planned.isEmpty {
                    planned = planner.planWeek(
                        days: phase.days,
                        tuning: phase.tuning,
                        pool: strengthPool,
                        opener: opener,
                        therapeuticDay: therapeuticDay,
                        avoidAccessories: blockIndex > 0 ? previousAccessories : [],
                        rungShift: blockIndex
                    )
                    previousAccessories = Set(planned.flatMap(\.accessoryIDs))
                    for day in planned {
                        print("[ProgramBuilder] \(phase.name.map { "\($0) · " } ?? "")'\(day.plan.name)' (wk \(week)): "
                              + day.items.map { "\($0.item.exercise.name) \($0.item.sets)×\($0.item.reps)" + ($0.item.notes.map { " {\($0.prefix(50))}" } ?? "") }.joined(separator: " | "))
                    }
                }
                let isDeload = phase.tuning.deloads && phaseLength >= 8 && weekInBlock == 4
                workouts += planner.expand(
                    week: planned, programID: programId, weekNumber: week, weekInBlock: weekInBlock,
                    isDeload: isDeload, tuning: phase.tuning, phaseName: phases.count > 1 ? phase.name : nil
                )
            }
        }

        let deloadWeeks = Set(workouts.filter { $0.name.contains("(Deload)") }.map(\.weekNumber)).sorted()
        print("[ProgramBuilder] \(workouts.count) workouts over \(duration.rawValue) weeks; deload weeks: \(deloadWeeks); week 1 durations: \(workouts.filter { $0.weekNumber == 1 }.map { "\($0.name) \($0.estimatedDuration)m" })")

        let firstDays = phases.first?.days ?? []
        let weeklySplit = (1...7).map { day -> WorkoutDay in
            if let plan = firstDays.first(where: { $0.dayOfWeek == day }) {
                return WorkoutDay(dayOfWeek: day, workoutType: plan.name, isRestDay: false)
            }
            return WorkoutDay(dayOfWeek: day, workoutType: "Rest", isRestDay: true)
        }

        let programName: String
        switch goal {
        case .rehabStrength: programName = "\(duration.displayName) Strength & Rehab"
        case .returnToWorkout: programName = "\(duration.displayName) Return to Working Out"
        case .strength: programName = "\(duration.displayName) Strength Builder"
        case .rehabilitation: programName = "\(duration.displayName) Rehab Program"
        case .calisthenics: programName = "\(duration.displayName) Calisthenics Program"
        case .hyroxConditioning: programName = "\(duration.displayName) Hyrox & Conditioning"
        // Legacy
        case .hypertrophy: programName = "\(duration.displayName) Hypertrophy Program"
        case .conditioning: programName = "\(duration.displayName) Conditioning Plan"
        case .mobility: programName = "\(duration.displayName) Mobility & Prehab"
        case .athleticPerformance: programName = "\(duration.displayName) Athletic Performance"
        case .endurance: programName = "\(duration.displayName) Endurance Plan"
        case .weightLoss: programName = "\(duration.displayName) Fat Loss Program"
        case .sport: programName = "\(duration.displayName) Athletic Performance"
        case .generalFitness: programName = "\(duration.displayName) General Fitness"
        case .returnToSport: programName = "\(duration.displayName) Return to Sport (legacy)"
        }

        let progressionType: ProgressionType = switch goal {
        case .strength: .linear
        case .returnToWorkout: .block
        default: .undulating
        }

        return Program(
            id: programId,
            name: programName,
            lengthWeeks: duration,
            goal: goal,
            weeklySplit: weeklySplit,
            progressionScheme: ProgressionScheme(type: progressionType, weeklyVolumeIncrease: 5.0, deloadFrequency: 4),
            experienceLevel: level,
            workouts: workouts,
            currentWeek: 1,
            isActive: false,
            daysPerWeek: schedule.daysPerWeek,
            sessionMinutes: schedule.sessionMinutes,
            plannerVersion: 2
        )
    }

    // MARK: - Helpers

    /// Collapses exercises that share a name (case/whitespace-insensitive)
    /// to one entry. The LAST occurrence wins so that, in a `main + rehab`
    /// pool, the rehab row (with phase/region metadata) replaces the plain
    /// main-table clone. Original relative order is preserved.
    static func dedupedByName(_ pool: [Exercise]) -> [Exercise] {
        var winner: [String: Exercise] = [:]
        var order: [String] = []
        for ex in pool {
            let key = Self.nameKey(ex.name)
            if winner[key] == nil { order.append(key) }
            winner[key] = ex
        }
        return order.compactMap { winner[$0] }
    }

    /// "Banded Clamshell", "Clamshell with Band" and "Clamshell (Band)" are
    /// one exercise: strip the band wording and punctuation before comparing.
    static func nameKey(_ name: String) -> String {
        var key = name.lowercased()
        for token in ["with resistance band", "with band", "resistance band", "banded", "band", "(", ")", "-"] {
            key = key.replacingOccurrences(of: token, with: " ")
        }
        return key.split(separator: " ").joined(separator: " ")
    }

    /// Expands the app's injury region keys (e.g. "neck", "lower_back")
    /// into the broader vocabulary used by the rehab rows' `body_region`
    /// column ("cervical", "lumbar", etc.) so the rehab catalog filter
    /// actually matches the user's injury.
    static func expandRegionSynonyms(_ keys: Set<String>) -> Set<String> {
        var out: Set<String> = []
        for key in keys {
            out.insert(key)
            // Rows tagged "general" are written for any injury
            out.insert("general")
            switch key {
            case "hamstring":
                out.formUnion(["hamstring", "hamstrings", "upper_leg", "thigh", "quadriceps", "quad"])
            case "shin":
                out.formUnion(["shin", "lower_leg", "calf", "tibialis", "achilles"])
            case "neck":
                out.formUnion(["neck", "cervical", "cervical_spine"])
            case "lower_back":
                out.formUnion(["lower_back", "lumbar", "lumbar_spine", "spine"])
            case "upper_back":
                out.formUnion(["upper_back", "thoracic", "thoracic_spine"])
            case "shoulder":
                out.formUnion(["shoulder", "rotator_cuff", "ac_joint", "glenohumeral"])
            case "knee":
                out.formUnion(["knee", "patella", "meniscus", "acl", "mcl", "tibiofemoral"])
            case "ankle":
                out.formUnion(["ankle", "achilles", "talocrural", "foot", "plantar", "calf"])
            case "hip":
                out.formUnion(["hip", "glute", "gluteus", "femoroacetabular"])
            case "elbow":
                out.formUnion(["elbow", "ulnohumeral", "lateral_epicondyle", "medial_epicondyle"])
            case "wrist":
                out.formUnion(["wrist", "hand", "carpal"])
            case "upper_arm":
                out.formUnion(["upper_arm", "bicep", "tricep", "biceps", "triceps"])
            case "forearm":
                out.formUnion(["forearm", "wrist_flexors", "wrist_extensors"])
            case "upper_leg":
                out.formUnion(["upper_leg", "thigh", "quadriceps", "hamstring", "hamstrings"])
            case "lower_leg":
                out.formUnion(["lower_leg", "calf", "gastrocnemius", "soleus", "shin", "tibialis"])
            case "chest":
                out.formUnion(["chest", "pectoral", "pec"])
            case "core":
                out.formUnion(["core", "abdominal", "ab", "obliques"])
            default:
                break
            }
        }
        return out
    }

    /// Region affinity check used by program generation so the day's
    /// injury-aware behaviour (classifier, prehab Block A, regression)
    /// only fires when the workout's region overlaps the injury region.
    ///
    /// - Cervical injury + Lower Body day → false
    /// - Cervical injury + Upper Body / Push / Pull day → true
    /// - Knee injury + Upper Body / Push / Pull → false
    /// - Knee injury + Lower Body / Legs → true
    /// - Lumbar/core injury → true on every day (every load goes through the spine)
    /// - General / rehab / mobility focus → true (whole-body session)
    static func injuryAffectsWorkout(injury: Injury, focus: SplitFocus) -> Bool {
        switch focus {
        case .general, .rehab, .mobility, .rehabFullBody:
            return true
        case .push, .pull, .upperBody, .lowerBody:
            break
        }

        let region = WorkoutEngine.injuryKey(for: injury.bodyPart).lowercased()
        let upperBodyAffectingRegions: Set<String> = [
            "neck", "shoulder", "chest", "upper_back",
            "elbow", "wrist", "upper_arm", "forearm"
        ]
        let lowerBodyAffectingRegions: Set<String> = [
            "hip", "knee", "ankle", "lower_leg", "upper_leg"
        ]
        let bothHalvesRegions: Set<String> = ["lower_back", "core"]

        if bothHalvesRegions.contains(region) { return true }

        switch focus {
        case .push, .pull, .upperBody:
            return upperBodyAffectingRegions.contains(region)
        case .lowerBody:
            return lowerBodyAffectingRegions.contains(region)
        case .general, .rehab, .mobility, .rehabFullBody:
            return true
        }
    }
}
