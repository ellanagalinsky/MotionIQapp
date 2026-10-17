import Foundation

/// Tops up the Supabase exercise pool with AI-generated strength
/// movements when the catalog can't fill a session's split. Mirrors
/// `PrehabSelector`'s structure: database-first, AI when short.
///
/// Called by `ProgramBuilderViewModel.buildProgram` after the per-day
/// classifier/filter has produced the final candidate pool but before
/// the generator runs. If the pool has < `minimumPoolSize` strength
/// exercises, the augmenter calls the `generateStrengthExercises` Edge
/// Function and appends the AI-suggested movements as in-memory
/// `Exercise` instances.
enum StrengthAugmenter {

    /// Minimum strength pool size before the augmenter fires. Below
    /// this, the generator may produce a short or padded session.
    private static let minimumPoolSize = 8

    /// Returns the original pool, optionally extended with AI-generated
    /// strength exercises. Non-throwing — if the Edge Function fails or
    /// the user is offline, returns the input unchanged so the day
    /// still produces a (smaller) workout.
    ///
    /// - Parameters:
    ///   - pool: The Supabase exercise pool for this split (already
    ///           filtered/classified — caller is responsible for safety).
    ///   - splitFocus: Which split this day targets (lowerBody, push, …).
    ///   - goal: Training goal (rehabStrength, strength, hypertrophy, …).
    ///   - experienceLevel: User's experience tier for prescription.
    ///   - injuredRegions: Region keywords to forbid (used by AI to
    ///                     avoid loading injured areas).
    static func augmentIfShort(
        pool: [Exercise],
        splitFocus: SplitFocus,
        goal: TrainingGoal,
        experienceLevel: ExperienceLevel,
        injuredRegions: [String]
    ) async -> [Exercise] {
        guard pool.count < minimumPoolSize, AIFeatures.enabled else { return pool }

        let needed = minimumPoolSize - pool.count
        let existing = pool.map(\.name)

        do {
            let response = try await AIService.shared.generateStrengthExercises(
                splitFocus: splitFocus.aiToken,
                goal: goal.aiToken,
                experienceLevel: experienceLevel.aiToken,
                existingExercises: existing,
                excludedMuscles: injuredRegions,
                count: needed
            )
            let generated = response.exercises.map { Self.toExercise($0) }
            print("[StrengthAugmenter] Added \(generated.count) AI exercises for split=\(splitFocus.aiToken) (pool was \(pool.count))")
            return pool + generated
        } catch {
            print("[StrengthAugmenter] AI augmentation failed — keeping pool of \(pool.count). Reason: \(error.localizedDescription)")
            return pool
        }
    }

    /// Maps an AI-generated strength response row to the app's
    /// `Exercise` model. Sets `impactLevel` and `spinalLoad` heuristically
    /// from `isCompound` so the generator treats the exercise as a real
    /// strength movement (not stripped by `qualifiesAsStrength`).
    private static func toExercise(
        _ row: AIService.GeneratedStrengthResponse.GeneratedStrengthExercise
    ) -> Exercise {
        let pattern = row.movementPattern.lowercased()
        let compoundPatterns: Set<String> = [
            "squat", "hinge", "lunge", "push", "pull", "carry", "gait_locomotion"
        ]
        let tags: [String] = compoundPatterns.contains(pattern) || row.isCompound
            ? ["compound"]
            : ["isolation"]

        return Exercise(
            name: row.name,
            category: "Strength",
            movementPattern: pattern,
            movementTags: tags,
            primaryMuscles: [row.primaryMuscle],
            secondaryMuscles: [],
            equipment: [row.equipment],
            difficulty: "Intermediate",
            unilateral: false,
            impactLevel: row.isCompound ? "Moderate" : "Low",
            spinalLoad: row.isCompound ? "Moderate" : "Low",
            contraindications: [],
            injuryTags: [],
            videoURL: "",
            isRehab: false,
            isPrehab: false
        )
    }
}

// MARK: - Token Helpers

private extension SplitFocus {
    var aiToken: String {
        switch self {
        case .upperBody:     "upperBody"
        case .lowerBody:     "lowerBody"
        case .push:          "push"
        case .pull:          "pull"
        case .general:       "general"
        case .rehab:         "rehab"
        case .mobility:      "mobility"
        case .rehabFullBody: "rehabFullBody"
        }
    }
}

private extension TrainingGoal {
    var aiToken: String {
        switch self {
        case .strength:      "strength"
        case .hypertrophy:   "hypertrophy"
        case .rehab:         "rehab"
        case .conditioning:  "conditioning"
        case .rehabStrength: "rehabStrength"
        }
    }
}

private extension ExperienceLevel {
    var aiToken: String {
        switch self {
        case .beginner:     "beginner"
        case .intermediate: "intermediate"
        case .advanced:     "advanced"
        case .elite:        "elite"
        }
    }
}
