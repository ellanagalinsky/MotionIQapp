import Foundation

// MARK: - Algorithm Input

/// All user-profile inputs required to generate a personalized
/// multi-week program. Constructed by the view layer from onboarding
/// answers, the injury panel, and the program-builder selections.
struct ProgramAlgorithmInput {
    /// Active user injuries — drives the safety filter and prescription gates.
    let injuries: [Injury]

    /// One of the 8 active `Goal` cases (rehab → return to sport).
    let programType: Goal

    /// Beginner / intermediate / advanced / elite. Gates athletic + RTS.
    let experienceLevel: ExperienceLevel

    /// Free-text goals from the user, e.g. ["lose weight",
    /// "reduce knee pain", "return to basketball"]. Sent verbatim
    /// to OpenAI so it can tune the program rationale.
    let goals: [String]

    /// User's available equipment (e.g. ["barbell","dumbbell","cable_machine"]).
    let availableEquipment: [String]

    /// Sessions per week, clamped to 2…6.
    let daysPerWeek: Int

    /// Subjective pain level 0–10. ≥ 7 forces rehab/mobility only.
    let painLevel: Int

    /// Target session length in minutes (30 / 45 / 60 / 90).
    let sessionDurationMinutes: Int

    /// Program length in weeks. Drives the progression schedule.
    let lengthWeeks: ProgramLength

    init(
        injuries: [Injury],
        programType: Goal,
        experienceLevel: ExperienceLevel,
        goals: [String] = [],
        availableEquipment: [String] = [],
        daysPerWeek: Int,
        painLevel: Int = 0,
        sessionDurationMinutes: Int = 60,
        lengthWeeks: ProgramLength = .eightWeeks
    ) {
        self.injuries = injuries
        self.programType = programType
        self.experienceLevel = experienceLevel
        self.goals = goals
        self.availableEquipment = availableEquipment
        self.daysPerWeek = max(2, min(6, daysPerWeek))
        self.painLevel = max(0, min(10, painLevel))
        self.sessionDurationMinutes = sessionDurationMinutes
        self.lengthWeeks = lengthWeeks
    }
}

// MARK: - OpenAI Response Shape

/// JSON returned by the `analyzeMovement` Edge Function. Each day in
/// `weeklyTemplate` names a focus area and lists exercise NAMES that
/// must exist in the supplied safe pool — we map them back to
/// real `Exercise` objects locally in Step 4.
struct OpenAIProgramResponse: Codable {
    let weeklyTemplate: [DayTemplate]
    let progressionNotes: String?
    let rehabPhase: String?
    let coachingCues: [String]?
    let weeklyGoals: [String]?

    struct DayTemplate: Codable {
        let day: Int
        let focus: String
        let exerciseNames: [String]
        let warmup: [String]?
    }
}

// MARK: - Algorithm Errors

enum ProgramAlgorithmError: LocalizedError {
    case painTooHighForNonRehabProgram(level: Int)
    case experienceGateFailed(goal: Goal, required: ExperienceLevel)
    case emptySafePool
    case openAIResponseUnparseable(String)
    case noExercisesMatchedOpenAITemplate

    var errorDescription: String? {
        switch self {
        case .painTooHighForNonRehabProgram(let level):
            "Pain level \(level)/10 is too high for non-rehab programs. Try Rehab Only or Mobility & Prehab."
        case .experienceGateFailed(let goal, let required):
            "\(goal.displayName) requires \(required.displayName) experience or higher."
        case .emptySafePool:
            "No exercises survived the injury safety filter. Tighten your equipment or relax pain level."
        case .openAIResponseUnparseable(let raw):
            "AI response could not be parsed: \(raw.prefix(120))…"
        case .noExercisesMatchedOpenAITemplate:
            "AI returned exercise names that don't match the safe pool."
        }
    }
}

// MARK: - Program Algorithm Service

/// Orchestrates the 4-step program generation pipeline:
///   1. Validate inputs (gating)
///   2. Local safety filter (Supabase contraindications + biomechanical caps)
///   3. OpenAI program structure (weekly template + rationale)
///   4. Local assembly (sets/reps/rest + week-over-week progression)
///
/// **Architectural principle**: OpenAI is responsible for selecting
/// the *order, focus, and rationale* — NEVER for safety determination.
/// The deterministic safety filter runs BEFORE the model is called, so
/// the AI can only pick from a pre-validated safe pool.
struct ProgramAlgorithmService {

    // MARK: Dependencies (injected for testability)

    private let supabase: SupabaseService.Type
    private let ai: AIService
    private let filterService: ExerciseFilterService
    private let workoutGenerator: WorkoutGenerator
    private let contraIntelligence: ContraindicationIntelligenceService

    init(
        supabase: SupabaseService.Type = SupabaseService.self,
        ai: AIService = AIService.shared,
        filterService: ExerciseFilterService = ExerciseFilterService(),
        workoutGenerator: WorkoutGenerator = WorkoutGenerator()
    ) {
        self.supabase = supabase
        self.ai = ai
        self.filterService = filterService
        self.workoutGenerator = workoutGenerator
        self.contraIntelligence = ContraindicationIntelligenceService(ai: ai)
    }

    // MARK: Public Entry Point

    /// Generates and returns a fully assembled multi-week `Program`.
    /// Caller is responsible for saving to AppState / Supabase if desired
    /// (use `saveProgram` for persistence to the user_programs table).
    func generateProgram(
        input: ProgramAlgorithmInput,
        exercisePool: [Exercise],
        contraindications: [String: [ContraindicationRow]],
        modifications: [ExerciseModification]
    ) async throws -> Program {
        // Step 1
        try validateInputs(input)

        // Step 2 — Deterministic safety filter (Supabase contraindications)
        let safePool = applySafetyFilter(
            input: input,
            exercises: exercisePool,
            contraindications: contraindications,
            modifications: modifications
        )
        guard !safePool.exercises.isEmpty else {
            throw ProgramAlgorithmError.emptySafePool
        }

        // Step 2.5 — AI enrichment: refine the safe pool with clinical nuance.
        // For each active injury, OpenAI classifies every safe-pool exercise as:
        //   "safe" | "modify" | "avoid_acute" | "contraindicated"
        // Results are cached 7 days in ai_contraindication_cache so this is
        // typically instant after the first call. Supabase hard blocks always win —
        // this layer can only add "modify" or "avoid_acute" guidance, never unblock.
        var enrichedPool = safePool.exercises
        var modificationNotes: [String: String] = [:]   // exerciseName → modification instruction

        if !input.injuries.isEmpty {
            let injuredRegionKeys = Set(input.injuries.map {
                WorkoutEngine.injuryKey(for: $0.bodyPart)
            })

            for injury in input.injuries where injury.isActive {
                if let enrichment = try? await contraIntelligence.enrichContraindications(
                    injuryID: injury.id.uuidString,
                    injuryName: injury.name,
                    severity: injury.severity,
                    bodyRegion: WorkoutEngine.injuryKey(for: injury.bodyPart),
                    experienceLevel: input.experienceLevel,
                    exercises: enrichedPool
                ) {
                    let advisories = contraIntelligence.mergedAdvisory(
                        exercises: enrichedPool,
                        supabaseContraindications: contraindications,
                        aiResponse: enrichment,
                        injuredRegionKeys: injuredRegionKeys
                    )
                    // Remove exercises the AI classified as fully contraindicated
                    // and collect modification instructions for "modify" exercises.
                    enrichedPool = enrichedPool.filter { exercise in
                        guard let advisory = advisories[exercise.id] else { return true }
                        if advisory.shouldExclude { return false }
                        if advisory.classification == .avoidAcute {
                            // Only exclude in acute phase (pain > 6 or explicit acute phase)
                            return input.painLevel <= 6
                        }
                        if advisory.classification == .modify,
                           let note = advisory.modification {
                            modificationNotes[exercise.name] = note
                        }
                        return true
                    }
                }
            }
        }

        // Step 3 — OpenAI program structure: picks order, focus, rationale
        let aiResponse = try await requestOpenAIStructure(
            input: input,
            safePool: enrichedPool,
            modificationNotes: modificationNotes
        )

        // Step 4
        let program = assembleProgram(
            input: input,
            aiResponse: aiResponse,
            safePool: safePool,
            allExercises: exercisePool
        )

        return program
    }

    // MARK: Step 1 — Validation

    /// Hard gates that must pass before any expensive work runs.
    private func validateInputs(_ input: ProgramAlgorithmInput) throws {
        // Pain ≥ 7 forces rehab/mobility — anything else is unsafe to
        // prescribe regardless of injury data.
        let painSafePrograms: Set<Goal> = [.rehabilitation, .mobility]
        if input.painLevel >= 7 && !painSafePrograms.contains(input.programType) {
            throw ProgramAlgorithmError.painTooHighForNonRehabProgram(level: input.painLevel)
        }

        // Experience-level gates for athletic + return-to-sport
        if let required = input.programType.minimumExperience,
           input.experienceLevel.rank < required.rank {
            throw ProgramAlgorithmError.experienceGateFailed(
                goal: input.programType, required: required)
        }
    }

    // MARK: Step 2 — Local Safety Filter

    /// Runs the full client-side safety pipeline using existing services.
    /// Returns the safe pool plus any modification substitutions found.
    private func applySafetyFilter(
        input: ProgramAlgorithmInput,
        exercises: [Exercise],
        contraindications: [String: [ContraindicationRow]],
        modifications: [ExerciseModification]
    ) -> FilterResult {
        // Build region-specific tolerances + biomechanical caps from the
        // user's injuries. Drives both the pre-filter score and the hard
        // block for cap violations (cervical/lumbar/axial/etc.).
        let tolerance = InjuryToleranceBuilder.build(from: input.injuries)

        // Equipment narrowing — if the user has limited gear, drop
        // exercises that need anything outside their available set.
        let equipmentSet = Set(input.availableEquipment.map { $0.lowercased() })
        let availabilityFiltered = exercises.filter { ex in
            guard !equipmentSet.isEmpty else { return true }
            // Bodyweight always allowed; otherwise require overlap.
            let needs = Set(ex.equipment.map { $0.lowercased() })
            if needs.contains("bodyweight") || needs.isEmpty { return true }
            return !needs.isDisjoint(with: equipmentSet)
        }

        // Full pipeline: muscle filter → contraindication block → substitute
        // → biomechanical hard-block (inside isHardBlocked) → score & sort.
        let result = filterService.filterWithSubstitutions(
            exercises: availabilityFiltered,
            selectedMuscles: [],
            selectedInjuries: input.injuries,
            contraindications: contraindications,
            modifications: modifications,
            injuryTolerance: tolerance
        )

        // Final hard-block pass against per-region biomechanical caps
        // (handles indirect loading patterns like overhead press loading
        // the cervical spine even though .neck isn't a listed muscle).
        let finalSafe = result.exercises.filter { !tolerance.isHardBlocked(for: $0) }

        return FilterResult(
            exercises: finalSafe,
            substitutions: result.substitutions
        )
    }

    // MARK: Step 3 — OpenAI Program Structure

    /// Sends the structured prompt to the Edge Function and decodes the
    /// JSON response. Names only are sent — never full Exercise objects.
    private func requestOpenAIStructure(
        input: ProgramAlgorithmInput,
        safePool: [Exercise],
        modificationNotes: [String: String] = [:]
    ) async throws -> OpenAIProgramResponse {
        let prompt = buildPrompt(input: input, safePool: safePool, modificationNotes: modificationNotes)
        let raw = try await ai.analyzeMovement(prompt: prompt)
        return try decodeAIResponse(raw)
    }

    /// Constructs the clinical-physiologist system prompt. Includes the
    /// safe-pool names grouped by category and any modification instructions
    /// from the AI enrichment layer so OpenAI can reference them in cues.
    private func buildPrompt(
        input: ProgramAlgorithmInput,
        safePool: [Exercise],
        modificationNotes: [String: String] = [:]
    ) -> String {
        let groupedNames = Dictionary(grouping: safePool, by: { $0.category })
            .mapValues { $0.map(\.name) }

        let injurySummary = input.injuries.map { inj in
            let restricted = inj.restrictedPatterns.map(\.rawValue).joined(separator: ", ")
            return "\(inj.bodyPart.displayName) [\(inj.severity.rawValue)] restricted: \(restricted)"
        }.joined(separator: "; ")

        // Shuffle each category so OpenAI sees a different ordering on every
        // generation — prevents identical exercise selection across programs.
        let groupedJSON = groupedNames
            .map { "\"\($0.key)\": \($0.value.shuffled().prefix(40))" }
            .joined(separator: ", ")

        // Modification notes tell OpenAI which exercises need form adjustments
        // — already safety-validated, just need special coaching cues.
        let modsSection = modificationNotes.isEmpty ? "" : """

        - Exercise modifications required (include these in coachingCues):
          \(modificationNotes.map { "  \($0.key): \($0.value)" }.joined(separator: "\n"))
        """

        return """
        You are a clinical exercise physiologist. Given these constraints:
        - Program type: \(input.programType.rawValue) (\(input.programType.displayName))
        - Injuries: \(injurySummary.isEmpty ? "none" : injurySummary)
        - Pain level: \(input.painLevel)/10 — if > 6, only prescribe rehab/mobility
        - Goals: \(input.goals.joined(separator: ", "))
        - Days/week: \(input.daysPerWeek), Session length: \(input.sessionDurationMinutes) min
        - Experience: \(input.experienceLevel.displayName)
        - Available equipment: \(input.availableEquipment.joined(separator: ", "))\(modsSection)
        - Safe exercises available (pre-validated, do NOT recommend anything outside this list):
          { \(groupedJSON) }

        Structure the week using current resistance-training evidence:
        - Hit every trained muscle ≥2×/week; spread 10-20 weekly hard sets per muscle across the days (beginners ~10).
        - Order each day compound-first (squat/hinge/push/pull), then single-joint work for muscles the compounds under-load; favor full-ROM, long-muscle-length variants.
        - Keep the primary compound lift for each pattern the same across days/weeks so double progression can be tracked; vary accessories.
        - For non-specific low back pain, general progressive strengthening is as effective as core-specific work; include hinge and carry patterns when pain ≤ 6.
        - Warmup: 5 min general + 2 ramp-up sets of the first lift; no long static stretching before lifting.

        Return STRICT JSON with this exact shape (no markdown fences):
        {
          "weeklyTemplate": [
            { "day": 1, "focus": "Lower Body Push", "exerciseNames": ["..."], "warmup": ["..."] }
          ],
          "progressionNotes": "...",
          "rehabPhase": "acute|subacute|return_to_function|return_to_sport",
          "coachingCues": ["..."],
          "weeklyGoals": ["..."]
        }

        Every exerciseName MUST exactly match one of the names in the safe list.
        """
    }

    /// Strips any leading/trailing markdown or whitespace and decodes
    /// the AI's JSON body. Throws a structured error if parsing fails
    /// so the caller can surface a useful message.
    private func decodeAIResponse(_ raw: String) throws -> OpenAIProgramResponse {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // OpenAI sometimes wraps JSON in ```json fences — strip them.
        if trimmed.hasPrefix("```") {
            if let firstNewline = trimmed.firstIndex(of: "\n") {
                trimmed = String(trimmed[trimmed.index(after: firstNewline)...])
            }
            if let endRange = trimmed.range(of: "```", options: .backwards) {
                trimmed = String(trimmed[..<endRange.lowerBound])
            }
            trimmed = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard let data = trimmed.data(using: .utf8) else {
            throw ProgramAlgorithmError.openAIResponseUnparseable(raw)
        }
        do {
            return try JSONDecoder().decode(OpenAIProgramResponse.self, from: data)
        } catch {
            throw ProgramAlgorithmError.openAIResponseUnparseable(raw)
        }
    }

    // MARK: Step 4 — Local Assembly

    /// Maps the AI's exercise-name selections back to real `Exercise`
    /// objects from the safe pool, applies `WorkoutGenerator` to derive
    /// sets/reps/rest, and replicates the structure across all weeks
    /// with progressive overload.
    private func assembleProgram(
        input: ProgramAlgorithmInput,
        aiResponse: OpenAIProgramResponse,
        safePool: FilterResult,
        allExercises: [Exercise]
    ) -> Program {
        let programId = UUID()
        let totalWeeks = input.lengthWeeks.rawValue

        // Build a name → Exercise lookup, case-insensitive, against the
        // safe pool. Anything unknown is silently dropped (still valid —
        // the safe pool is the source of truth for safety).
        let nameLookup: [String: Exercise] = Dictionary(
            safePool.exercises.map { ($0.name.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        // The weekly template the AI returned — used as a master that
        // every program week is built from (with progression applied).
        let template = aiResponse.weeklyTemplate.prefix(input.daysPerWeek)

        // WeeklySplit metadata for the Program model
        let weeklySplit: [WorkoutDay] = template.map { day in
            WorkoutDay(dayOfWeek: day.day, workoutType: day.focus, isRestDay: false)
        }

        let tolerance = InjuryToleranceBuilder.build(from: input.injuries)
        let progression = ProgressionScheme(
            type: .linear,
            weeklyVolumeIncrease: 5.0,
            deloadFrequency: 6
        )

        var workouts: [Workout] = []
        for week in 1...totalWeeks {
            let isDeloadWeek = isDeloadWeek(week, totalWeeks: totalWeeks, progression: progression)
            let weekRPE = targetRPE(week: week, isDeload: isDeloadWeek, goal: input.programType)

            for (idx, day) in template.enumerated() {
                let mapped = day.exerciseNames.compactMap {
                    nameLookup[$0.lowercased()]
                }
                guard !mapped.isEmpty else { continue }

                // Use the existing WorkoutGenerator to derive sets/reps,
                // respecting the program type and injury tolerance.
                // Shuffle so the generator's first-fit selection varies
                // across program generations with the same exercise pool.
                let items = workoutGenerator.generateWorkout(
                    from: mapped.shuffled(),
                    goal: input.programType.trainingGoal,
                    injuries: input.injuries,
                    substitutions: safePool.substitutions,
                    injuryTolerance: tolerance
                )

                // Mesocycle progression: volume accumulates from baseline by
                // +1 set on compounds every 2 weeks (capped at 5), effort tightens
                // from 3 RIR → 0-1 RIR, and the final week of a ≥6-week block is
                // a half-volume deload. Load progresses via double progression
                // in adaptNextWorkout, not by a fixed weekly %.
                let progressed = items.enumerated().map { i, item in
                    let setsAdjusted = progressedSets(
                        base: item.sets,
                        week: week,
                        isDeload: isDeloadWeek,
                        isCompound: item.exercise.isCompound
                    )
                    let rirNote = isDeloadWeek
                        ? "Deload: -10% load, \(10 - weekRPE) RIR"
                        : "\(10 - weekRPE) RIR on working sets"
                    return WorkoutExercise(
                        exercise: item.exercise,
                        sets: setsAdjusted,
                        reps: item.reps,
                        restSeconds: defaultRest(for: input.programType, isCompound: item.exercise.isCompound),
                        notes: [item.modificationReason, rirNote].compactMap { $0 }.joined(separator: " · "),
                        order: i,
                        targetRPE: weekRPE,
                        tempo: item.exercise.isRehab ? "3-0-3-0" : "2-0-1-0"
                    )
                }

                workouts.append(Workout(
                    programId: programId,
                    weekNumber: week,
                    dayNumber: day.day,
                    name: day.focus + (isDeloadWeek ? " (Deload)" : ""),
                    exercises: progressed,
                    estimatedDuration: input.sessionDurationMinutes
                ))
            }
        }

        return Program(
            id: programId,
            name: "\(input.lengthWeeks.displayName) \(input.programType.displayName)",
            lengthWeeks: input.lengthWeeks,
            goal: input.programType,
            weeklySplit: weeklySplit,
            progressionScheme: progression,
            experienceLevel: input.experienceLevel,
            workouts: workouts,
            currentWeek: 1,
            createdAt: Date(),
            isActive: false
        )
    }

    /// Scheduled deloads aren't required for continued gains (Coleman 2024),
    /// so only the last week of each block ≥6 weeks deloads; 4-week programs never do.
    private func isDeloadWeek(_ week: Int, totalWeeks: Int, progression: ProgressionScheme) -> Bool {
        guard totalWeeks >= 6 else { return false }
        return week == totalWeeks || week % progression.deloadFrequency == 0
    }

    /// Volume accumulation across the block: +1 set on compounds every 2 weeks
    /// (weeks 1-2 baseline, 3-4 +1, 5+ +2), capped at 5; isolations +1 from week 3.
    /// Deload halves the volume. Position within the current block is used so
    /// 12- and 16-week programs restart accumulation after each deload.
    private func progressedSets(base: Int, week: Int, isDeload: Bool, isCompound: Bool) -> Int {
        if isDeload { return max(2, base / 2) }
        let blockWeek = ((week - 1) % 6) + 1
        let bump = isCompound ? (blockWeek - 1) / 2 : (blockWeek >= 3 ? 1 : 0)
        return min(5, base + bump)
    }

    /// RPE = 10 − target RIR. Effort tightens across the block (3 RIR → 0-1 RIR),
    /// strength stays 1-3 RIR because proximity to failure adds little to
    /// strength gain but a lot of fatigue; rehab is capped at RPE 6.
    private func targetRPE(week: Int, isDeload: Bool, goal: Goal) -> Int {
        if isDeload { return 6 }
        let blockWeek = ((week - 1) % 6) + 1
        switch goal.trainingGoal {
        case .rehab:          return 5
        case .rehabStrength:  return min(7, 5 + (blockWeek - 1) / 2)
        case .strength:       return min(9, 7 + (blockWeek - 1) / 2)
        case .hypertrophy, .conditioning:
            return min(10, 7 + (blockWeek - 1) / 2 + (blockWeek >= 5 ? 1 : 0))
        }
    }

    /// Rest by exercise type: compounds need ≥2 min to preserve per-set reps
    /// (Schoenfeld 2016; Singer 2024); isolations recover in 60-90 s.
    private func defaultRest(for goal: Goal, isCompound: Bool) -> Int {
        switch goal.trainingGoal {
        case .strength:      return isCompound ? 180 : 120
        case .hypertrophy:   return isCompound ? 120 : 90
        case .conditioning:  return isCompound ? 90 : 60
        case .rehab:         return 60
        case .rehabStrength: return isCompound ? 120 : 90
        }
    }

    // MARK: Persistence (extension point)

    /// Persists the generated program to the Supabase `user_programs`
    /// table. Expected schema:
    ///   user_programs (
    ///     program_id text primary key,
    ///     user_id uuid references auth.users,
    ///     payload jsonb,         -- encoded Program
    ///     created_at timestamptz default now()
    ///   )
    ///
    /// Returns the saved program unchanged. Throws if the network call
    /// or encoding fails; caller is responsible for surfacing the error.
    func saveProgram(_ program: Program, userID: String) async throws -> Program {
        try await SupabaseService.saveUserProgram(program, userID: userID)
        return program
    }
}
