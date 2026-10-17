import CryptoKit
import Foundation

/// Layer 2 of the injury-contraindication stack. Calls the
/// `enrichContraindications` Supabase Edge Function (OpenAI proxy) to
/// add nuance to the deterministic Supabase rules — modifications,
/// acute-only avoidance, rehab phase classification.
///
/// Caches every response in `ai_contraindication_cache` (Supabase) keyed
/// by SHA-256(injury_id + experience_level + exercise-list hash) so
/// repeated calls don't burn tokens.
///
/// **Architectural principle**: Supabase severity always wins. OpenAI
/// can layer additional "modify" / "avoid_acute" guidance but cannot
/// override a Supabase severity=3 hard block.
struct ContraindicationIntelligenceService {

    // MARK: - Response Shape

    struct EnrichmentResponse: Codable {
        let classifications: [ExerciseClassification]
        let rehabPhase: String          // "acute" | "subacute" | ...
        let safeMovementPatterns: [String]
        let priorityRehabExercises: [String]
        let progressionMilestones: [String]

        struct ExerciseClassification: Codable {
            let exerciseName: String
            /// "safe" | "modify" | "avoid_acute" | "contraindicated"
            let classification: String
            /// Present when classification == "modify"
            let modificationInstruction: String?
        }
    }

    // MARK: - Dependencies

    private let ai: AIService
    private let supabase: SupabaseService.Type
    private let cacheTTL: TimeInterval = 60 * 60 * 24 * 7  // 7 days

    init(
        ai: AIService = AIService.shared,
        supabase: SupabaseService.Type = SupabaseService.self
    ) {
        self.ai = ai
        self.supabase = supabase
    }

    // MARK: - Public

    /// Fetches an enrichment classification for the given injury + safe
    /// exercise pool. Uses the cache if a fresh entry exists.
    func enrichContraindications(
        injuryID: String,
        injuryName: String,
        severity: Severity,
        bodyRegion: String,
        experienceLevel: ExperienceLevel,
        exercises: [Exercise]
    ) async throws -> EnrichmentResponse {
        // Off means off: no cache lookup, no network, the rule-based
        // contraindication tables decide on their own.
        guard AIFeatures.enabled else { throw AIFeatures.DisabledError() }

        let prompt = buildPrompt(
            injuryName: injuryName,
            severity: severity,
            bodyRegion: bodyRegion,
            experienceLevel: experienceLevel,
            exercises: exercises
        )
        let key = cacheKey(for: prompt)

        // Check cache first. The analyzeMovement function files every answer
        // under a hash of the exact prompt, so a hit always matches.
        if let cached = try? await supabase.fetchAICache(promptHash: key),
           let response = try? JSONDecoder().decode(
               EnrichmentResponse.self,
               from: cached.response.raw
           ) {
            return response
        }

        // Cache miss — the Edge Function answers and stores the result itself
        let raw = try await ai.analyzeMovement(prompt: prompt)
        return try decode(raw)
    }

    // MARK: - Merge with Supabase Rules (Layer 1 + Layer 2)

    /// Combines AI classifications with the deterministic Supabase
    /// contraindication rows. Supabase hard blocks always win.
    /// Output is a per-exercise advisory the workout generator can use.
    func mergedAdvisory(
        exercises: [Exercise],
        supabaseContraindications: [String: [ContraindicationRow]],
        aiResponse: EnrichmentResponse,
        injuredRegionKeys: Set<String>
    ) -> [UUID: ExerciseAdvisory] {
        var advisories: [UUID: ExerciseAdvisory] = [:]
        // The model may list an exercise twice; keep its first answer
        let aiByName = Dictionary(
            aiResponse.classifications.map { ($0.exerciseName.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        for exercise in exercises {
            // Layer 1: Supabase severity
            let rows = supabaseContraindications[exercise.id.uuidString.lowercased()] ?? []
            let supabaseHardBlock = rows.contains { row in
                guard let sev = row.minSeverity?.lowercased() else { return false }
                let matchesRegion = injuredRegionKeys.contains(row.injuryId.lowercased())
                return sev == "severe" && matchesRegion
            }

            if supabaseHardBlock {
                advisories[exercise.id] = ExerciseAdvisory(
                    classification: .hardBlocked,
                    modification: nil,
                    source: .supabase
                )
                continue
            }

            // Layer 2: AI classification
            if let ai = aiByName[exercise.name.lowercased()] {
                advisories[exercise.id] = ExerciseAdvisory(
                    classification: AdvisoryClass(rawValue: ai.classification) ?? .safe,
                    modification: ai.modificationInstruction,
                    source: .openAI
                )
            } else {
                advisories[exercise.id] = ExerciseAdvisory(
                    classification: .safe,
                    modification: nil,
                    source: .none
                )
            }
        }
        return advisories
    }

    // MARK: - Prompt

    private func buildPrompt(
        injuryName: String,
        severity: Severity,
        bodyRegion: String,
        experienceLevel: ExperienceLevel,
        exercises: [Exercise]
    ) -> String {
        // Sorted so the same pool always produces the same prompt (and cache key)
        let exerciseList = exercises.sorted { $0.name < $1.name }.map {
            "{\"name\":\"\($0.name)\",\"pattern\":\"\($0.movementPattern)\"}"
        }.joined(separator: ", ")

        return """
        You are a licensed physical therapist and strength & conditioning specialist.
        Given injury: \(injuryName) (\(severity.rawValue)) affecting \(bodyRegion).
        Experience level: \(experienceLevel.rawValue).

        For each exercise in the list, classify as:
          "safe" — no restriction
          "modify" — safe with modification (provide the modification instruction)
          "avoid_acute" — avoid during acute phase only (0–4 weeks)
          "contraindicated" — never appropriate for this injury

        Also provide:
          rehabPhase: "acute" | "subacute" | "return_to_function" | "return_to_sport"
          safeMovementPatterns: list of movement patterns that ARE safe
          priorityRehabExercises: 3–5 exercise names from the list that should be prioritized
          progressionMilestones: ordered milestones before advancing phases

        Exercises: [\(exerciseList)]

        Return STRICT JSON only, no markdown fences.
        """
    }

    private func decode(_ raw: String) throws -> EnrichmentResponse {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("```") {
            if let first = trimmed.firstIndex(of: "\n") {
                trimmed = String(trimmed[trimmed.index(after: first)...])
            }
            if let end = trimmed.range(of: "```", options: .backwards) {
                trimmed = String(trimmed[..<end.lowerBound])
            }
            trimmed = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let data = trimmed.data(using: .utf8) else {
            throw NSError(domain: "ContraindicationIntelligence", code: -1)
        }
        return try JSONDecoder().decode(EnrichmentResponse.self, from: data)
    }

    // MARK: - Cache Key

    /// SHA-256 of the prompt text: the same key the edge function stores the
    /// answer under, so the app can look it up before asking again.
    private func cacheKey(for prompt: String) -> String {
        let digest = SHA256.hash(data: Data(prompt.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Advisory Output

enum AdvisoryClass: String, Codable {
    case safe
    case modify
    case avoidAcute        = "avoid_acute"
    case contraindicated
    case hardBlocked       // Layer 1 (Supabase severity=3) only
}

struct ExerciseAdvisory {
    enum Source { case supabase, openAI, none }

    let classification: AdvisoryClass
    /// Concrete modification instruction when classification == .modify
    let modification: String?
    /// Which layer produced this advisory
    let source: Source

    var shouldExclude: Bool {
        classification == .hardBlocked || classification == .contraindicated
    }
}
