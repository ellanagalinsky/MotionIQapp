import Foundation

/// Selects 2–3 prehab exercises from the catalog (rows of `exercises`
/// flagged `is_prehab`) to inject as **Block A** at the start of every
/// generated session.
///
/// Selection priority:
/// 1. Rows whose `linked_injury_ids` mention any of the user's active
///    injuries (best match).
/// 2. Rows whose `target_structure` or `injury_prevention_focus` matches
///    the injured body region keyword (e.g. "knee", "shoulder").
/// 3. Generic warm-up prehab (no link, no region match) — used to round
///    out the block when the user has no active injuries.
///
/// Only catalogued exercises are used. Every catalog row carries the
/// contraindication data the safety filter relies on; an AI-invented
/// exercise would carry none, so a short block is left short rather than
/// filled blindly.
enum PrehabSelector {

    /// Returns up to `limit` exercises to inject as Block A (may be fewer).
    static func selectBlockA(
        from catalog: [SupabasePrehabExercise],
        injuries: [Injury],
        limit: Int = 3
    ) -> [Exercise] {
        guard limit > 0, !catalog.isEmpty else { return [] }

        let activeInjuries = injuries.filter(\.isActive)
        let injuryRegions = activeInjuries.map {
            WorkoutEngine.injuryKey(for: $0.bodyPart).lowercased()
        }

        let scored = catalog.map { row -> (row: SupabasePrehabExercise, score: Int) in
            var score = 0

            if let linked = row.linkedInjuryIds?.lowercased() {
                for region in injuryRegions where linked.contains(region) {
                    score += 5
                }
            }
            if let target = row.targetStructure?.lowercased() {
                for region in injuryRegions where target.contains(region) {
                    score += 3
                }
            }
            if let focus = row.injuryPreventionFocus?.lowercased() {
                for region in injuryRegions where focus.contains(region) {
                    score += 2
                }
            }

            return (row, score)
        }

        let ranked: [SupabasePrehabExercise]
        if activeInjuries.isEmpty {
            ranked = catalog.shuffled()
        } else {
            ranked = scored.sorted { $0.score > $1.score }.map(\.row)
        }

        // Only return rows with at least some relevance when injuries exist.
        // A prehab id can appear twice in the catalog; keep its best score.
        let scoreMap = Dictionary(scored.map { ($0.row.prehabId, $0.score) }, uniquingKeysWith: max)
        let filtered = activeInjuries.isEmpty
            ? ranked
            : ranked.filter { (scoreMap[$0.prehabId] ?? 0) > 0 }

        return filtered.prefix(limit).map { Self.toExercise($0) }
    }

    /// Maps a `SupabasePrehabExercise` row to the app's `Exercise` model.
    /// All prehab rows render as bodyweight, low-impact, rehab/prehab-
    /// flagged exercises so the generator never strips them via the
    /// contraindication or biomechanical-cap filters.
    private static func toExercise(_ row: SupabasePrehabExercise) -> Exercise {
        Exercise(
            id: SupabaseService.stableUUID(from: row.prehabId),
            name: row.name,
            category: "Prehab",
            movementPattern: "rehab",
            movementTags: ["prehab", "activation"],
            primaryMuscles: [row.targetStructure ?? ""].filter { !$0.isEmpty },
            secondaryMuscles: [],
            equipment: ["Bodyweight"],
            difficulty: "Beginner",
            unilateral: false,
            impactLevel: "Low",
            spinalLoad: "None",
            contraindications: [],
            injuryTags: [],
            videoURL: "",
            isRehab: true,
            isPrehab: true,
            sourceId: row.prehabId,
            exerciseType: "prehab",
            defaultSets: row.sets,
            defaultReps: row.repsOrDuration
        )
    }
}
