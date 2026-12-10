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

    /// Clinical rehab protocols: for a diagnosis in a phase, the exercises a
    /// PT prescribes and their doses. Opens rehab and hybrid days.
    var rehabProtocols: [SupabaseRehabProtocol] = []

    /// Current user profile: experience level and equipment.
    var currentUser: User? = nil

    /// Set when re-planning an existing programme, so it keeps the level it
    /// was built for even if the profile has changed since.
    var experienceOverride: ExperienceLevel? = nil

    private var experienceLevel: ExperienceLevel {
        experienceOverride ?? currentUser?.experienceLevel ?? .intermediate
    }

    /// Copies everything a build reads from the app's state. The builder
    /// sheet and the re-planner both call it, so they plan from the same
    /// inputs.
    func configure(from appState: AppState) {
        exercises = appState.allExercises
        injuries = appState.selectedInjuries
        // Pain-paused exercises plus whatever the active flare-ups keep out
        suppressedExerciseIDs = appState.excludedExerciseIDs
        // Rule-based final pass: catches rehab exercises built on the fly with fresh ids
        exclusionRule = { [weak appState] in appState?.isExcludedFromNewWorkouts($0) ?? false }
        startingLoad = { [weak appState] exercise, reps in
            guard let appState else { return nil }
            return appState.strengthProfile.recommendedStartingLoad(
                for: exercise, prescribedReps: reps, unit: appState.weightUnit
            )
        }
        clinicalMapping = appState.clinicalContraindicationMap
        contraindications = appState.contraindicationsByExercise
        modifications = appState.exerciseModifications
        prehabCatalog = appState.prehabCatalog
        rehabCatalog = appState.rehabCatalog
        progressionCatalog = appState.progressionCatalog
        injuryCatalog = appState.injuryCatalog
        rehabProtocols = appState.rehabProtocols
        currentUser = appState.currentUser
        isPro = appState.isPro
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

    /// Whether the person has Pro. Only the builder's questions read it:
    /// re-planning a programme someone already has never does.
    var isPro = false

    var canAdvance: Bool {
        switch builderStep {
        case .duration:
            selectedDuration != nil
                && ProLimits.lock(goal: nil, length: selectedDuration, isPro: isPro) == nil
        case .goal:
            selectedGoal != nil
                && ProLimits.lock(goal: selectedGoal, length: selectedDuration, isPro: isPro) == nil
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
    func applyExclusions(to program: Program) -> Program {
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
    /// Internal rather than private so the test target can build programmes
    /// from a fixture catalog without driving the UI.
    ///
    /// `programID` also seeds the order the catalog is drawn in: building
    /// again with the same id and the same inputs gives the same programme,
    /// and building again after an injury change (a re-plan) alters only
    /// what that change touches.
    func buildProgram(
        exercises allExercises: [Exercise],
        duration: ProgramLength,
        goal: Goal,
        injuries: [Injury] = [],
        programID: UUID = UUID()
    ) async -> Program {
        let programId = programID
        let seed = Self.seed(from: programID)
        let trainingGoal = goal.trainingGoal
        let level = experienceLevel
        let generator = WorkoutGenerator(clinicalMapping: clinicalMapping)
        let activeInjuries = injuries.filter(\.isActive)
        // The clinical rule rows are keyed by diagnosis ids; resolve the
        // person's injuries to them once for the whole build.
        let ruleIndex = InjuryRuleIndex(injuries: activeInjuries, catalog: injuryCatalog)
        // Every pool below is judged by this one engine (restriction tokens,
        // joint loads, whole-body caps, clinical rows), so the rules agree.
        let safety = InjurySafetyEngine(
            injuries: activeInjuries, ruleIndex: ruleIndex,
            contraindications: contraindications, modifications: modifications
        )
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
        // A different draw for every programme, the same draw every time
        // for one programme (see `stableOrder`)
        let exercises = Self.stableOrder(
            EquipmentAvailability.allowed(
                allExercises.filter { !suppressedExerciseIDs.contains($0.id) },
                equipment: equipment
            ),
            seed: seed
        )

        let tolerance = InjuryToleranceBuilder.build(from: activeInjuries, catalog: injuryCatalog)

        // Block A prehab picks, shared by every hybrid day
        let prehabBlockPool: [Exercise] = activeInjuries.isEmpty
            ? []
            : safety.filter(Self.dedupedByName(PrehabSelector.selectBlockA(from: prehabCatalog, injuries: activeInjuries, limit: 4)))

        // The rehab catalog, narrowed to the injured regions and the current
        // rehab phase (pain from check-ins, time since onset)
        let scoredByID = Dictionary(allExercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let rehabExercises = EquipmentAvailability.allowed(
            rehabCatalog.map { Self.rehabRow($0, scored: scoredByID) }.filter { !suppressedExerciseIDs.contains($0.id) },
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
            safety: safety,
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

        /// A day's strength pool: deduplicated, then judged by the safety
        /// engine for the injuries that affect this day (the restriction
        /// tokens inside it still cover every active injury).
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
            let split = safety.classify(Self.dedupedByName(base), scope: affecting)
            for (exercise, note) in split.modified { modificationNotes[exercise.id] = note }
            if !activeInjuries.isEmpty {
                print("[ProgramBuilder] '\(day.name)' safety: \(split.safe.count) safe, \(split.modified.count) modified, \(split.blocked.count) blocked, \(split.therapeutic.count) therapeutic")
            }
            var pool = split.usable
            // Rehab-flagged rows with a strength tier (calf raises, leg curls)
            // stay available as accessories; stations keep every rehab row
            pool += split.therapeutic.filter { day.kind == .conditioning || $0.strengthTier != nil }
            return pool
        }

        /// The exercises a PT protocol prescribes for the person's diagnoses
        /// in their current phase, dosed as the protocol writes them. Only
        /// injuries linked to a diagnosis have protocols; the rest of the day
        /// is filled by the generic rehab tiers.
        func protocolItems(for injuries: [Injury], from pool: [Exercise], limit: Int, restSeconds: Int) -> [WorkoutExercise] {
            guard !rehabProtocols.isEmpty, limit > 0 else { return [] }
            let byName = Dictionary(pool.map { ($0.name.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
            var items: [WorkoutExercise] = []
            var seen: Set<String> = []
            for injury in injuries {
                guard let catalogId = injury.catalogId else { continue }
                let phase = injury.currentPhase
                guard let protocolRow = rehabProtocols.first(where: {
                    $0.catalogId.uppercased() == catalogId.uppercased() && $0.rehabPhase == phase.serverValue
                }) else { continue }
                for (index, name) in protocolRow.exerciseNames.enumerated() where items.count < limit {
                    let key = name.lowercased()
                    guard !seen.contains(key), let exercise = byName[key],
                          safety.isUsable(exercise, prescribedFor: injury.id) else { continue }
                    seen.insert(key)
                    let rx = protocolRow.prescription(at: index)
                    var item = WorkoutExercise(
                        exercise: exercise,
                        sets: rx?.sets ?? exercise.defaultSets ?? 3,
                        reps: rx?.reps ?? exercise.defaultReps.map(WorkoutGenerator.normalizeReps) ?? "10-12",
                        restSeconds: restSeconds,
                        order: items.count,
                        coachNote: "\(phase.displayName) protocol for your \(injury.spokenName)"
                    )
                    item.targetRPE = rx?.rpe
                    items.append(item)
                }
            }
            return items
        }

        /// A whole rehab or mobility day.
        ///
        /// - A rehab day opens with the diagnosis protocols, then the PT
        ///   pipeline fills the rest of the session.
        /// - A mobility day is range-of-motion work spread over the body
        ///   (`MobilityPlanner`), the injured area first, and closes with a
        ///   little gentle activation. Nothing loaded: it is a recovery day.
        ///
        /// Each call draws the pool in its own fixed order, so sessions A, B
        /// and C differ from each other and a rebuild gives the same three
        /// again.
        var therapeuticCalls: UInt64 = 0
        var mobilityDaysBuilt = 0
        func therapeuticDay(_ day: DayPlan) -> [WorkoutExercise] {
            therapeuticCalls += 1
            let daySeed = seed &+ therapeuticCalls &* 0x9E37_79B9_7F4A_7C15
            let isMobility = day.kind == .mobility
            // Hops, bounds and jumps are filed as prehab in the catalog. They
            // are power work: they reach a rehab day only when the diagnosis
            // protocol prescribes them for the phase, never as filler, and
            // never on a mobility day
            func isCalm(_ ex: Exercise) -> Bool { ex.exerciseType != "plyometric" && ex.impactLoad <= 4 }
            let sessionSize = isMobility ? 5 : 6
            let rest = isMobility ? 30 : 60
            var items: [WorkoutExercise] = []
            var spareMobility: [Exercise] = []
            let fillerRows: [Exercise]

            if isMobility {
                func ordered(_ rows: [Exercise]) -> [Exercise] {
                    safety.filter(Self.stableOrder(Self.dedupedByName(rows.filter { MobilityPlanner.isMobility($0) && isCalm($0) }), seed: daySeed))
                }
                // Rows the catalog marks as prevention work suit anyone; the
                // rehab catalog's rows for the injured regions add the
                // clinical ones (knee extension range, nerve flossing). With
                // no injury there is no region, and the rehab catalog would
                // hand over every condition's rows.
                let regional = activeInjuries.isEmpty ? [] : regionFilteredRehab
                let choices = MobilityPlanner.pick(
                    count: sessionSize,
                    general: ordered(exercises.filter(\.isPrehab)),
                    forInjury: ordered(regional),
                    injuries: activeInjuries,
                    rotation: mobilityDaysBuilt
                )
                mobilityDaysBuilt += 1
                let share = max(0, sessionSize - day.prehabRows)
                for exercise in choices.prefix(share) {
                    items.append(WorkoutExercise(
                        exercise: exercise,
                        sets: exercise.defaultSets ?? 2,
                        reps: exercise.defaultReps.map(WorkoutGenerator.normalizeReps) ?? "30 sec each side",
                        restSeconds: rest,
                        order: items.count
                    ))
                }
                spareMobility = Array(choices.dropFirst(share))
                // The rest of the day: gentle activation only
                fillerRows = (exercises.filter(\.isPrehab) + regional)
                    .filter { !MobilityPlanner.isMobility($0) && $0.jointLoadTier == 1 }
            } else {
                // Protocols name whatever the PT prescribes for the phase,
                // which by return-to-function includes loaded strength rows,
                // so they are looked up in the whole catalog, not just the
                // rehab rows
                items = protocolItems(
                    for: activeInjuries, from: Self.dedupedByName(exercises + regionFilteredRehab), limit: 4, restSeconds: rest
                )
                fillerRows = exercises.filter { $0.isTherapeutic || $0.isIsometric } + regionFilteredRehab
            }

            let pool = safety.filter(Self.dedupedByName(fillerRows.filter(isCalm)))
            // By name: the rehab catalog holds its own copy of some rows
            let taken = Set(items.map { $0.exercise.name.lowercased() })
            let generated = generator.generateWorkout(
                from: FilterResult(
                    exercises: Self.stableOrder(pool.filter { !taken.contains($0.name.lowercased()) }, seed: daySeed),
                    substitutions: [:]
                ),
                goal: .rehab,
                injuries: activeInjuries,
                injuryTolerance: tolerance,
                splitFocus: isMobility ? .mobility : .rehab,
                excludedExerciseIDs: []
            )
            // A short session takes fewer rows rather than running over.
            // Three is the floor: a rehab day is never emptied.
            let cap = schedule.sessionMinutes + 5
            var fill = generated.map {
                WorkoutExercise(exercise: $0.exercise, sets: $0.sets, reps: $0.reps, restSeconds: rest, notes: nil, order: 0)
            }
            // A mobility day short of activation rows takes more range of motion
            fill += spareMobility.map {
                WorkoutExercise(exercise: $0, sets: $0.defaultSets ?? 2,
                                reps: $0.defaultReps.map(WorkoutGenerator.normalizeReps) ?? "30 sec each side",
                                restSeconds: rest, order: 0)
            }
            for var row in fill where items.count < sessionSize {
                row.order = items.count
                if items.count >= 3 && WorkoutEngine.estimateDuration(exercises: items + [row]) > cap { continue }
                items.append(row)
            }
            // The protocol's own rows can outrun the shortest sessions
            while items.count > 3 && WorkoutEngine.estimateDuration(exercises: items) > cap {
                items.removeLast()
            }
            return items
        }

        /// Activation and rehab work that opens a hybrid day when one of the
        /// person's injuries affects it: activation picks, then the diagnosis
        /// protocol or rehab rows. An hour or more gets two of each, 45
        /// minutes one activation and two rehab, 30 minutes one of each, so
        /// the opener never takes the whole session. The activation picks
        /// rotate: each opener starts where the last one stopped.
        let activationCount = schedule.sessionMinutes <= 45 ? 1 : 2
        let rehabCount = schedule.sessionMinutes <= 30 ? 1 : 2
        var openersBuilt = 0
        func opener(_ day: DayPlan) -> [WorkoutExercise] {
            let affecting = injuriesAffecting(day)
            guard !affecting.isEmpty else { return [] }
            var items: [WorkoutExercise] = []
            if !prehabBlockPool.isEmpty {
                let start = (openersBuilt * activationCount) % prehabBlockPool.count
                for offset in 0..<min(activationCount, prehabBlockPool.count) {
                    let ex = prehabBlockPool[(start + offset) % prehabBlockPool.count]
                    items.append(WorkoutExercise(
                        exercise: ex,
                        sets: ex.defaultSets ?? 2,
                        reps: ex.defaultReps.map(WorkoutGenerator.normalizeReps) ?? "10-12",
                        restSeconds: 30,
                        order: items.count,
                        coachNote: "Activation — prepare for the working set"
                    ))
                }
            }
            openersBuilt += 1
            let rehabPool = safety.filter(Self.dedupedByName(WorkoutGenerator.ptProtocolExercises(for: affecting) + regionFilteredRehab))
                .filter { ex in !items.contains { $0.exercise.name.lowercased() == ex.name.lowercased() } }
            let protocolPool = Self.dedupedByName(exercises + regionFilteredRehab)
                .filter { ex in !items.contains { $0.exercise.name.lowercased() == ex.name.lowercased() } }
            let fromProtocol = protocolItems(for: affecting, from: protocolPool, limit: rehabCount, restSeconds: 45)
            items += fromProtocol.enumerated().map { i, item in
                var copy = item
                copy.order = items.count + i
                return copy
            }
            let taken = Set(items.map { $0.exercise.id })
            for item in generator.rehabBlock(from: rehabPool.filter { !taken.contains($0.id) }, injuries: affecting,
                                             limit: max(0, rehabCount - fromProtocol.count)) {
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
                              + day.items.map { "\($0.item.exercise.name) \($0.item.sets)×\($0.item.reps)" + ($0.item.coachNote.map { " {\($0.prefix(50))}" } ?? "") }.joined(separator: " | "))
                    }
                }
                // Deload closes each 4-week block of a programme that is long
                // enough to need one, but never the programme's final week:
                // a block of training should end on its best week, not a
                // light one.
                let isDeload = phase.tuning.deloads && phaseLength >= 8 && weekInBlock == 4
                    && week != duration.rawValue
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
            plannerVersion: 3,
            // What this plan read from the injuries; a later mismatch
            // triggers a re-plan of the sessions not yet done
            injurySignature: ProgramReplanner.signature(for: injuries)
        )
    }

    // MARK: - Helpers

    /// A number that is the same for a programme every time: the first half
    /// of its id folded with the second.
    static func seed(from id: UUID) -> UInt64 {
        bits(of: id)
    }

    /// The catalog in a fixed pseudo-random order for one programme. Each
    /// exercise's place comes from the seed and its own id, not from the
    /// array it sits in, so the same programme always draws the same order
    /// (a re-plan changes only what the injury change touches) and adding
    /// an exercise to the catalog does not reshuffle the others. Swift's
    /// own `shuffled()` and `Hasher` are random per launch, so neither can
    /// be used here.
    static func stableOrder(_ exercises: [Exercise], seed: UInt64) -> [Exercise] {
        exercises
            .map { (rank: mix(seed ^ bits(of: $0.id)), exercise: $0) }
            .sorted { $0.rank != $1.rank ? $0.rank < $1.rank : $0.exercise.name < $1.exercise.name }
            .map(\.exercise)
    }

    private static func bits(of id: UUID) -> UInt64 {
        let u = id.uuid
        let high = [u.0, u.1, u.2, u.3, u.4, u.5, u.6, u.7].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        let low = [u.8, u.9, u.10, u.11, u.12, u.13, u.14, u.15].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        return high ^ (low &* 0x9E37_79B9_7F4A_7C15)
    }

    /// SplitMix64's finaliser: spreads nearby inputs across the whole range.
    private static func mix(_ value: UInt64) -> UInt64 {
        var z = value &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A rehab catalog row as an exercise. Every rehab row is also a row of
    /// the main catalog under the same id: the rehab table adds the region,
    /// the phase label and the PT dose, and the main row carries the scores
    /// the safety engine reads (joint load, impact, whether it is a jump).
    /// Converted on its own the rehab row loses those scores, and a loaded
    /// split squat or a box jump then reads as gentle. This keeps both.
    static func rehabRow(_ row: SupabaseRehabExercise, scored: [UUID: Exercise]) -> Exercise {
        var exercise = row.toExercise()
        guard let main = scored[exercise.id] else { return exercise }
        exercise.impactLevel = main.impactLevel
        exercise.unilateral = main.unilateral
        exercise.axialCompression = main.axialCompression
        exercise.stabilityDemand = main.stabilityDemand
        exercise.balanceComplexity = main.balanceComplexity
        exercise.impactLoad = max(exercise.impactLoad, main.impactLoad)
        exercise.exerciseType = main.exerciseType
        for tag in ["plyometric", "explosive", "isometric"] where main.movementTags.contains(tag) && !exercise.movementTags.contains(tag) {
            exercise.movementTags.append(tag)
        }
        return exercise
    }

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
