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

    /// The week number to use for AI generation. Set to the program's
    /// currentWeek so the AI applies the correct progressive overload block.
    var currentWeekOverride: Int = 1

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

    /// Per-exercise contraindication rows from Supabase (6,188 rows).
    /// Keyed by exercise.id.uuidString.lowercased() to match Exercise.id.
    var contraindications: [String: [ContraindicationRow]] = [:]

    /// Exercise modification rules from Supabase (500 rows).
    /// Used to substitute contraindicated exercises with safer variants.
    var modifications: [ExerciseModification] = []

    /// Prehab catalog from Supabase — used to build the activation
    /// Block A at the start of every generated session.
    var prehabCatalog: [SupabasePrehabExercise] = []

    /// Therapeutic rehab exercises from the dedicated `rehab_exercises` table.
    /// Injected into rehab and rehabStrength workouts as the clinical exercise pool.
    var rehabCatalog: [SupabaseRehabExercise] = []

    /// Progression catalog from Supabase. `ProgressionSelector` reads
    /// this when deciding whether to regress an exercise based on
    /// injury severity.
    var progressionCatalog: [SupabaseProgression] = []

    /// Clinical injury catalog from Supabase. Used by `InjuryToleranceBuilder`
    /// to look up per-diagnosis `load_tolerance` and `restricted_movements`
    /// so the tolerance is derived from clinical data instead of severity alone.
    var injuryCatalog: [SupabaseInjury] = []

    /// Current user profile. Provides experience level for AI augmentation
    /// calls and the generated Program model. Set by the view on appear.
    var currentUser: User? = nil

    /// Resolved experience level — reads from user profile, falls back to intermediate.
    private var experienceLevel: ExperienceLevel {
        currentUser?.experienceLevel ?? .intermediate
    }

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

    /// Builds a `Program` from real Supabase exercises using `WorkoutGenerator`.
    /// `async` because the prehab Block A selector can call an OpenAI
    /// Edge Function when the local catalog can't fill the block.
    private func buildProgram(
        exercises: [Exercise],
        duration: ProgramLength,
        goal: Goal,
        injuries: [Injury] = []
    ) async -> Program {
        let programId = UUID()
        let trainingGoal = goal.trainingGoal
        let generator = WorkoutGenerator(clinicalMapping: clinicalMapping)
        let activeInjuries = injuries.filter(\.isActive)
        // The clinical rule rows are keyed by diagnosis ids; resolve the
        // person's injuries to them once for the whole build.
        let ruleIndex = InjuryRuleIndex(injuries: activeInjuries, catalog: injuryCatalog)
        print("[ProgramBuilder] rule index: \(ruleIndex.allInjuryIDs.count) clinical injury rows for \(activeInjuries.count) active injuries; catalog \(injuryCatalog.count) rows")
        // Only what the person can actually do: drop pain-paused exercises and
        // anything that needs gym equipment they don't have, then shuffle so
        // each run produces a different exercise order.
        let equipment = currentUser?.equipment ?? []
        let exercises = EquipmentAvailability.allowed(
            exercises.filter { !suppressedExerciseIDs.contains($0.id) },
            equipment: equipment
        ).shuffled()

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

        case .conditioning:
            // HIIT/circuit/metabolic — mostly cardio + full-body strength work
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "HIIT Circuit",   isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Metabolic Full Body", isRestDay: false),
                WorkoutDay(dayOfWeek: 3, workoutType: "Rest",           isRestDay: true),
                WorkoutDay(dayOfWeek: 4, workoutType: "HIIT Circuit",   isRestDay: false),
                WorkoutDay(dayOfWeek: 5, workoutType: "Conditioning Endurance", isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Active Recovery", isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest",           isRestDay: true),
            ]
            workoutNames = ["HIIT Circuit", "Metabolic Full Body",
                            "Conditioning Endurance", "Active Recovery"]

        case .mobility:
            // Mobility & Prehab — pure flexibility, joint mobility, activation
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Upper Mobility & Prehab", isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Rest",                    isRestDay: true),
                WorkoutDay(dayOfWeek: 3, workoutType: "Lower Mobility & Prehab", isRestDay: false),
                WorkoutDay(dayOfWeek: 4, workoutType: "Rest",                    isRestDay: true),
                WorkoutDay(dayOfWeek: 5, workoutType: "Spine Mobility & Activation", isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Full Body Flow",          isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest",                    isRestDay: true),
            ]
            workoutNames = ["Upper Mobility & Prehab", "Lower Mobility & Prehab",
                            "Spine Mobility & Activation", "Full Body Flow"]

        case .athleticPerformance:
            // Sport-specific power/speed/agility (intermediate+ gated)
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Power & Plyo",       isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Speed & Agility",    isRestDay: false),
                WorkoutDay(dayOfWeek: 3, workoutType: "Rest",               isRestDay: true),
                WorkoutDay(dayOfWeek: 4, workoutType: "Heavy Strength",     isRestDay: false),
                WorkoutDay(dayOfWeek: 5, workoutType: "Explosive Lower",    isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Mobility & Prehab",  isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest",               isRestDay: true),
            ]
            workoutNames = ["Power & Plyo", "Speed & Agility",
                            "Heavy Strength", "Explosive Lower", "Mobility & Prehab"]

        case .returnToWorkout:
            // 3-phase ramp. The split here is the Phase-2 (foundation)
            // template — Phase 1 uses fewer days and Phase 3 graduates to
            // the standard strength split. Generator can swap per phase.
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Re-Establish Upper",  isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Rest",                isRestDay: true),
                WorkoutDay(dayOfWeek: 3, workoutType: "Re-Establish Lower",  isRestDay: false),
                WorkoutDay(dayOfWeek: 4, workoutType: "Mobility & Recovery", isRestDay: false),
                WorkoutDay(dayOfWeek: 5, workoutType: "Re-Establish Full",   isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Light Prehab",        isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest",                isRestDay: true),
            ]
            workoutNames = ["Re-Establish Upper", "Re-Establish Lower",
                            "Mobility & Recovery", "Re-Establish Full",
                            "Light Prehab"]

        case .calisthenics:
            // Bodyweight skill ladder. Push / Pull / Lower split with
            // dedicated skill + core days.
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Push Skill",  isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Pull Skill",  isRestDay: false),
                WorkoutDay(dayOfWeek: 3, workoutType: "Rest",        isRestDay: true),
                WorkoutDay(dayOfWeek: 4, workoutType: "Lower Skill", isRestDay: false),
                WorkoutDay(dayOfWeek: 5, workoutType: "Core & Skill", isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Mobility & Prehab", isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest",        isRestDay: true),
            ]
            workoutNames = ["Push Skill", "Pull Skill", "Lower Skill",
                            "Core & Skill", "Mobility & Prehab"]

        case .hyroxConditioning:
            // Hyrox event-prep split. Alternates running-focused days
            // with functional-station strength + a long compromised run.
            splits = [
                WorkoutDay(dayOfWeek: 1, workoutType: "Run Intervals",        isRestDay: false),
                WorkoutDay(dayOfWeek: 2, workoutType: "Hyrox Strength",       isRestDay: false),
                WorkoutDay(dayOfWeek: 3, workoutType: "Compromised Run",      isRestDay: false),
                WorkoutDay(dayOfWeek: 4, workoutType: "Rest",                 isRestDay: true),
                WorkoutDay(dayOfWeek: 5, workoutType: "Station Circuit",      isRestDay: false),
                WorkoutDay(dayOfWeek: 6, workoutType: "Long Run + Carries",   isRestDay: false),
                WorkoutDay(dayOfWeek: 7, workoutType: "Rest",                 isRestDay: true),
            ]
            workoutNames = ["Run Intervals", "Hyrox Strength",
                            "Compromised Run", "Station Circuit",
                            "Long Run + Carries"]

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

        // Build injury tolerance once — used to score the pool by injury safety.
        let tolerance = InjuryToleranceBuilder.build(from: activeInjuries, catalog: injuryCatalog)
        let filterService = ExerciseFilterService()

        // When the user has active injuries, partition the pool using
        // `ExerciseClassifier` — this leverages `BodyRegionImpactMap` so a
        // cervical injury hard-blocks only neck/shoulder-loading patterns
        // and leaves the entire lower body untouched. The legacy filter
        // is kept for the no-injury path (cleaner ranking, no need for
        // pool partitioning).
        let useClassifierGlobal = !activeInjuries.isEmpty

        // Track exercises already used in this week so each day pulls
        // distinct movements. Once the pool runs low we relax the
        // exclusion (better to repeat than to ship a half-empty day).
        var usedExerciseIDs: Set<UUID> = []

        // Pick Block A prehab exercises ONCE before the day loop; each day
        // draws up to 2 from this pool.
        let prehabBlockPool: [Exercise] = activeInjuries.isEmpty
            ? []
            : PrehabSelector.selectBlockA(from: prehabCatalog, injuries: activeInjuries, limit: 3)

        // Convert the dedicated rehab catalog to Exercise objects once,
        // then merge them into rehab/rehabStrength day pools below.
        // Pain-paused and flare-excluded exercises stay out of the rehab pool too
        let rehabExercises = EquipmentAvailability.allowed(
            rehabCatalog.map { $0.toExercise() }.filter { !suppressedExerciseIDs.contains($0.id) },
            equipment: equipment,
            floor: 1
        )

        // Goal-driven pool composition rules:
        //   .rehabilitation  → pool = rehab_exercises ONLY (no main table)
        //   .rehabStrength   → pool = main exercises  +  rehab_exercises
        //   everything else  → pool = main exercises ONLY
        let isRehabOnlyProgram     = goal == .rehabilitation
        let isRehabStrengthProgram = goal == .rehabStrength

        // Precompute the region-filtered rehab pool once per program so
        // we don't re-filter for every day. Phase-gated against the
        // user's current rehab phase derived from injury age + pain.
        let injuredRegionKeys = ExerciseFilterService.injuredRegionKeys(from: activeInjuries)
        // Expand each injury region into the clinical synonyms used by
        // the rehab_exercises.body_region column. Without this, a
        // cervical injury (region key "neck") never matches a row with
        // body_region = "cervical" — the whole rehab catalog gets
        // filtered out and the rehab/mobility days come out empty.
        let injuredRegionMatchTokens: Set<String> = Self.expandRegionSynonyms(injuredRegionKeys)
        // Keyed by injury id; a duplicated injury must not trap the app
        let painByInjury = Dictionary(activeInjuries.compactMap { inj -> (UUID, [Double])? in
            guard let p = inj.painScore else { return nil }
            return (inj.id, [Double(p)])
        }, uniquingKeysWith: { first, _ in first })
        let currentRehabPhase = RehabPhaseEngine.worstPhase(across: activeInjuries, painByInjury: painByInjury)
        let regionFilteredRehab: [Exercise] = {
            let phaseFiltered = rehabExercises.filter { ex in
                // Region match — when no injury, allow everything in catalog.
                if !injuredRegionMatchTokens.isEmpty,
                   let focus = ex.injuryPreventionFocus?.lowercased() {
                    let matches = injuredRegionMatchTokens.contains(where: { focus.contains($0) })
                    if !matches { return false }
                }
                // Phase gate — allow current phase and lower-load phases.
                return RehabPhaseEngine.allows(ex, in: currentRehabPhase)
            }
            // Fallback: if region matching filtered everything out (sparse DB),
            // use phase-gated full catalog so rehab days are never empty.
            if phaseFiltered.isEmpty && !rehabExercises.isEmpty {
                print("[ProgramBuilder] regionFilteredRehab region filter returned 0 — falling back to phase-only filter")
                return rehabExercises.filter { RehabPhaseEngine.allows($0, in: currentRehabPhase) }
            }
            return phaseFiltered
        }()
        print("[ProgramBuilder] regionFilteredRehab: \(regionFilteredRehab.count) / \(rehabExercises.count) (regions=\(injuredRegionMatchTokens.sorted()))")

        var workouts: [Workout] = []
        for (index, name) in workoutNames.enumerated() {
            let rawSplitPool = Self.exercisesForSplit(name, from: exercises)
            let splitFocusPrecheck = SplitFocus.fromWorkoutName(name)

            // Per-day pool composition — see goal-driven rules above.
            let splitPool: [Exercise]
            if isRehabOnlyProgram {
                // Rehab-only program: every day pulls EXCLUSIVELY from the
                // dedicated rehab_exercises table. Main `exercises` table
                // is completely bypassed.
                splitPool = regionFilteredRehab
                print("[ProgramBuilder] '\(name)' rehab-only pool: \(splitPool.count) exercises from rehab_exercises table")
            } else if isRehabStrengthProgram {
                // Rehab + Strength: ALWAYS merge both tables for every day
                // so the user gets therapeutic + strength work in the same
                // session, regardless of split focus.
                splitPool = rawSplitPool + regionFilteredRehab
                print("[ProgramBuilder] '\(name)' rehabStrength pool: \(rawSplitPool.count) main + \(regionFilteredRehab.count) rehab = \(splitPool.count) total")
            } else if splitFocusPrecheck == .rehab || splitFocusPrecheck == .rehabFullBody {
                // For non-rehab programs that happen to have a rehab-flavored
                // day (e.g. a strength program with a "Light Rehab" recovery
                // day), still augment with the dedicated rehab table.
                splitPool = rawSplitPool + regionFilteredRehab
            } else {
                // Pure strength/conditioning/calisthenics — main table only.
                splitPool = rawSplitPool
            }

            // Region awareness: a single workout day only runs the
            // injury-aware classifier when at least one active injury
            // actually affects this workout's region. Example: cervical
            // injury + Lower Body day → no classifier path, no prehab
            // Block A — the lower body session looks like a normal
            // uninjured lower body day.
            let splitFocusForGating = splitFocusPrecheck
            let injuriesAffectingDay = activeInjuries.filter {
                Self.injuryAffectsWorkout(injury: $0, focus: splitFocusForGating)
            }
            let useClassifier = useClassifierGlobal && !injuriesAffectingDay.isEmpty

            // Pool composition rule: hybrid splits like "Rehab + Lower
            // Strength" hardcode rehab into the split filter. When the
            // day has NO injuries that actually affect it (e.g. cervical
            // injury + lower-body day), strip the rehab/prehab/mobility
            // exercises out so the generator can't fall back to them
            // instead of selecting real strength compounds.
            //
            // Pure rehab/mobility-named days (where the split focus is
            // .rehab or .mobility) are left alone — those are intentional
            // rehab/mobility sessions regardless of injury state.
            let stripRehabFromPool = injuriesAffectingDay.isEmpty
                && splitFocusForGating != .rehab
                && splitFocusForGating != .rehabFullBody
                && splitFocusForGating != .mobility
            let composedPool: [Exercise]
            if stripRehabFromPool {
                composedPool = splitPool.filter { ex in
                    Self.qualifiesAsStrength(ex)
                }
                if composedPool.count < 6 {
                    // Safety net: if stripping leaves the pool too thin,
                    // fall back to the unfiltered pool — better to ship
                    // a mixed day than a 2-exercise one.
                    print("[ProgramBuilder] '\(name)' rehab-strip left only \(composedPool.count) exercises — relaxing")
                }
            } else {
                composedPool = splitPool
            }

            // Final pool used by the generator. Falls back to whole-app
            // exercises when split filter empties out.
            let workingPool = composedPool.isEmpty
                ? (splitPool.isEmpty ? exercises : splitPool)
                : composedPool

            // Exclude already-used exercises so the user sees genuine
            // variety across days. Relax if the remaining pool drops
            // below 12 — at that point variety is less important than
            // having enough exercises to choose from.
            // Contraindicated movements (e.g. overhead/axial loading with a
            // cervical injury) leave the pool BEFORE selection so the generator
            // fills the slot with a safe alternative instead of dropping it.
            // The catalog holds several ids for one movement (Bird Dog ×4,
            // Wall Angel ×4, Band Pull-Apart ×2: main-table + per-region rehab
            // clones). Collapse by name so a day can never carry the same
            // exercise twice; the LAST occurrence wins, which is the rehab row
            // (splitPool = main + rehab) and carries phase/region metadata.
            let nameDeduped = Self.dedupedByName(workingPool)
            let safePool = InjuryContraindicationGuard.filter(nameDeduped, injuries: activeInjuries)
            let unused = safePool.filter { !usedExerciseIDs.contains($0.id) }
            let preAIBase = (unused.count >= 12 ? unused : safePool).shuffled()

            let level = experienceLevel
            let isRehabOrMobilityDay = splitFocusForGating == .rehab
                || splitFocusForGating == .mobility
                || splitFocusForGating == .rehabFullBody

            // ── Block A (prehab/activation) ──────────────────────────────
            // Draws from the pre-batched pool fetched before this loop.
            // No per-day AI call — avoids up to 5 redundant GPT requests.
            let blockAExercises: [Exercise]
            let isMobilityDay = name.lowercased().contains("mobility")
            if !prehabBlockPool.isEmpty && !isMobilityDay && !injuriesAffectingDay.isEmpty {
                blockAExercises = Array(prehabBlockPool.prefix(2))
            } else {
                blockAExercises = []
            }
            let blockA = blockAExercises.enumerated().map { i, ex in
                // The catalog's own dose when it has one, else a light activation set
                WorkoutExercise(exercise: ex,
                                sets: ex.defaultSets ?? 2,
                                reps: ex.defaultReps.map(WorkoutGenerator.normalizeReps) ?? "10-12",
                                restSeconds: 30,
                                notes: "Activation — prepare for the working set",
                                order: i)
            }

            // ── AI-first workout generation ──────────────────────────────
            // Builds a complete workout via GPT-4.1 and maps the returned
            // exercise names back to DB Exercise objects for full safety
            // scoring. Falls back to the algorithmic WorkoutGenerator if
            // the Edge Function call fails (timeout, quota, offline).
            let recentNames = usedExerciseIDs.compactMap { id in
                exercises.first(where: { $0.id == id })?.name
            }
            let targetCount = max(5, generator.exerciseCount(for: trainingGoal, experienceLevel: level))
            let aiContext = AIWorkoutService.buildContext(
                split: name,
                goal: trainingGoal,
                experienceLevel: level,
                weekNumber: currentWeekOverride,
                lengthWeeks: duration.rawValue,
                activeInjuries: activeInjuries,
                rehabPhase: currentRehabPhase,
                recentExerciseNames: recentNames,
                exerciseCount: targetCount,
                isRehabDay: isRehabOrMobilityDay,
                splitPool: preAIBase
            )

            let strengthBlock: [WorkoutExercise]
            var estimatedDuration: Int? = nil   // AI may supply one; otherwise estimated from the prescriptions

            if let aiResult = await AIWorkoutService.generateWorkout(
                context: aiContext,
                dbExercises: exercises
            ) {
                // AI succeeded — validate every exercise through the
                // injury safety filter before accepting it. Any exercise
                // the filter blocks is either swapped (modification exists)
                // or dropped entirely.
                let aiPool = aiResult.exercises.map { $0.exercise }
                let dayTolerance = injuriesAffectingDay.isEmpty
                    ? InjuryTolerance.none
                    : InjuryToleranceBuilder.build(from: injuriesAffectingDay, catalog: injuryCatalog)
                let safetyResult = filterService.filterWithSubstitutions(
                    exercises: aiPool,
                    selectedMuscles: [],
                    selectedInjuries: injuriesAffectingDay,
                    contraindications: contraindications,
                    modifications: modifications,
                    injuryTolerance: dayTolerance,
                    ruleIndex: ruleIndex
                )
                let safeIDs = Set(safetyResult.exercises.map { $0.id })

                // Rebuild WorkoutExercise array preserving AI sets/reps.
                // Blocked exercises are replaced with their substitution
                // when one exists, otherwise dropped.
                strengthBlock = aiResult.exercises.enumerated().compactMap { i, we in
                    if safeIDs.contains(we.exercise.id) {
                        return WorkoutExercise(
                            exercise: we.exercise,
                            sets: we.sets, reps: we.reps,
                            restSeconds: we.restSeconds ?? 90,
                            notes: we.notes,
                            order: blockA.count + i
                        )
                    } else if let sub = safetyResult.substitutions[we.exercise.id] {
                        return WorkoutExercise(
                            exercise: sub.exercise,
                            sets: we.sets, reps: we.reps,
                            restSeconds: we.restSeconds ?? 90,
                            notes: "Modified: \(sub.reason ?? "injury-safe variant")",
                            order: blockA.count + i
                        )
                    }
                    return nil  // hard-blocked — drop from session
                }
                estimatedDuration = aiResult.estimatedDurationMinutes
                print("[ProgramBuilder] '\(name)' AI-first: \(aiResult.exercises.count) generated → \(strengthBlock.count) passed safety filter")

            } else {
                // ── Algorithmic fallback ─────────────────────────────────
                // AI call failed. Use the existing DB pool + augmenter +
                // WorkoutGenerator path so the program still generates.
                print("[ProgramBuilder] '\(name)' AI failed — falling back to WorkoutGenerator")

                let isStrengthSplit = splitFocusForGating == .upperBody
                    || splitFocusForGating == .lowerBody
                    || splitFocusForGating == .push
                    || splitFocusForGating == .pull
                    || splitFocusForGating == .general

                let basePool: [Exercise]
                if isStrengthSplit {
                    basePool = await StrengthAugmenter.augmentIfShort(
                        pool: preAIBase,
                        splitFocus: splitFocusForGating,
                        goal: trainingGoal,
                        experienceLevel: level,
                        injuredRegions: injuriesAffectingDay.map { WorkoutEngine.injuryKey(for: $0.bodyPart) }
                    )
                } else {
                    // Rehab and mobility days use catalogued exercises only:
                    // every catalog row carries the contraindication data the
                    // safety filter needs, which an AI-invented exercise would not.
                    basePool = preAIBase
                }

                let filtered: FilterResult
                if useClassifier {
                    let classified = ExerciseClassifier.classifyExercises(
                        exercises: basePool,
                        injuries: injuriesAffectingDay,
                        contraindications: contraindications,
                        modifications: modifications,
                        ruleIndex: ruleIndex
                    )
                    print("[ProgramBuilder] '\(name)' classifier: \(classified.safeExercises.count) safe, \(classified.modifiedExercises.count) modified, \(classified.blockedExercises.count) blocked, \(classified.rehabExercises.count) rehab")
                    // The catalog has carried duplicate ids before; keep the first
                    let subs = Dictionary(classified.modifiedExercises.map { (ex, reason) in
                        (ex.id, Substitution(exercise: ex, originalExerciseId: ex.id,
                                             originalExerciseName: ex.name, reason: reason))
                    }, uniquingKeysWith: { first, _ in first })
                    filtered = FilterResult(
                        exercises: classified.safeExercises.shuffled()
                            + classified.modifiedExercises.map(\.0).shuffled()
                            + classified.rehabExercises.shuffled(),
                        substitutions: subs
                    )
                } else {
                    let dayTolerance = injuriesAffectingDay.isEmpty
                        ? InjuryTolerance.none
                        : InjuryToleranceBuilder.build(from: injuriesAffectingDay, catalog: injuryCatalog)
                    let raw = filterService.filterWithSubstitutions(
                        exercises: basePool,
                        selectedMuscles: [],
                        selectedInjuries: injuriesAffectingDay,
                        contraindications: contraindications,
                        modifications: modifications,
                        injuryTolerance: dayTolerance,
                        ruleIndex: ruleIndex
                    )
                    filtered = FilterResult(exercises: raw.exercises.shuffled(), substitutions: raw.substitutions)
                }

                let splitFocus = SplitFocus.fromWorkoutName(name)
                let items = generator.generateWorkout(
                    from: filtered,
                    goal: trainingGoal,
                    injuries: injuriesAffectingDay,
                    injuryTolerance: tolerance,
                    splitFocus: splitFocus,
                    excludedExerciseIDs: usedExerciseIDs
                )

                strengthBlock = items.enumerated().map { i, item in
                    // Catalog advice travels with the lift: a modification
                    // that keeps it safe, or an easier version while healing.
                    var notes: [String] = []
                    if let mod = item.modificationReason, item.isSubstitution {
                        notes.append(mod)
                    }
                    if let regress = ProgressionSelector.regressionNote(
                        for: item.exercise,
                        injuries: injuriesAffectingDay,
                        catalog: progressionCatalog,
                        ruleIndex: ruleIndex
                    ) {
                        notes.append(regress)
                    }
                    return WorkoutExercise(
                        exercise: item.exercise,
                        sets: item.sets,
                        reps: item.reps,
                        restSeconds: 90,
                        notes: notes.isEmpty ? nil : notes.joined(separator: " "),
                        order: blockA.count + i
                    )
                }
            }

            // Final gate against ALL active injuries (not just the ones
            // gated to this day's split) — catches AI/synthetic exercises
            // with unscored loads, e.g. an overhead press on a cervical injury.
            let guardedStrength = InjuryContraindicationGuard.filter(strengthBlock, injuries: activeInjuries)
            if guardedStrength.count != strengthBlock.count {
                print("[ProgramBuilder] '\(name)' contraindication guard removed \(strengthBlock.count - guardedStrength.count) exercise(s)")
            }
            // The prehab block and the rehab/strength pool overlap (e.g. Upper
            // Trap Stretch is both a prehab pick and a cervical rehab row), so
            // drop any strength item already present in block A by name/id.
            let blockANames = Set(blockA.map { $0.exercise.name.lowercased() })
            let blockAIDs = Set(blockA.map { $0.exercise.id })
            let dedupedStrength = guardedStrength.filter {
                !blockAIDs.contains($0.exercise.id) && !blockANames.contains($0.exercise.name.lowercased())
            }
            let workoutExercises = blockA + dedupedStrength
            print("[ProgramBuilder] '\(name)' assembled \(blockA.count) prehab + \(strengthBlock.count) strength = \(workoutExercises.count) total")
            print("[ProgramBuilder] '\(name)' exercises: " + workoutExercises.map {
                "\($0.exercise.name) [\($0.exercise.equipment.joined(separator: "/"))] \($0.sets)×\($0.reps)" + ($0.notes.map { " {\($0.prefix(60))}" } ?? "")
            }.joined(separator: " | "))

            // Remember which STRENGTH exercises were used so the next day
            // pulls distinct ones. Rehab/prehab/mobility movements are
            // intentionally EXCLUDED from the used-set — those are
            // therapeutic protocols that the user should repeat across
            // days (Cervical Isometric Hold, Chin Tuck, Wall Slide, etc.
            // belong on every rehab day). Without this carve-out, days 4
            // and 6 of a rehabStrength program ("Mobility & Recovery",
            // "Light Rehab") would empty the rehab pool because earlier
            // days already consumed it.
            for we in strengthBlock {
                let ex = we.exercise
                let isRehabFlavor = ex.isRehab || ex.isPrehab
                    || ex.pattern == .rehab || ex.pattern == .mobility
                if isRehabFlavor { continue }
                usedExerciseIDs.insert(ex.id)
            }

            workouts.append(Workout(
                programId: programId,
                weekNumber: 1,
                dayNumber: index + 1,
                name: name,
                exercises: workoutExercises,
                estimatedDuration: estimatedDuration ?? WorkoutEngine.estimateDuration(exercises: workoutExercises)
            ))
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

        return Program(
            id: programId,
            name: programName,
            lengthWeeks: duration,
            goal: goal,
            weeklySplit: splits,
            progressionScheme: ProgressionScheme(
                type: goal == .strength ? .linear : .undulating,
                weeklyVolumeIncrease: 5.0,
                deloadFrequency: 6
            ),
            experienceLevel: experienceLevel,
            workouts: expandWeeks(workouts, totalWeeks: duration.rawValue, goal: trainingGoal),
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

    /// Names that match these substrings (case-insensitive) are known
    /// glute / core / shoulder ACTIVATION patterns — they belong in
    /// prehab or a warm-up block, never in a strength session pool.
    /// Add new entries here when a new activation move starts leaking
    /// into strength days from the Supabase catalog.
    private static let activationNameBlocklist: [String] = [
        "donkey kick", "fire hydrant", "clamshell",
        "bird dog", "dead bug", "glute bridge",
        "band pull-apart", "band pull apart",
        "wall slide", "scapular slide", "scapular wall slide",
        "external rotation with band", "internal rotation with band",
        "monster walk", "lateral band walk", "lateral walk",
        "hip abduction", "hip adduction",
        "leg raise hold", "kickback",
        "isometric", "ankle pump", "calf pump"
    ]

    /// Strength-pool gate. Returns true if the exercise is appropriate
    /// for a body-part strength session.
    ///
    /// Excludes:
    /// - Explicit rehab / prehab / mobility flags or movement patterns.
    /// - Known activation-name patterns (see `activationNameBlocklist`).
    /// - Pure bodyweight movements with low impact AND low spinal load
    ///   AND no compound tag — these are almost always activation work
    ///   (Donkey Kicks, Bird Dogs, etc.) that the Supabase exercise
    ///   catalog tags as "hinge"/"core" but the user perceives as warm-up.
    /// Collapses exercises that share a name (case/whitespace-insensitive)
    /// to one entry. The LAST occurrence wins so that, in a `main + rehab`
    /// pool, the rehab row (with phase/region metadata) replaces the plain
    /// main-table clone. Original relative order is preserved.
    static func dedupedByName(_ pool: [Exercise]) -> [Exercise] {
        var winner: [String: Exercise] = [:]
        var order: [String] = []
        for ex in pool {
            let key = ex.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if winner[key] == nil { order.append(key) }
            winner[key] = ex
        }
        return order.compactMap { winner[$0] }
    }

    static func qualifiesAsStrength(_ ex: Exercise) -> Bool {
        if ex.isRehab || ex.isPrehab { return false }
        if ex.pattern == .rehab || ex.pattern == .mobility { return false }

        let n = ex.name.lowercased()
        for token in activationNameBlocklist where n.contains(token) {
            return false
        }

        // Heuristic load floor for body-part strength: must have either
        //   - moderate impact OR moderate spinal load (real strength
        //     compound or loaded isolation), OR
        //   - non-bodyweight equipment (machine / DB / BB / cable),
        // OR be explicitly tagged as compound. Bodyweight + low impact
        // + low spinal + no compound tag → almost certainly an
        // activation move.
        let impact = ex.impactLevel.lowercased()
        let spinal = ex.spinalLoad.lowercased()
        let hasLoad = impact == "moderate" || impact == "high"
            || spinal == "moderate" || spinal == "high"
        let equipmentLower = ex.equipment.map { $0.lowercased() }
        let hasExternalLoad = equipmentLower.contains { eq in
            eq.contains("barbell") || eq.contains("dumbbell")
                || eq.contains("kettlebell") || eq.contains("machine")
                || eq.contains("cable") || eq.contains("rack")
                || eq.contains("trap bar") || eq.contains("sled")
                || eq.contains("smith")
        }
        let isTaggedCompound = ex.movementTags
            .map { $0.lowercased() }
            .contains("compound")

        return hasLoad || hasExternalLoad || isTaggedCompound
    }

    /// Region affinity check used by program generation so the day's
    /// injury-aware behaviour (classifier, prehab Block A, regression)
    /// only fires when the workout's region overlaps the injury region.
    ///
    /// Examples:
    /// - Cervical injury + Lower Body day → false (no overlap)
    /// - Cervical injury + Upper Body / Push / Pull day → true
    /// - Knee injury + Upper Body / Push / Pull → false
    /// - Knee injury + Lower Body / Legs → true
    /// - Lumbar/core/hip injury → true on every day (spine loads everything)
    /// - General / rehab / mobility focus → true (whole-body session)
    /// Expands the app's injury region keys (e.g. "neck", "lower_back")
    /// into the broader vocabulary used by the rehab_exercises table's
    /// `body_region` column ("cervical", "lumbar", etc.) so the rehab
    /// catalog filter actually matches the user's injury.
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

    /// Turns the week-1 template into a full mesocycle. Volume accumulates
    /// (+1 set on compounds every 2 weeks, capped at 5), effort tightens
    /// (3 RIR → 0-1 RIR), the final week of a ≥6-week block deloads at half
    /// volume (Coleman 2024), and each lift is seeded with a recommended load
    /// from strength history. Rehab work keeps its dose and effort.
    private func expandWeeks(_ weekOne: [Workout], totalWeeks: Int, goal: TrainingGoal) -> [Workout] {
        var result: [Workout] = []
        for week in 1...max(1, totalWeeks) {
            let isDeload = totalWeeks >= 6 && (week == totalWeeks || week % 6 == 0)
            let blockWeek = ((week - 1) % 6) + 1
            for template in weekOne {
                let exercises = template.exercises.map { we -> WorkoutExercise in
                    let ex = we.exercise
                    let isTherapeutic = ex.isRehab || ex.isPrehab || ex.pattern == .rehab || ex.pattern == .mobility
                    let bump = isTherapeutic ? 0 : (ex.isCompound ? (blockWeek - 1) / 2 : (blockWeek >= 3 ? 1 : 0))
                    let sets = isDeload && !isTherapeutic ? max(2, we.sets / 2) : min(5, we.sets + bump)
                    let rpe: Int
                    if isTherapeutic { rpe = 5 }
                    else if isDeload { rpe = 6 }
                    else if goal == .strength { rpe = min(9, 7 + (blockWeek - 1) / 2) }
                    else { rpe = min(10, 7 + (blockWeek - 1) / 2 + (blockWeek >= 5 ? 1 : 0)) }
                    let load = isTherapeutic ? nil : startingLoad?(ex, we.reps)
                    // Rest follows the evidence: ≥2 min on compounds, 3 min for
                    // heavy strength work, 60-90 s for isolation/therapeutic work.
                    let rest: Int
                    if isTherapeutic { rest = we.restSeconds }
                    else if ex.isCompound { rest = goal == .strength ? 180 : 120 }
                    else { rest = 90 }
                    return WorkoutExercise(
                        exercise: ex,
                        sets: sets,
                        reps: we.reps,
                        restSeconds: rest,
                        notes: we.notes,
                        order: we.order,
                        prescribedWeightLbs: load,
                        targetRPE: rpe,
                        tempo: we.tempo
                    )
                }
                result.append(Workout(
                    programId: template.programId,
                    weekNumber: week,
                    dayNumber: template.dayNumber,
                    name: template.name + (isDeload ? " (Deload)" : ""),
                    exercises: exercises,
                    estimatedDuration: WorkoutEngine.estimateDuration(exercises: exercises)
                ))
            }
        }
        return result
    }

    static func injuryAffectsWorkout(injury: Injury, focus: SplitFocus) -> Bool {
        // Whole-body or rehab/mobility/hybrid sessions: every injury matters.
        switch focus {
        case .general, .rehab, .mobility, .rehabFullBody:
            return true
        case .push, .pull, .upperBody, .lowerBody:
            break
        }

        let region = WorkoutEngine.injuryKey(for: injury.bodyPart).lowercased()

        // Spine + core + hip impact every session — they're stabilisers
        // every load goes through. Always run the safety pipeline.
        let stabilizerRegions: Set<String> = [
            "lower_back", "upper_back", "core", "neck"
        ]
        // Actually: cervical-spine injury does NOT affect a Lower Body
        // day at the load level (squat doesn't compress C-spine the way
        // an overhead does). Lumbar/core/hip do. Split accordingly.
        let upperBodyAffectingRegions: Set<String> = [
            "neck", "shoulder", "chest", "upper_back",
            "elbow", "wrist", "upper_arm", "forearm"
        ]
        let lowerBodyAffectingRegions: Set<String> = [
            "hip", "knee", "ankle", "lower_leg", "upper_leg"
        ]
        // Lumbar / core: affects both halves because squat AND deadlift
        // AND overhead press all load the spine.
        let bothHalvesRegions: Set<String> = [
            "lower_back", "core"
        ]
        _ = stabilizerRegions // kept for future fine-grained tuning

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

        case "Rehab + Full Strength":
            // Full pool — rehab exercises plus all strength patterns. The injury
            // tolerance filter (cervical/lumbar caps + joint blocking) removes
            // anything that flares the injury. No up-front pool restriction
            // because ExerciseFilterService handles the cervical gating.
            return pool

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

        // MARK: - Conditioning

        case "HIIT Circuit":
            // Compound full-body movements with low joint load — kettlebell
            // swings, sled pushes, jumping jack variations, burpee regressions.
            return pool.filter { ex in
                let tags = Set(ex.movementTags.map { $0.lowercased() })
                let nm = ex.name.lowercased()
                return tags.contains("explosive") || tags.contains("plyometric")
                    || nm.contains("swing") || nm.contains("sled") || nm.contains("burpee")
                    || nm.contains("jump") || nm.contains("circuit") || nm.contains("hiit")
                    || ex.pattern == .lunge || ex.pattern == .squat
            }

        case "Metabolic Full Body":
            return pool.filter { ex in
                pushPatterns.contains(ex.pattern) || pullPatterns.contains(ex.pattern)
                || legPatterns.contains(ex.pattern)
                || ex.movementTags.contains("compound")
            }

        case "Conditioning Endurance":
            let nm: (Exercise) -> String = { $0.name.lowercased() }
            return pool.filter { ex in
                let n = nm(ex)
                return n.contains("run") || n.contains("row") || n.contains("bike")
                    || n.contains("erg") || n.contains("ski") || n.contains("step")
                    || ex.category.lowercased().contains("cardio")
                    || ex.impactLevel.lowercased() != "high"
            }

        // MARK: - Mobility & Prehab

        case "Upper Mobility & Prehab":
            return pool.filter { ex in
                (ex.pattern == .mobility || ex.isPrehab)
                && (ex.primaryMuscleGroups.contains(where: { $0.isUpperBody })
                    || ex.allMuscleGroups.contains(.shoulders)
                    || ex.allMuscleGroups.contains(.rotatorCuff))
            }

        case "Lower Mobility & Prehab":
            return pool.filter { ex in
                (ex.pattern == .mobility || ex.isPrehab)
                && (ex.primaryMuscleGroups.contains(where: { $0.isLowerBody })
                    || ex.allMuscleGroups.contains(.hipFlexors))
            }

        case "Spine Mobility & Activation":
            return pool.filter { ex in
                (ex.pattern == .mobility || ex.isPrehab || ex.pattern == .core)
                && (ex.allMuscleGroups.contains(.core)
                    || ex.allMuscleGroups.contains(.lowerBack)
                    || ex.allMuscleGroups.contains(.upperBack))
            }

        case "Full Body Flow":
            return pool.filter { ex in
                ex.pattern == .mobility || ex.isPrehab
                || ex.category.lowercased().contains("mobility")
            }

        // MARK: - Athletic Performance

        case "Power & Plyo":
            return pool.filter { ex in
                let tags = Set(ex.movementTags.map { $0.lowercased() })
                return tags.contains("plyometric") || tags.contains("explosive")
                    || tags.contains("ballistic") || tags.contains("power")
            }

        case "Speed & Agility":
            let nm: (Exercise) -> String = { $0.name.lowercased() }
            return pool.filter { ex in
                let n = nm(ex)
                return n.contains("sprint") || n.contains("agility")
                    || n.contains("shuffle") || n.contains("bound") || n.contains("hop")
                    || n.contains("skip") || n.contains("ladder")
                    || ex.pattern == .lunge
            }

        case "Heavy Strength":
            // Big-3 + heavy compounds, hypertrophy-allergic — only patterns
            // that respond to heavy loading
            return pool.filter { ex in
                ex.isCompound && (ex.pattern == .squat || ex.pattern == .hinge
                                  || ex.pattern == .push || ex.pattern == .pull)
            }

        case "Explosive Lower":
            return pool.filter { ex in
                legPatterns.contains(ex.pattern)
                && (ex.movementTags.contains("explosive")
                    || ex.movementTags.contains("plyometric")
                    || ex.name.lowercased().contains("jump")
                    || ex.name.lowercased().contains("clean")
                    || ex.name.lowercased().contains("snatch"))
            }

        // MARK: - Return to Sport (bridges rehab → athletic)

        case "Return Prehab Upper":
            return pool.filter { ex in
                (ex.isPrehab || ex.isRehab || ex.pattern == .mobility)
                && ex.primaryMuscleGroups.contains(where: { $0.isUpperBody })
            }

        case "Return Prehab Lower":
            return pool.filter { ex in
                (ex.isPrehab || ex.isRehab || ex.pattern == .mobility)
                && ex.primaryMuscleGroups.contains(where: { $0.isLowerBody })
            }

        case "Return Strength Upper":
            return pool.filter { ex in
                !ex.isRehab && ex.impactLevel.lowercased() != "high"
                && (pushPatterns.contains(ex.pattern) || pullPatterns.contains(ex.pattern)
                    || ex.primaryMuscleGroups.contains(where: { $0.isUpperBody }))
            }

        case "Return Strength Lower":
            return pool.filter { ex in
                !ex.isRehab && ex.impactLevel.lowercased() != "high"
                && (legPatterns.contains(ex.pattern)
                    || ex.primaryMuscleGroups.contains(where: { $0.isLowerBody }))
            }

        case "Light Plyo & Agility":
            // Low-impact plyo variations safe for late-stage rehab
            return pool.filter { ex in
                let tags = Set(ex.movementTags.map { $0.lowercased() })
                let lowImpact = ex.impactLevel.lowercased() != "high"
                return lowImpact
                    && (tags.contains("plyometric") || tags.contains("explosive")
                        || ex.name.lowercased().contains("hop")
                        || ex.name.lowercased().contains("skip"))
            }

        default:
            return pool
        }
    }
}
