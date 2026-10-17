import Foundation

/// AI-first workout generation service.
///
/// Calls the `generateWorkout` or `generateRehabWorkout` Supabase Edge Function
/// to produce a complete session, then maps AI exercise names back to DB
/// Exercise objects (exact match → fuzzy match → synthetic fallback).
/// The caller is responsible for running the contraindication filter on the
/// returned exercises — this service only generates, never filters.
enum AIWorkoutService {

    // MARK: - Request context

    struct WorkoutContext {
        let split: String
        let goal: String                   // TrainingGoal rawValue
        let experienceLevel: String        // ExperienceLevel rawValue
        let weekNumber: Int
        let lengthWeeks: Int
        let injuries: [InjuryContext]
        let availableEquipment: [String]
        let recentExercises: [String]      // names already used this week
        let exerciseCount: Int
        let isRehabDay: Bool
        let rehabPhase: String             // RehabPhase rawValue
        /// DB exercise names filtered to this split — AI must select from this list.
        /// Sending only the relevant subset keeps the prompt tight (~50–150 names).
        let catalogExerciseNames: [String]
    }

    struct InjuryContext: Encodable {
        let name: String
        let bodyRegion: String
        let severity: String
        let rehabPhase: String
        let painScore: Int?
        let catalogId: String?   // injury_catalog.catalog_id — drives protocol priority in Edge Function
        /// Movement restriction tokens (e.g. "overhead", "axial_compression") the model must avoid.
        let restrictions: [String]
    }

    // MARK: - Response shapes

    private struct WorkoutResponse: Decodable {
        let workoutName: String?
        let rationale: String?
        let phaseRationale: String?
        let progressionNote: String?
        let estimatedDurationMinutes: Int?
        let exercises: [AIExercise]
    }

    struct AIExercise: Decodable {
        let name: String
        let primaryMuscle: String
        let movementPattern: String
        let equipment: String
        let sets: Int
        let reps: String
        let restSeconds: Int?
        let rpe: Int?          // target RPE 1–10
        let tempo: String?     // e.g. "3-1-1-0" (ecc-pause-con-top) or "slow eccentric"
        let isCompound: Bool?
        let isTherapeutic: Bool?
        let clinicalNote: String?
    }

    // MARK: - Result

    struct GeneratedWorkout {
        let exercises: [WorkoutExercise]
        let rationale: String
        let estimatedDurationMinutes: Int
    }

    // MARK: - Public API

    /// Generates a complete workout using the AI Edge Function.
    /// Maps AI exercise names to DB Exercise objects where possible.
    /// Returns nil if the Edge Function call fails — caller should fall back
    /// to the algorithmic WorkoutGenerator.
    static func generateWorkout(
        context: WorkoutContext,
        dbExercises: [Exercise]
    ) async -> GeneratedWorkout? {
        guard AIFeatures.enabled else { return nil }   // on-device generator takes over
        do {
            let response = try await callEdgeFunction(context: context)
            let workoutExercises = mapToWorkoutExercises(
                aiExercises: response.exercises,
                dbExercises: dbExercises,
                context: context
            )
            guard !workoutExercises.isEmpty else { return nil }

            let rationale = response.rationale
                ?? response.phaseRationale
                ?? "AI-generated session for \(context.split)."
            let duration = response.estimatedDurationMinutes ?? estimateDuration(
                count: workoutExercises.count,
                isRehab: context.isRehabDay
            )
            return GeneratedWorkout(
                exercises: workoutExercises,
                rationale: rationale,
                estimatedDurationMinutes: duration
            )
        } catch {
            print("[AIWorkoutService] Edge Function failed for '\(context.split)': \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Edge Function call

    private static func callEdgeFunction(context: WorkoutContext) async throws -> WorkoutResponse {
        let functionName = context.isRehabDay ? "generateRehabWorkout" : "generateWorkout"
        guard let url = URL(string: "https://lesgyzngwjihqtpzlvla.supabase.co/functions/v1/\(functionName)") else {
            throw URLError(.badURL)
        }

        let token = try await AuthService.shared.getAccessToken()

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 25

        var body: [String: Any] = [
            "split":                  context.split,
            "goal":                   context.goal,
            "experienceLevel":        context.experienceLevel,
            "weekNumber":             context.weekNumber,
            "lengthWeeks":            context.lengthWeeks,
            "rehabPhase":             context.rehabPhase,
            "recentExercises":        context.recentExercises,
            "count":                  context.exerciseCount,
            "catalogExerciseNames":   context.catalogExerciseNames,
        ]

        // Injuries
        let injuryPayload: [[String: Any]] = context.injuries.map { inj in
            var d: [String: Any] = [
                "name":       inj.name,
                "bodyRegion": inj.bodyRegion,
                "severity":   inj.severity,
                "rehabPhase": inj.rehabPhase,
            ]
            if let ps = inj.painScore { d["painScore"] = ps }
            if let cid = inj.catalogId { d["catalogId"] = cid }
            d["restrictions"] = inj.restrictions
            return d
        }
        body["injuries"] = injuryPayload

        // Equipment
        if !context.availableEquipment.isEmpty {
            body["availableEquipment"] = context.availableEquipment
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let body = String(data: data.prefix(300), encoding: .utf8) ?? "?"
            throw URLError(.badServerResponse, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode): \(body)"])
        }

        do {
            return try JSONDecoder().decode(WorkoutResponse.self, from: data)
        } catch {
            print("[AIWorkoutService] Decode error: \(error)")
            print("[AIWorkoutService] Raw response: \(String(data: data.prefix(500), encoding: .utf8) ?? "?")")
            throw error
        }
    }

    // MARK: - AI → Exercise mapping

    /// Maps AI exercise names to DB Exercise objects.
    /// Priority: exact name match → fuzzy (contains) match → synthetic Exercise.
    /// Synthetic exercises are created when the AI names a movement not in the DB —
    /// they carry AI metadata but have no contraindication rows, so the safety
    /// filter treats them as safe-by-default.
    private static func mapToWorkoutExercises(
        aiExercises: [AIExercise],
        dbExercises: [Exercise],
        context: WorkoutContext
    ) -> [WorkoutExercise] {
        // Build lookup by lowercased name for O(1) exact match
        var exactIndex: [String: Exercise] = [:]
        for ex in dbExercises {
            exactIndex[ex.name.lowercased()] = ex
        }

        return aiExercises.enumerated().compactMap { index, ai in
            let exercise = resolveExercise(ai: ai, exactIndex: exactIndex, dbExercises: dbExercises)
            let restSecs = ai.restSeconds ?? defaultRest(isCompound: ai.isCompound ?? false, isRehab: context.isRehabDay)

            return WorkoutExercise(
                exercise: exercise,
                sets: ai.sets,
                reps: ai.reps,
                restSeconds: restSecs,
                notes: ai.clinicalNote.flatMap { $0.isEmpty ? nil : $0 },
                order: index,
                targetRPE: ai.rpe,
                tempo: ai.tempo
            )
        }
    }

    private static func resolveExercise(
        ai: AIExercise,
        exactIndex: [String: Exercise],
        dbExercises: [Exercise]
    ) -> Exercise {
        let lowerName = ai.name.lowercased()

        // 1. Exact match
        if let match = exactIndex[lowerName] { return match }

        // 2. Fuzzy: DB name contains AI name or vice-versa
        if let fuzzy = dbExercises.first(where: {
            let n = $0.name.lowercased()
            return n.contains(lowerName) || lowerName.contains(n)
        }) { return fuzzy }

        // 3. Key-word match: first word of AI name in DB name
        let firstWord = lowerName.components(separatedBy: " ").first ?? lowerName
        if firstWord.count > 3,
           let keyword = dbExercises.first(where: {
               $0.name.lowercased().contains(firstWord)
                   && $0.movementPattern == ai.movementPattern
           }) { return keyword }

        // 4. Synthetic fallback — create an Exercise from AI metadata
        return makeSyntheticExercise(from: ai)
    }

    private static func makeSyntheticExercise(from ai: AIExercise) -> Exercise {
        let pattern = ai.movementPattern.lowercased()
        let isRehab = ai.isTherapeutic ?? (pattern == "rehab" || pattern == "isometric_stability" || pattern == "mobility")
        let isPrehab = !isRehab && (pattern == "mobility")
        let isCompound = ai.isCompound ?? ["squat","hinge","push","pull","lunge","carry"].contains(pattern)

        var tags: [String] = []
        if isCompound { tags.append("compound") } else { tags.append("isolation") }

        let category: String
        switch pattern {
        case "push", "pull":                           category = "Upper Body"
        case "squat", "hinge", "lunge","gait_locomotion": category = "Lower Body"
        case "rotation","anti_rotation","isometric_stability","carry": category = "Core"
        case "mobility", "rehab":                     category = "Rehab"
        default:                                       category = "General"
        }

        return Exercise(
            id: UUID(),
            name: ai.name,
            category: category,
            movementPattern: pattern,
            movementTags: tags,
            primaryMuscles: [ai.primaryMuscle],
            secondaryMuscles: [],
            equipment: [ai.equipment],
            difficulty: "Intermediate",
            unilateral: false,
            impactLevel: isCompound ? "Moderate" : "Low",
            spinalLoad: "Low",
            contraindications: [],
            injuryTags: [],
            videoURL: "",
            isRehab: isRehab,
            isPrehab: isPrehab,
            injuryPreventionFocus: nil,
            linkedInjuryIds: nil,
            clinicalNotes: ai.clinicalNote,
            cervicalLoad: 0,
            lumbarLoad: 0,
            axialCompression: 0,
            stabilityDemand: 1,
            impactLoad: 0,
            shoulderLoad: 0,
            balanceComplexity: 0
        )
    }

    // MARK: - Helpers

    private static func defaultRest(isCompound: Bool, isRehab: Bool) -> Int {
        if isRehab { return 45 }
        return isCompound ? 120 : 60
    }

    private static func estimateDuration(count: Int, isRehab: Bool) -> Int {
        // avg ~8 min per strength exercise (sets + rest), ~5 min per rehab
        return count * (isRehab ? 5 : 8)
    }
}

// MARK: - Context builders

extension AIWorkoutService {

    /// Builds a WorkoutContext from ProgramBuilderViewModel data for a given workout day.
    /// `splitPool` is the pre-filtered DB exercise pool for this split — names are sent
    /// to the Edge Function so the AI selects from real catalog entries, not invented names.
    static func buildContext(
        split: String,
        goal: TrainingGoal,
        experienceLevel: ExperienceLevel,
        weekNumber: Int,
        lengthWeeks: Int,
        activeInjuries: [Injury],
        rehabPhase: RehabPhase,
        recentExerciseNames: [String],
        exerciseCount: Int,
        isRehabDay: Bool,
        splitPool: [Exercise]
    ) -> WorkoutContext {
        let injuryContexts = activeInjuries.map { inj in
            InjuryContext(
                name: inj.name.isEmpty ? inj.bodyPart.displayName : inj.name,
                bodyRegion: inj.bodyPart.rawValue,
                severity: inj.severity.rawValue,
                rehabPhase: rehabPhase.serverValue,   // "return_to_function" etc., as the protocol table and prompts expect
                painScore: inj.painScore,
                catalogId: inj.catalogId,   // nil-safe — Edge Function skips protocol lookup if nil
                restrictions: InjuryContraindicationGuard.restrictionTokens(for: inj).sorted()
            )
        }

        let equipmentStrings: [String] = Equipment.allCases.map(\.rawValue)

        // Send up to 150 exercise names from the split-filtered DB pool.
        // Capped to keep prompt size reasonable — the split filter already
        // narrows a 1,000-exercise catalog to ~50–200 relevant movements.
        let catalogNames = Array(
            splitPool
                .filter { !$0.isRehab && !$0.isPrehab || isRehabDay }
                .map(\.name)
                .prefix(150)
        )

        return WorkoutContext(
            split: split,
            goal: goal.rawValue,
            experienceLevel: experienceLevel.rawValue,
            weekNumber: weekNumber,
            lengthWeeks: lengthWeeks,
            injuries: injuryContexts,
            availableEquipment: equipmentStrings,
            recentExercises: recentExerciseNames,
            exerciseCount: exerciseCount,
            isRehabDay: isRehabDay,
            rehabPhase: rehabPhase.serverValue,   // "return_to_function" etc., as the protocol table and prompts expect
            catalogExerciseNames: catalogNames
        )
    }
}
