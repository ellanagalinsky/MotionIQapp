import Foundation

/// Direct Supabase REST API client.
///
/// Fetches data from the Supabase PostgREST endpoints using
/// the project's anon key for authorization.
///
/// The actual DB schema uses:
///   - `exercises` table: exercise_id (string "EX0001"), primary_muscle (singular), equipment (singular), stability_score, joint_load_score
///   - `contraindications` table: ci_id, exercise_id, injury_id, severity (int), clinical_reasoning
///   - `Injuries` table (capital I): injury_id, injury_name, side, body_region, restricted_movements, load_tolerance, stability_tolerance
///   - `modifications` table: mod_id, modification_name, base_exercise_id, injury_id, description, side, load_change, stability_change, applicable_movements
///
/// Lightweight DTOs decode the raw JSON, then map into the app's domain models.
enum SupabaseService {

    // MARK: - Configuration

    struct Config {
        let projectURL: String
        let apiKey: String

        var restBase: String { "\(projectURL)/rest/v1" }
    }

    static var config = Config(
        projectURL: "https://lesgyzngwjihqtpzlvla.supabase.co",
        apiKey: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imxlc2d5em5nd2ppaHF0cHpsdmxhIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzY2NTgzMzYsImV4cCI6MjA5MjIzNDMzNn0.Hw14g3DSIn_R97A5QJWeTXVduMuFiWjzS74pVfxgL2M"
    )

    // MARK: - Errors

    enum ServiceError: LocalizedError {
        case badURL
        case httpError(statusCode: Int, body: String)
        case emptyResponse
        case decodingFailed(Error)

        var errorDescription: String? {
            switch self {
            case .badURL:
                return "Invalid Supabase URL"
            case .httpError(let code, let body):
                return "Supabase returned HTTP \(code): \(body)"
            case .emptyResponse:
                return "Supabase returned empty data"
            case .decodingFailed(let error):
                return "Failed to decode Supabase response: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Public API

    /// Fetches all exercises from the `exercises` table, mapping to `[Exercise]`.
    static func fetchExercises() async throws -> [Exercise] {
        let rows: [SupabaseExercise] = try await get(
            table: DBTables.exercises,
            query: "select=*&order=name.asc"
        )
        print("[Supabase] Fetched \(rows.count) exercise rows")
        return rows.map { $0.toExercise() }
    }

    /// Fetches all contraindications from the `contraindications` table.
    static func fetchContraindications() async throws -> [ContraindicationRow] {
        let rows: [SupabaseContraindication] = try await get(
            table: DBTables.contraindications,
            query: "select=*"
        )
        print("[Supabase] Fetched \(rows.count) contraindication rows")
        return rows.map { $0.toContraindicationRow() }
    }

    /// Fetches all injury profiles from the `Injuries` table (capital I).
    static func fetchInjuries() async throws -> [SupabaseInjury] {
        let rows: [SupabaseInjury] = try await get(
            table: DBTables.injuries,
            query: "select=*"
        )
        print("[Supabase] Fetched \(rows.count) injury rows")
        return rows
    }

    /// Fetches clinical contraindication rules from the `clinical_contraindications` table.
    /// Each row maps a body region to a single contraindicated muscle group.
    /// Returns empty if the table doesn't exist yet.
    static func fetchClinicalContraindications() async throws -> [SupabaseClinicalContra] {
        let rows: [SupabaseClinicalContra] = try await get(
            table: DBTables.clinicalContraindications,
            query: "select=*"
        )
        print("[Supabase] Fetched \(rows.count) clinical contraindication rows")
        return rows
    }

    /// Fetches all modifications from the `modifications` table.
    static func fetchModifications() async throws -> [SupabaseModification] {
        let rows: [SupabaseModification] = try await get(
            table: DBTables.modifications,
            query: "select=*"
        )
        print("[Supabase] Fetched \(rows.count) modification rows")
        return rows
    }

    // MARK: - Utilities

    /// Generates a deterministic UUID from a Supabase ID string (e.g. "EX0001").
    /// Used to create stable UUIDs that match between exercises and contraindications.
    static func stableUUID(from id: String) -> UUID {
        // Convert the ID string to hex bytes for UUID construction
        let data = id.data(using: .utf8) ?? Data()
        var bytes = [UInt8](repeating: 0, count: 16)
        for (i, byte) in data.prefix(16).enumerated() {
            bytes[i] = byte
        }
        // Set version 4 and variant bits for RFC 4122 compliance
        bytes[6] = (bytes[6] & 0x0F) | 0x40  // version 4
        bytes[8] = (bytes[8] & 0x3F) | 0x80  // variant 1
        let hex = bytes.map { String(format: "%02x", $0) }.joined()
        let formatted = "\(hex.prefix(8))-\(hex.dropFirst(8).prefix(4))-\(hex.dropFirst(12).prefix(4))-\(hex.dropFirst(16).prefix(4))-\(hex.dropFirst(20).prefix(12))"
        return UUID(uuidString: formatted) ?? UUID()
    }

    // MARK: - Generic GET

    private static func get<T: Decodable>(table: String, query: String) async throws -> [T] {
        guard let url = URL(string: "\(config.restBase)/\(table)?\(query)") else {
            throw ServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw ServiceError.httpError(statusCode: -1, body: "No HTTP response")
        }

        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "No body"
            throw ServiceError.httpError(statusCode: http.statusCode, body: body)
        }

        guard !data.isEmpty else {
            throw ServiceError.emptyResponse
        }

        do {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode([T].self, from: data)
        } catch {
            // Log raw response for debugging
            if let raw = String(data: data, encoding: .utf8) {
                print("[Supabase] Decode error for \(table). First 500 chars: \(String(raw.prefix(500)))")
            }
            throw ServiceError.decodingFailed(error)
        }
    }
}

// MARK: - Supabase DTOs

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseExercise — `exercises` table (1,000 rows)
// ═══════════════════════════════════════════════════════════════════════════
//
// The core exercise catalog. Every exercise has biomechanical scoring that
// feeds into the injury-safety filter and workout generator.
//
// Key relationships:
//   - exercise_id is referenced by contraindications.exercise_id (179 exercises have CIs)
//   - exercise_id is referenced by modifications.base_exercise_id (500 exercises have mods)
//
// Scoring fields (drive safety filtering):
//   - stability_score (1–3): 1=stable machine, 3=unstable free movement.
//     Compared against Injuries.stability_tolerance to gate unsafe exercises.
//   - joint_load_score (1–3): 1=low joint stress, 3=high axial/shear load.
//     Compared against Injuries.load_tolerance for the same gating.
//
// Movement field (drives injury restriction matching):
//   - movement_pattern: matched against Injuries.restricted_movements pipe-tokens.
//     If a user's injury restricts "squat", all exercises with movement_pattern="squat"
//     are deprioritized or removed depending on contraindication severity.
//
// Example row:
//   {"exercise_id":"EX0001","name":"Back Squat","primary_muscle":"quadriceps",
//    "movement_pattern":"squat","equipment":"barbell","stability_score":2,
//    "joint_load_score":3,"unilateral":false}
// ═══════════════════════════════════════════════════════════════════════════
struct SupabaseExercise: Decodable {

    // DB column: exercise_id  — PK, format "EX0001".."EX1000"
    // Converted to a deterministic UUID via stableUUID() for in-app lookups.
    let exerciseId: String

    // DB column: name  — human-readable, e.g. "Back Squat"
    let name: String

    // DB column: primary_muscle  — singular muscle string, e.g. "quadriceps"
    // 26 distinct values. Drives muscle-group filtering in ExerciseFilterService.
    let primaryMuscle: String?

    // DB column: movement_pattern  — 10 values: squat, hinge, push, pull, lunge,
    // rotation, anti-rotation, carry, gait_locomotion, isometric_stability.
    // Matched against Injuries.restricted_movements for injury filtering.
    let movementPattern: String?

    // DB column: equipment  — 19 values: barbell, dumbbell, bodyweight, cable_machine, etc.
    // Used to filter exercises by the user's available equipment.
    let equipment: String?

    // DB column: stability_score  — 1 (stable) to 3 (unstable).
    // Drives scoring: compared against injury stability_tolerance.
    // Exercises with stability_score > tolerance are penalized or removed.
    let stabilityScore: Int?

    // DB column: joint_load_score  — 1 (low) to 3 (high).
    // Drives scoring: compared against injury load_tolerance.
    // Exercises with joint_load_score > tolerance are penalized or removed.
    let jointLoadScore: Int?

    // DB column: unilateral  — true if single-limb exercise.
    // Used to determine side-specific exercise selection (left vs. right injury).
    let unilateral: Bool?

    enum CodingKeys: String, CodingKey {
        case exerciseId = "exercise_id"
        case name
        case primaryMuscle = "primary_muscle"
        case movementPattern = "movement_pattern"
        case equipment
        case stabilityScore = "stability_score"
        case jointLoadScore = "joint_load_score"
        case unilateral
    }

    /// Converts to the app's `Exercise` model, deriving fields not stored in the DB
    /// (category, difficulty, impact level, spinal load, rehab/prehab flags).
    func toExercise() -> Exercise {
        let muscle = primaryMuscle ?? ""
        let pattern = movementPattern ?? ""
        let equip = equipment ?? "Bodyweight"

        let category = deriveCategory(from: pattern)

        // Map DB scores → app-level impact/spinal strings
        let stability = stabilityScore ?? 1
        let jointLoad = jointLoadScore ?? 1
        let impact = jointLoad >= 3 ? "High" : (jointLoad == 2 ? "Moderate" : "Low")
        let spinal = stability >= 3 ? "High" : (stability == 2 ? "Moderate" : "Low")

        // Combined score determines difficulty tier
        let totalScore = stability + jointLoad
        let difficulty = totalScore >= 5 ? "Advanced" : (totalScore >= 3 ? "Intermediate" : "Beginner")

        var tags: [String] = []
        let lowerPattern = pattern.lowercased()
        if ["squat", "hinge", "push", "pull", "lunge", "carry", "gait_locomotion"].contains(lowerPattern) {
            tags.append("compound")
        }
        if ["rotation", "anti-rotation", "anti_rotation", "isometric_stability"].contains(lowerPattern) {
            tags.append("isolation")
        }
        if lowerPattern == "mobility" || lowerPattern == "rehab" {
            tags.append("isolation")
        }

        let lowerName = name.lowercased()
        let isRehab = lowerPattern == "rehab" || lowerName.contains("rehab")
        let isPrehab = lowerName.contains("prehab") || lowerName.contains("activation")
            || lowerName.contains("isometric") || lowerName.contains("eccentric")

        return Exercise(
            id: SupabaseService.stableUUID(from: exerciseId),
            name: name,
            category: category,
            movementPattern: pattern.lowercased(),
            movementTags: tags,
            primaryMuscles: muscle.isEmpty ? [] : [muscle],
            secondaryMuscles: [],
            equipment: [equip],
            difficulty: difficulty,
            unilateral: unilateral ?? false,
            impactLevel: impact,
            spinalLoad: spinal,
            contraindications: [],
            injuryTags: [],
            videoURL: "",
            isRehab: isRehab,
            isPrehab: isPrehab
        )
    }

    private func deriveCategory(from pattern: String) -> String {
        switch pattern.lowercased() {
        case "push", "pull": return "Upper Body"
        case "squat", "lunge", "hinge", "gait_locomotion": return "Lower Body"
        case "core", "rotation", "anti-rotation", "anti_rotation": return "Core"
        case "isometric_stability", "carry", "loaded_carry": return "Core"
        case "mobility": return "Mobility"
        case "rehab": return "Rehab"
        default: return "General"
        }
    }
}

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseContraindication — `contraindications` table (6,188 rows)
// ═══════════════════════════════════════════════════════════════════════════
//
// The primary safety gate. Links exercises to injuries with a severity level.
// ExerciseFilterService checks this table to remove or deprioritize exercises:
//   - severity >= 2 → exercise REMOVED, substitution attempted via modifications
//   - severity == 1 → exercise DEPRIORITIZED (score penalty of -3)
//
// Key relationships:
//   - exercise_id → exercises.exercise_id (179 of 1,000 exercises referenced)
//   - injury_id → Injuries.injury_id (10 of 255 injuries referenced)
//
// Matching logic (in ExerciseFilterService):
//   For each exercise, look up contraindicationsByExercise[exercise.id].
//   For each row, check if row.injuryId matches any of the user's selected injuries.
//   If match found, apply severity-based action (deprioritize or remove).
//
// Example row:
//   {"ci_id":"CI00001","exercise_id":"EX0001","injury_id":"INJ001",
//    "severity":3,"clinical_reasoning":"Lumbar flexion during squat..."}
// ═══════════════════════════════════════════════════════════════════════════
struct SupabaseContraindication: Decodable {

    // DB column: ci_id  — PK, format "CI00001".."CI06188"
    let ciId: String

    // DB column: exercise_id  — FK → exercises.exercise_id
    // Converted to stable UUID for dict-key matching in the filter pipeline.
    let exerciseId: String

    // DB column: injury_id  — FK → Injuries.injury_id
    // Matched against user's selectedInjuries to determine if this CI applies.
    let injuryId: String

    // DB column: severity  — 1=mild (deprioritize), 2=moderate (remove), 3=severe (hard block)
    // This is the primary gate for exercise safety filtering.
    let severity: Int?

    // DB column: clinical_reasoning  — evidence-based explanation
    // Available for UI display but not used in filtering logic.
    let clinicalReasoning: String?

    enum CodingKeys: String, CodingKey {
        case ciId = "ci_id"
        case exerciseId = "exercise_id"
        case injuryId = "injury_id"
        case severity
        case clinicalReasoning = "clinical_reasoning"
    }

    /// Converts to the app's `ContraindicationRow`, mapping exercise_id → stable UUID
    /// so the filter pipeline's dictionary lookup matches Exercise.id.uuidString.
    func toContraindicationRow() -> ContraindicationRow {
        let severityStr: String? = {
            guard let s = severity else { return nil }
            switch s {
            case 1: return "mild"
            case 2: return "moderate"
            default: return "severe"
            }
        }()

        let uuidKey = SupabaseService.stableUUID(from: exerciseId).uuidString.lowercased()

        return ContraindicationRow(
            id: ciId,
            exerciseId: uuidKey,
            injuryId: injuryId,
            minSeverity: severityStr,
            reason: clinicalReasoning
        )
    }
}

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseInjury — `Injuries` table (capital I, 255 rows)
// ═══════════════════════════════════════════════════════════════════════════
//
// Clinical injury profiles. Each row represents a specific injury at a
// specific severity level. Used as the reference catalog for contraindication
// and modification lookups.
//
// Injury logic fields:
//   - restricted_movements: pipe-delimited tokens (e.g. "hinge|rotation") matched
//     against exercises.movement_pattern. Exercises matching a restricted pattern
//     are candidates for removal even without an explicit contraindication row.
//   - load_tolerance (1–2): compared against exercises.joint_load_score.
//     1=low tolerance (only joint_load_score=1 exercises safe), 2=moderate.
//   - stability_tolerance (1–2): compared against exercises.stability_score.
//     1=low (only stability_score=1 safe), 2=moderate.
//
// These three fields feed into InjuryToleranceBuilder to create pre-filter
// scoring thresholds before the contraindication lookup runs.
//
// Example row:
//   {"injury_id":"INJ001","injury_name":"Herniated Disc L5-S1 (Mild)",
//    "side":"bilateral","body_region":"spine","restricted_movements":"hinge|rotation",
//    "load_tolerance":2,"stability_tolerance":2,
//    "clinical_notes":"Flexion-biased loading restricted..."}
// ═══════════════════════════════════════════════════════════════════════════
struct SupabaseInjury: Decodable {

    // DB column: injury_id  — PK, format "INJ001".."INJ255"
    // Referenced by contraindications.injury_id and modifications.injury_id.
    let injuryId: String

    // DB column: injury_name  — clinical name with severity, e.g. "Herniated Disc L5-S1 (Mild)"
    let injuryName: String

    // DB column: side  — "bilateral", "left", or "right"
    // Drives side-specific exercise filtering (unilateral exercise selection).
    let side: String?

    // DB column: body_region  — 10 values: spine, knee, shoulder, hip, etc.
    // Used for body map UI mapping and injury grouping.
    let bodyRegion: String?

    // DB column: restricted_movements  — pipe-delimited, e.g. "hinge|rotation"
    // 8 unique tokens. Matched against exercises.movement_pattern to pre-filter.
    let restrictedMovements: String?

    // DB column: load_tolerance  — 1 (low) or 2 (moderate)
    // Drives scoring: exercises with joint_load_score > load_tolerance are penalized.
    let loadTolerance: Int?

    // DB column: stability_tolerance  — 1 (low) or 2 (moderate)
    // Drives scoring: exercises with stability_score > stability_tolerance are penalized.
    let stabilityTolerance: Int?

    // DB column: clinical_notes  — PT-level clinical guidance
    // Available for UI display in injury detail sheets.
    let clinicalNotes: String?

    enum CodingKeys: String, CodingKey {
        case injuryId = "injury_id"
        case injuryName = "injury_name"
        case side
        case bodyRegion = "body_region"
        case restrictedMovements = "restricted_movements"
        case loadTolerance = "load_tolerance"
        case stabilityTolerance = "stability_tolerance"
        case clinicalNotes = "clinical_notes"
    }
}

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseModification — `modifications` table (500 rows)
// ═══════════════════════════════════════════════════════════════════════════
//
// Maps a contraindicated exercise to a safer alternative for a specific injury.
// Used by ModificationService when an exercise is removed (severity >= 2):
//   1. Look up modifications where base_exercise_id matches the removed exercise
//   2. Check that injury_id matches the user's injury
//   3. Substitute the modification into the workout
//
// Substitution safety fields:
//   - load_change (-2, -1, 0): how much lighter the mod is vs. the original.
//     -2 = much lighter, ensures safety for low load_tolerance injuries.
//   - stability_change (-1, 0): how much more stable the mod is.
//     -1 = more stable, suitable for low stability_tolerance injuries.
//   - applicable_movements: pipe-delimited patterns this mod covers.
//     Ensures the substitution is biomechanically appropriate.
//
// Key relationships:
//   - base_exercise_id → exercises.exercise_id (500 unique exercises, 1:1)
//   - injury_id → Injuries.injury_id (50 of 255 injuries referenced)
//
// Example row:
//   {"mod_id":"MOD0001","modification_name":"Back Squat – Seated Variant",
//    "base_exercise_id":"EX0001","injury_id":"INJ001",
//    "description":"Perform seated to reduce axial load...",
//    "side":"bilateral","load_change":-1,"stability_change":-1,
//    "applicable_movements":"squat|hinge|push|pull"}
// ═══════════════════════════════════════════════════════════════════════════
struct SupabaseModification: Decodable {

    // DB column: mod_id  — PK, format "MOD0001".."MOD0500"
    let modId: String

    // DB column: modification_name  — human-readable variant name
    let modificationName: String

    // DB column: base_exercise_id  — FK → exercises.exercise_id
    // Identifies which exercise this modification replaces.
    // Converted to stable UUID in AppState.loadExercises() for ExerciseModification mapping.
    let baseExerciseId: String

    // DB column: injury_id  — FK → Injuries.injury_id
    // Ensures the mod is relevant to the user's specific injury.
    let injuryId: String

    // DB column: description  — how to perform the modification
    // Displayed as the coaching reason in GeneratedWorkoutView.
    let description: String?

    // DB column: side  — "bilateral", "left", or "right"
    let side: String?

    // DB column: load_change  — -2 (much lighter), -1 (lighter), 0 (same)
    // Informs whether the substitute is actually safer for the injury's load_tolerance.
    let loadChange: Int?

    // DB column: stability_change  — -1 (more stable), 0 (same)
    // Informs whether the substitute is safer for the injury's stability_tolerance.
    let stabilityChange: Int?

    // DB column: applicable_movements  — pipe-delimited, e.g. "squat|hinge|push|pull"
    // Controls which movement patterns the modification covers.
    let applicableMovements: String?

    enum CodingKeys: String, CodingKey {
        case modId = "mod_id"
        case modificationName = "modification_name"
        case baseExerciseId = "base_exercise_id"
        case injuryId = "injury_id"
        case description
        case side
        case loadChange = "load_change"
        case stabilityChange = "stability_change"
        case applicableMovements = "applicable_movements"
    }
}

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseClinicalContra — `clinical_contraindications` table
// ═══════════════════════════════════════════════════════════════════════════
//
// Maps a body region (BodyPart rawValue) to a single contraindicated
// muscle group (MuscleGroup rawValue). Multiple rows per body_region
// represent the full set of clinically unsafe muscles.
//
// Example rows:
//   {"id":1,"body_region":"kneeLeft","contraindicated_muscle":"quadriceps","reason":"Direct knee joint muscle"}
//   {"id":2,"body_region":"kneeLeft","contraindicated_muscle":"calves","reason":"Gastrocnemius crosses knee"}
// ═══════════════════════════════════════════════════════════════════════════
struct SupabaseClinicalContra: Decodable {
    let id: Int
    let bodyRegion: String
    let contraindicatedMuscle: String
    let reason: String?

    enum CodingKeys: String, CodingKey {
        case id
        case bodyRegion = "body_region"
        case contraindicatedMuscle = "contraindicated_muscle"
        case reason
    }
}

// MARK: - ContraindicationRow

/// App-level contraindication record used by ExerciseFilterService.
/// Created from SupabaseContraindication via toContraindicationRow().
///
/// - `exerciseId`: stable UUID string (lowercased) matching Exercise.id.uuidString
/// - `injuryId`: raw Supabase ID (e.g. "INJ001") matched against user's selected injuries
/// - `minSeverity`: "mild" (deprioritize, -3 score), "moderate" (remove), "severe" (hard block)
/// - `reason`: clinical reasoning text for optional UI display
struct ContraindicationRow: Decodable {
    let id: String
    let exerciseId: String
    let injuryId: String
    let minSeverity: String?
    let reason: String?
}
