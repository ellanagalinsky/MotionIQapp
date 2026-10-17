//
//  AIService.swift
//  MotionIQ
//
//  Created by Ellana Galinsky on 5/26/26.
//

import Foundation

/// The app's door to the OpenAI-backed edge functions. Every call carries
/// the signed-in person's token; the functions refuse anything else, so
/// guests (who have no token) fall back to the on-device generators.
class AIService {

    static let shared = AIService()

    func buildInjuryContext(
        injuries: [Injury]
    ) -> [String: Any] {
        [
            "injuries": injuries.map { injury in
                [
                    "bodyPart": injury.bodyPart.rawValue,
                    "severity": injury.severity.rawValue,
                    "isActive": injury.isActive
                ]
            }
        ]
    }

    /// Calls the `analyzeMovement` Supabase Edge Function. The function
    /// proxies the OpenAI call so the API key stays out of the client, and
    /// caches the answer server-side under a hash of the prompt. Returns the
    /// raw text response.
    func analyzeMovement(
        prompt: String
    ) async throws -> String {
        guard AIFeatures.enabled else { throw AIFeatures.DisabledError() }

        let token = try await AuthService.shared.getAccessToken()

        guard let url = URL(
            string: "https://lesgyzngwjihqtpzlvla.supabase.co/functions/v1/analyzeMovement"
        ) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["prompt": prompt])

        let (data, _) = try await URLSession.shared.data(for: request)
        return String(data: data, encoding: .utf8) ?? "No response"
    }

    // MARK: - Generated Strength Exercises

    /// Shape returned by the `generateStrengthExercises` Edge Function.
    struct GeneratedStrengthResponse: Decodable {
        let exercises: [GeneratedStrengthExercise]
        let rationale: String?

        struct GeneratedStrengthExercise: Decodable {
            let name: String
            let primaryMuscle: String
            let movementPattern: String
            let equipment: String
            let defaultSets: Int
            let defaultRepsOrDuration: String
            let clinicalNotes: String
            let isCompound: Bool
        }
    }

    /// Calls the `generateStrengthExercises` Edge Function to fill gaps
    /// when the Supabase exercise catalog doesn't have enough strength
    /// movements for a given split.
    func generateStrengthExercises(
        splitFocus: String,
        goal: String,
        experienceLevel: String,
        existingExercises: [String],
        excludedMuscles: [String],
        count: Int = 3
    ) async throws -> GeneratedStrengthResponse {
        guard AIFeatures.enabled else { throw AIFeatures.DisabledError() }

        let token = try await AuthService.shared.getAccessToken()

        guard let url = URL(
            string: "https://lesgyzngwjihqtpzlvla.supabase.co/functions/v1/generateStrengthExercises"
        ) else { throw URLError(.badURL) }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let body: [String: Any] = [
            "splitFocus":        splitFocus,
            "goal":              goal,
            "experienceLevel":   experienceLevel,
            "existingExercises": existingExercises,
            "excludedMuscles":   excludedMuscles,
            "count":             count
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(GeneratedStrengthResponse.self, from: data)
    }
}
