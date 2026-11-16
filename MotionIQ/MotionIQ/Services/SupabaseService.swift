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
        case encodingFailed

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
            case .encodingFailed:
                return "Failed to encode payload for Supabase"
            }
        }
    }

    // MARK: - Public API

    /// Fetches all exercises from the `exercises` table, mapping to `[Exercise]`.
    static func fetchExercises() async throws -> [Exercise] {
        let rows: [SupabaseExercise] = try await get(
            table: DBTables.exercises,
            // stage IS NULL excludes deprecated tempo/paused/explosive clones
            // Only the columns the app decodes: leaves out pose specs, video
            // prompts and QA notes, which are a third of the table's bytes.
            query: "select=\(SupabaseExercise.selectColumns)&stage=is.null&order=name.asc"
        )
        print("[Supabase] Fetched \(rows.count) exercise rows")
        return rows.map { $0.toExercise() }
    }

    /// Fetches the contraindication rows for the given clinical injury ids
    /// ("INJ042"). The table has 12,000+ rows and PostgREST returns at most
    /// 1,000 per request, so the app asks only for the injuries it has
    /// resolved (see `InjuryRuleIndex`) and pages through the result.
    /// No injuries → no rows.
    static func fetchContraindications(injuryIDs: [String]) async throws -> [ContraindicationRow] {
        let ids = Array(Set(injuryIDs)).sorted()
        guard !ids.isEmpty else { return [] }
        let list = ids.joined(separator: ",")
        let pageSize = 1000
        var all: [SupabaseContraindication] = []
        var offset = 0
        while true {
            let page: [SupabaseContraindication] = try await get(
                table: DBTables.contraindications,
                query: "select=*&injury_id=in.(\(list))&order=ci_id.asc&limit=\(pageSize)&offset=\(offset)"
            )
            all += page
            if page.count < pageSize { break }
            offset += pageSize
        }
        print("[Supabase] Fetched \(all.count) contraindication rows for \(ids.count) injuries")
        return all.map { $0.toContraindicationRow() }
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

    /// Fetches the clinical rehab protocols: for each diagnosis and phase,
    /// the exercises a PT would prescribe and their doses. Every name in the
    /// table matches a catalog exercise name.
    static func fetchRehabProtocols() async throws -> [SupabaseRehabProtocol] {
        let rows: [SupabaseRehabProtocol] = try await get(
            table: DBTables.rehabProtocols,
            query: "select=protocol_id,catalog_id,rehab_phase,exercise_names,set_rep_prescription,weeks_typical&order=protocol_id.asc"
        )
        print("[Supabase] Fetched \(rows.count) rehab protocol rows")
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

    // MARK: - Progressions (catalog, read)

    /// Fetches the rehab progression ladder. Each row pairs a base
    /// exercise with a harder/easier variant.
    static func fetchProgressions() async throws -> [SupabaseProgression] {
        let rows: [SupabaseProgression] = try await get(
            table: DBTables.progressions,
            query: "select=*"
        )
        print("[Supabase] Fetched \(rows.count) progression rows")
        return rows
    }

    // MARK: - Prehab Exercises (catalog, read)

    /// Fetches the prehab/activation exercise catalog.
    static func fetchPrehabExercises() async throws -> [SupabasePrehabExercise] {
        // Prehab rows live in `exercises` (is_prehab = true) — the standalone
        // prehab_exercises table was folded in on 2026-09-25. Alias columns so
        // the row decoder is unchanged. Only PRE* ids form the block-A pool:
        // rehab rows that also carry is_prehab are region-specific therapy,
        // not general activation work.
        let select = "select=prehab_id:exercise_id,name,target_structure,injury_prevention_focus,"
            + "linked_injury_ids,sets:default_sets,reps_or_duration:default_reps_or_duration,frequency,clinical_notes"
        let rows: [SupabasePrehabExercise] = try await get(
            table: DBTables.exercises,
            query: "\(select)&is_prehab=eq.true&stage=is.null&exercise_id=like.PRE*&order=exercise_id.asc"
        )
        print("[Supabase] Fetched \(rows.count) prehab exercise rows")
        return rows
    }

    // MARK: - Rehab Exercises (catalog, read)

    /// Fetches the therapeutic rehab exercise catalog from the dedicated
    /// `rehab_exercises` table. Optionally filtered by body region so the
    /// app only loads exercises relevant to the user's active injuries.
    private static func rehabRegionAliases(_ key: String) -> [String] {
        switch key {
        case "neck":                  return ["cervical", "thoracic"]
        case "upper_back":            return ["thoracic"]
        case "core":                  return ["abdominal", "lower_back"]
        case "lower_back":            return ["lower_back", "abdominal"]
        case "shin", "ankle":         return ["ankle", "foot", "achilles"]
        case "upper_arm", "forearm":  return ["elbow"]
        case "knee":                  return ["knee", "hamstring"]
        case "hamstring":             return ["hamstring", "knee"]
        case "chest":                 return ["shoulder"]
        default:                      return [key]
        }
    }

    static func fetchRehabExercises(bodyRegions: [String] = []) async throws -> [SupabaseRehabExercise] {
        // Rehab rows live in `exercises` (is_rehab = true); there is no separate
        // rehab_exercises table. Alias columns so the row decoder is unchanged.
        let select = "select=rehab_exercise_id:exercise_id,name,body_region,rehab_phase,linked_injury_ids,"
            + "movement_pattern,primary_muscle,secondary_muscles,equipment,sets:default_sets,reps_or_duration:default_reps_or_duration,"
            + "frequency,cervical_load,lumbar_load,shoulder_load,impact_load,clinical_notes,is_prehab"
        let base = "\(select)&is_rehab=eq.true&stage=is.null"
        let query: String
        if bodyRegions.isEmpty {
            query = "\(base)&order=body_region.asc,rehab_phase.asc"
        } else {
            // App region keys (neck, core, shin…) → catalog body_region values.
            let dbRegions = Set(bodyRegions.flatMap(rehabRegionAliases)).sorted()
            let regionList = dbRegions.joined(separator: ",")
            query = "\(base)&body_region=in.(\(regionList))&order=rehab_phase.asc"
        }
        let rows: [SupabaseRehabExercise] = try await get(
            table: DBTables.exercises,
            query: query
        )
        print("[Supabase] Fetched \(rows.count) rehab exercise rows")
        return rows
    }

    // MARK: - User Programs (write)

    /// Saves a programme to `user_programs`: inserted the first time,
    /// replaced every time after. The row's `payload` is the whole programme
    /// and is the copy the app reads back (`fetchUserPrograms`), so it has to
    /// be saved again whenever the programme changes: a completed workout, a
    /// logged load, a re-plan, a cancelled programme. It used to be inserted
    /// once, when the programme was created, and never again.
    ///
    /// `program_id` is unique in the table, which is what the upsert merges on.
    static func saveUserProgram(_ program: Program, userID: String) async throws {
        let payloadData = try ProgramStore.encoder.encode(program)
        guard let payloadJSON = try? JSONSerialization.jsonObject(with: payloadData) else {
            throw ServiceError.encodingFailed
        }

        let row: [String: Any] = [
            UserProgramColumns.programId: program.id.uuidString,
            UserProgramColumns.userId: userID,
            UserProgramColumns.payload: payloadJSON,
            UserProgramColumns.isActive: program.isActive
        ]

        try await upsert(table: "\(DBTables.userPrograms)?on_conflict=\(UserProgramColumns.programId)", body: row)
        print("[Supabase] Saved program \(program.id) to user_programs")
    }

    /// Deletes a programme, and the per-workout rows written beside it.
    static func deleteUserProgram(id: UUID, userID: String) async throws {
        try await delete(
            table: DBTables.userPrograms,
            query: "\(UserProgramColumns.programId)=eq.\(id.uuidString)&\(UserProgramColumns.userId)=eq.\(userID)"
        )
        try? await delete(
            table: DBTables.programWorkouts,
            query: "\(ProgramWorkoutColumns.programId)=eq.\(id.uuidString)&\(ProgramWorkoutColumns.userId)=eq.\(userID)"
        )
        print("[Supabase] Deleted program \(id) from user_programs")
    }

    // MARK: - User Programs (read)

    /// Fetches all programs for the given user from `user_programs`,
    /// ordered newest-first. Each row's `payload` column is a full
    /// JSON-encoded `Program` — we decode it directly.
    static func fetchUserPrograms(userID: String) async throws -> [Program] {
        guard let url = URL(string:
            "\(config.restBase)/\(DBTables.userPrograms)?user_id=eq.\(userID)&order=created_at.desc"
        ) else { throw ServiceError.badURL }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        if let token = try? await AuthService.shared.getAccessToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await fetchData(for: request, label: "user_programs")
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            throw ServiceError.httpError(statusCode: -1, body: "user_programs fetch failed")
        }

        return try decodePrograms(fromRows: data)
    }

    /// Reads programmes out of `user_programs` rows
    /// (`{ program_id, user_id, payload: {…Program JSON…}, is_active }`).
    /// A row whose payload no longer reads is skipped: one bad programme
    /// must not hide all the others.
    static func decodePrograms(fromRows data: Data) throws -> [Program] {
        struct ProgramRow: Decodable {
            let payload: Program?
            enum CodingKeys: String, CodingKey { case payload }
            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                payload = try? container.decode(Program.self, forKey: .payload)
            }
        }
        let rows = try ProgramStore.decoder.decode([ProgramRow].self, from: data)
        let programs = rows.compactMap(\.payload)
        if programs.count < rows.count {
            print("[Supabase] Skipped \(rows.count - programs.count) program row(s) that could not be read")
        }
        return programs
    }

    // MARK: - Program Workouts (write)

    /// Persists a single workout to `program_workouts`. Optional table —
    /// useful when you want fast queries for the current week without
    /// unpacking the full Program payload from `user_programs`.
    static func saveProgramWorkout(_ workout: Workout, userID: String) async throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let payloadData = try encoder.encode(workout)
        guard let payloadJSON = try? JSONSerialization.jsonObject(with: payloadData) else {
            throw ServiceError.encodingFailed
        }

        let row: [String: Any] = [
            ProgramWorkoutColumns.workoutId: workout.id.uuidString,
            ProgramWorkoutColumns.programId: workout.programId.uuidString,
            ProgramWorkoutColumns.userId: userID,
            ProgramWorkoutColumns.weekNumber: workout.weekNumber,
            ProgramWorkoutColumns.dayNumber: workout.dayNumber,
            ProgramWorkoutColumns.name: workout.name,
            ProgramWorkoutColumns.payload: payloadJSON,
            ProgramWorkoutColumns.isCompleted: workout.isCompleted
        ]

        try await post(table: DBTables.programWorkouts, body: row)
    }

    // MARK: - User Exercise Logs (write)

    /// Logs one exercise from a finished session: one row per exercise, as
    /// the table and the rehab-progression rules expect. `pain_during` and
    /// the injury id come from the end-of-workout flare-up question. A
    /// database trigger rolls each row into `user_strength_profile`.
    static func logExerciseSession(
        userID: String,
        programID: UUID,
        exerciseID: String,          // the catalog's text id (foreign key to exercises)
        setsCompleted: Int,
        repsCompleted: String,       // "10,10,8"
        weightLbs: Double?,
        rpe: Int?,
        painDuring: Int?,
        userInjuryID: UUID?,
        notes: String? = nil
    ) async throws {
        // workout_id is left out: that column points at program_workouts'
        // own surrogate key, which the app never sees.
        var row: [String: Any] = [
            UserExerciseLogColumns.userId:        userID,
            UserExerciseLogColumns.programId:     programID.uuidString.lowercased(),
            UserExerciseLogColumns.exerciseId:    exerciseID,
            UserExerciseLogColumns.setsCompleted: setsCompleted,
            UserExerciseLogColumns.repsCompleted: repsCompleted,
            UserExerciseLogColumns.loggedAt:      ISO8601DateFormatter().string(from: Date())
        ]
        if let weightLbs { row[UserExerciseLogColumns.weightUsedLbs] = weightLbs }
        if let rpe { row[UserExerciseLogColumns.rpe] = rpe }
        if let painDuring { row[UserExerciseLogColumns.painDuring] = painDuring }
        if let userInjuryID { row[UserExerciseLogColumns.userInjuryId] = userInjuryID.uuidString.lowercased() }
        if let notes { row[UserExerciseLogColumns.notes] = notes }

        try await post(table: DBTables.userExerciseLogs, body: row)
    }

    // MARK: - Flare-ups (read / write)

    static func saveFlareUp(_ flare: FlareUp, userID: String, exerciseSourceID: String?) async throws {
        let iso = ISO8601DateFormatter()
        var row: [String: Any] = [
            UserFlareUpColumns.id:               flare.id.uuidString.lowercased(),
            UserFlareUpColumns.userId:           userID,
            UserFlareUpColumns.injuryName:       flare.injuryName,
            UserFlareUpColumns.exerciseUUID:     flare.exerciseId.uuidString.lowercased(),
            UserFlareUpColumns.exerciseName:     flare.exerciseName,
            UserFlareUpColumns.primaryMuscles:   flare.primaryMuscles,
            UserFlareUpColumns.secondaryMuscles: flare.secondaryMuscles,
            UserFlareUpColumns.painLevel:        flare.painLevel,
            UserFlareUpColumns.reportedAt:       iso.string(from: flare.reportedAt),
            UserFlareUpColumns.restUntil:        iso.string(from: flare.restUntil),
        ]
        if let injuryID = flare.injuryId { row[UserFlareUpColumns.userInjuryId] = injuryID.uuidString.lowercased() }
        if let sourceID = exerciseSourceID { row[UserFlareUpColumns.exerciseId] = sourceID }
        if let workoutID = flare.workoutId { row[UserFlareUpColumns.workoutId] = workoutID.uuidString.lowercased() }
        if let note = flare.note { row[UserFlareUpColumns.note] = note }
        if let cleared = flare.clearedAt { row[UserFlareUpColumns.clearedAt] = iso.string(from: cleared) }
        try await upsert(table: DBTables.userFlareUps, body: row)
    }

    /// Flare-ups still within their rest window.
    static func fetchFlareUps(userID: String) async throws -> [FlareUp] {
        let now = ISO8601DateFormatter().string(from: Date())
        let rows: [SupabaseFlareUp] = try await get(
            table: DBTables.userFlareUps,
            query: "user_id=eq.\(userID)&cleared_at=is.null&rest_until=gt.\(now)&order=reported_at.desc"
        )
        return rows.compactMap { $0.toFlareUp() }
    }

    static func clearFlareUp(id: UUID, userID: String) async throws {
        try await patch(
            table: DBTables.userFlareUps,
            query: "id=eq.\(id.uuidString.lowercased())&user_id=eq.\(userID)",
            body: [UserFlareUpColumns.clearedAt: ISO8601DateFormatter().string(from: Date())]
        )
    }

    // MARK: - Strength Profile (read)

    /// Fetches all strength profile rows for the user so `UserStrengthProfileService`
    /// can restore in-memory records after a cold launch.
    static func fetchStrengthProfile(userID: String) async throws -> [[String: Any]] {
        guard let url = URL(string:
            "\(config.restBase)/\(DBTables.userStrengthProfile)?user_id=eq.\(userID)"
        ) else { throw ServiceError.badURL }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        if let token = try? await AuthService.shared.getAccessToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await fetchData(for: request, label: "user_strength_profile")
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else { return [] }
        guard !data.isEmpty,
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
        else { return [] }
        return rows
    }

    // MARK: - Program Workout Upsert (used after workout completion)

    /// Upserts a program workout row — inserts on first save, updates on completion.
    ///
    /// Not called any more. `program_workouts.program_id` is a foreign key to
    /// `user_programs.id`, the table's own surrogate id, and the app sends
    /// the programme's id, so every one of these writes was rejected and the
    /// table has never held a row. Nothing reads it either: the programme
    /// payload in `user_programs` carries each workout (`saveUserProgram`).
    static func upsertProgramWorkout(_ workout: Workout, userID: String) async throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let payloadData = try encoder.encode(workout)
        guard let payloadJSON = try? JSONSerialization.jsonObject(with: payloadData) else {
            throw ServiceError.encodingFailed
        }
        let row: [String: Any] = [
            ProgramWorkoutColumns.workoutId:   workout.id.uuidString,
            ProgramWorkoutColumns.programId:   workout.programId.uuidString,
            ProgramWorkoutColumns.userId:      userID,
            ProgramWorkoutColumns.weekNumber:  workout.weekNumber,
            ProgramWorkoutColumns.dayNumber:   workout.dayNumber,
            ProgramWorkoutColumns.name:        workout.name,
            ProgramWorkoutColumns.payload:     payloadJSON,
            ProgramWorkoutColumns.isCompleted: workout.isCompleted
        ]
        // Merge on workout_id (unique index), not the table's surrogate `id`
        // PK which the app never sends — otherwise every save inserts a new row.
        try await upsert(table: "\(DBTables.programWorkouts)?on_conflict=\(ProgramWorkoutColumns.workoutId)", body: row)
    }

    // MARK: - Adapt Next Workout (AI progressive overload)

    struct AdaptedExercise {
        let id: UUID
        let name: String
        let sets: Int
        let reps: String
        let prescribedWeightLbs: Double
        let coachNote: String?
    }

    struct AdaptWorkoutResult {
        let sessionNote: String
        let adaptedExercises: [AdaptedExercise]
    }

    /// Calls the `adaptNextWorkout` Edge Function to get AI-updated
    /// weights/reps for the next session based on completed performance data.
    static func adaptNextWorkout(
        completedSession: [[String: Any]],
        nextWorkout: Workout,
        strengthProfile: [String: Any],
        goal: Goal,
        experienceLevel: ExperienceLevel,
        weekNumber: Int,
        injuries: [Injury]
    ) async throws -> AdaptWorkoutResult {
        guard AIFeatures.enabled else { throw AIFeatures.DisabledError() }
        guard let url = URL(string: "\(config.projectURL)/functions/v1/adaptNextWorkout") else {
            throw ServiceError.badURL
        }

        let token = try await AuthService.shared.getAccessToken()

        let nextExercises: [[String: Any]] = nextWorkout.exercises.map { we in
            [
                "id": we.id.uuidString,
                "name": we.exercise.name,
                "sets": we.sets,
                "reps": we.reps,
                "prescribedWeightLbs": we.prescribedWeightLbs ?? 0,
                "movementPattern": we.exercise.movementPattern
            ]
        }

        let injuryPayload: [[String: Any]] = injuries.map { inj in
            [
                "name": inj.name.isEmpty ? inj.bodyPart.displayName : inj.name,
                "bodyRegion": inj.bodyPart.rawValue,
                "severity": inj.severity.rawValue
            ]
        }

        let body: [String: Any] = [
            "completedSession": completedSession,
            "nextWorkout": [
                "id": nextWorkout.id.uuidString,
                "name": nextWorkout.name,
                "weekNumber": nextWorkout.weekNumber,
                "exercises": nextExercises
            ],
            "strengthProfile": strengthProfile,
            "goal": goal.rawValue,
            "experienceLevel": experienceLevel.rawValue,
            "weekNumber": weekNumber,
            "injuries": injuryPayload
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 20
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await makeSession().data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw ServiceError.httpError(
                statusCode: (response as? HTTPURLResponse)?.statusCode ?? -1,
                body: String(data: data, encoding: .utf8) ?? "?"
            )
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exercisesRaw = json["adaptedExercises"] as? [[String: Any]]
        else { throw ServiceError.encodingFailed }

        let sessionNote = json["sessionNote"] as? String ?? ""
        let adapted = exercisesRaw.compactMap { ex -> AdaptedExercise? in
            guard let idStr = ex["id"] as? String, let id = UUID(uuidString: idStr),
                  let name = ex["name"] as? String else { return nil }
            return AdaptedExercise(
                id: id,
                name: name,
                sets: ex["sets"] as? Int ?? 3,
                reps: ex["reps"] as? String ?? "8-10",
                prescribedWeightLbs: ex["prescribedWeightLbs"] as? Double ?? 0,
                coachNote: ex["coachNote"] as? String
            )
        }
        return AdaptWorkoutResult(sessionNote: sessionNote, adaptedExercises: adapted)
    }

    // MARK: - AI Contraindication Cache (read/write)

    /// Looks up a cached OpenAI response by prompt hash (SHA-256 of the
    /// prompt text). Returns nil when there is no live entry. Only the
    /// `analyzeMovement` edge function writes this table, so one person can
    /// never plant a classification that others would read.
    static func fetchAICache(promptHash: String) async throws -> SupabaseAICacheEntry? {
        let now = ISO8601DateFormatter().string(from: Date())
        let rows: [SupabaseAICacheEntry] = try await get(
            table: DBTables.aiContraindicationCache,
            query: "select=*&\(AIContraindicationCacheColumns.promptHash)=eq.\(promptHash)"
                + "&\(AIContraindicationCacheColumns.expiresAt)=gt.\(now)&limit=1"
        )
        return rows.first
    }

    // MARK: - User Injuries (read / write / delete)

    /// Fetches all active injuries for the given user from `user_injuries`.
    static func fetchUserInjuries(userID: String) async throws -> [Injury] {
        let rows: [SupabaseUserInjury] = try await get(
            table: DBTables.userInjuries,
            query: "user_id=eq.\(userID)&is_active=eq.true&order=date_reported.asc"
        )
        return rows.map { $0.toInjury() }
    }

    /// Upserts a single injury row. Uses the Injury's UUID as the primary key
    /// so re-saving an existing injury updates it rather than inserting a duplicate.
    ///
    /// - Parameters:
    ///   - sendPhase: false for a change to an injury the server already has
    ///     that does not touch its phase. The server's rehab rules own the
    ///     phase from then on, and a stale copy must not overwrite it.
    ///   - phaseEntered: true when the person has just moved the injury into
    ///     a new phase (a manual step in the rehab check-in, or a restated
    ///     start date), so the server's days-in-phase count restarts.
    static func saveUserInjury(
        _ injury: Injury, userID: String, sendPhase: Bool = true, phaseEntered: Bool = false
    ) async throws {
        try await upsert(
            table: DBTables.userInjuries,
            body: userInjuryRow(injury, userID: userID, sendPhase: sendPhase, phaseEntered: phaseEntered)
        )
    }

    /// The table's word for an injury on both sides is "bilateral"; the
    /// app's is "both". Sent as it was, the row broke the table's side rule
    /// and the injury was never saved: every two-sided injury, which is how
    /// the body map files the lower back.
    static func serverSide(_ side: Side) -> String {
        side == .both ? "bilateral" : side.rawValue
    }

    static func side(fromServer value: String) -> Side {
        value == "bilateral" ? .both : (Side(rawValue: value) ?? .center)
    }

    /// The `user_injuries` row for an injury.
    ///
    /// `date_reported` is when the injury started (the person's answer), and
    /// `rehab_phase` is the phase it is in: worked out from that start and the
    /// pain for a new injury, the server's own afterwards. Without the phase
    /// the insert trigger files every new injury under its diagnosis's default
    /// phase whatever its age. A diagnosis or note that was cleared is sent as
    /// null so the old value does not linger.
    static func userInjuryRow(
        _ injury: Injury, userID: String, sendPhase: Bool = true, phaseEntered: Bool = false, now: Date = Date()
    ) -> [String: Any] {
        let formatter = ISO8601DateFormatter()
        var row: [String: Any] = [
            UserInjuryColumns.id:           injury.id.uuidString,
            UserInjuryColumns.userId:       userID,
            UserInjuryColumns.bodyPart:     injury.bodyPart.rawValue,
            UserInjuryColumns.severity:     injury.severity.rawValue,
            UserInjuryColumns.side:         serverSide(injury.side),
            UserInjuryColumns.name:         injury.name,
            UserInjuryColumns.isActive:     injury.isActive,
            UserInjuryColumns.dateReported: formatter.string(from: injury.dateReported),
            UserInjuryColumns.catalogId:    injury.catalogId ?? NSNull(),
            UserInjuryColumns.notes:        injury.notes ?? NSNull(),
            UserInjuryColumns.symptoms:     injury.symptoms.map(\.rawValue),
        ]
        if let p = injury.painScore { row[UserInjuryColumns.painScore] = p }
        if sendPhase || phaseEntered { row[UserInjuryColumns.rehabPhase] = injury.currentPhase.serverValue }
        if phaseEntered { row[UserInjuryColumns.phaseEnteredAt] = formatter.string(from: now) }
        return row
    }

    // MARK: - Daily check-ins

    /// Stores one day's check-in. Injury updates travel as JSON so a new
    /// field on `InjuryUpdate` never needs a schema change.
    static func saveCheckIn(_ checkIn: DailyCheckIn, userID: String) async throws {
        let updates = checkIn.injuryUpdates.map { update -> [String: Any] in
            var item: [String: Any] = [
                "injuryId": update.injuryId.uuidString,
                "trend": update.trend.rawValue,
            ]
            if let pain = update.pain { item["pain"] = pain }
            if let rom = update.romFull { item["romFull"] = rom }
            return item
        }
        var row: [String: Any] = [
            UserCheckInColumns.id:            checkIn.id.uuidString,
            UserCheckInColumns.userId:        userID,
            UserCheckInColumns.checkedAt:     ISO8601DateFormatter().string(from: checkIn.date),
            UserCheckInColumns.feeling:       checkIn.feeling.rawValue,
            UserCheckInColumns.injuryUpdates: updates,
        ]
        if let note = checkIn.note { row[UserCheckInColumns.note] = note }
        try await upsert(table: DBTables.userCheckins, body: row)
    }

    /// Soft-deletes an injury by setting is_active = false.
    /// Hard-deletes when `permanent` is true.
    static func deleteUserInjury(id: UUID, userID: String, permanent: Bool = false) async throws {
        if permanent {
            try await delete(
                table: DBTables.userInjuries,
                query: "id=eq.\(id.uuidString)&user_id=eq.\(userID)"
            )
        } else {
            try await patch(
                table: DBTables.userInjuries,
                query: "id=eq.\(id.uuidString)&user_id=eq.\(userID)",
                body: [UserInjuryColumns.isActive: false]
            )
        }
    }

    // MARK: - Generic PATCH

    private static func patch(table: String, query: String, body: [String: Any]) async throws {
        guard let url = URL(string: "\(config.restBase)/\(table)?\(query)") else {
            throw ServiceError.badURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(await bearerToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await makeSession().data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "?"
            throw ServiceError.httpError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? -1, body: body)
        }
    }

    // MARK: - Generic DELETE

    private static func delete(table: String, query: String) async throws {
        guard let url = URL(string: "\(config.restBase)/\(table)?\(query)") else {
            throw ServiceError.badURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(await bearerToken())", forHTTPHeaderField: "Authorization")
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        let (data, response) = try await makeSession().data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "?"
            throw ServiceError.httpError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? -1, body: body)
        }
    }

    // MARK: - Generic UPSERT

    /// The signed-in user's JWT when a session exists, otherwise the anon key.
    /// Row-level security on user_* tables checks `auth.uid()`, so writes made
    /// with the bare anon key are silently rejected in production.
    private static func bearerToken() async -> String {
        (try? await AuthService.shared.getAccessToken()) ?? config.apiKey
    }

    private static func upsert(table: String, body: [String: Any]) async throws {
        guard let url = URL(string: "\(config.restBase)/\(table)") else {
            throw ServiceError.badURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(await bearerToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=minimal, resolution=merge-duplicates", forHTTPHeaderField: "Prefer")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await makeSession().data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "?"
            throw ServiceError.httpError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? -1, body: body)
        }
    }

    // MARK: - Utilities

    /// Splits a comma-separated muscle list ("glutes, erector_spinae") into
    /// trimmed tokens. Empty/nil → [].
    static func splitMuscleList(_ raw: String?) -> [String] {
        guard let raw, !raw.isEmpty else { return [] }
        return raw.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Generates a deterministic UUID from a Supabase ID string (e.g. "EX0001").
    /// Used to create stable UUIDs that match between exercises and contraindications.
    ///
    /// Ids of up to 16 characters are copied byte for byte (the original
    /// scheme, kept so "EX0412" maps where it always has). Longer ids are
    /// hashed over their whole length: copying only the first 16 characters
    /// gave "REHAB_QUADRICEP_001" … "_010" one shared UUID, so ten different
    /// exercises were a single exercise to every id-keyed rule (one pain
    /// report paused all ten, a rehab day could hold only one of them).
    static func stableUUID(from id: String) -> UUID {
        let data = Array(id.utf8)
        var bytes = [UInt8](repeating: 0, count: 16)
        if data.count <= 16 {
            for (i, byte) in data.enumerated() { bytes[i] = byte }
        } else {
            // Two FNV-1a passes with different seeds fill the 16 bytes
            var high: UInt64 = 0xcbf2_9ce4_8422_2325
            var low: UInt64 = 0x8422_2325_cbf2_9ce4
            for byte in data {
                high = (high ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
                low = (low ^ UInt64(byte) ^ (high >> 32)) &* 0x0000_0100_0000_01b3
            }
            for i in 0..<8 {
                bytes[i] = UInt8(truncatingIfNeeded: high >> UInt64(8 * (7 - i)))
                bytes[8 + i] = UInt8(truncatingIfNeeded: low >> UInt64(8 * (7 - i)))
            }
        }
        // Set version 4 and variant bits for RFC 4122 compliance
        bytes[6] = (bytes[6] & 0x0F) | 0x40  // version 4
        bytes[8] = (bytes[8] & 0x3F) | 0x80  // variant 1
        let hex = bytes.map { String(format: "%02x", $0) }.joined()
        let formatted = "\(hex.prefix(8))-\(hex.dropFirst(8).prefix(4))-\(hex.dropFirst(12).prefix(4))-\(hex.dropFirst(16).prefix(4))-\(hex.dropFirst(20).prefix(12))"
        return UUID(uuidString: formatted) ?? UUID()
    }

    // MARK: - URLSession

    /// Builds a fresh ephemeral session per call. Returning a singleton
    /// means a single bad TCP connection can poison every subsequent
    /// request; rebuilding lets each fetch start clean. Cheap to create
    /// — `URLSession` itself is just a config wrapper.
    private static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 10
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpMaximumConnectionsPerHost = 4
        return URLSession(configuration: config)
    }

    /// One-shot probe used by `AppState` at launch to tell us exactly
    /// what the network is doing. Returns a tuple of (succeeded, detail).
    /// Logs to the Xcode console regardless.
    ///
    /// If the direct Supabase fetch fails on DNS, we also probe Cloudflare
    /// DoH directly (no DNS needed because the URL is a hardcoded IP). The
    /// DoH result tells us whether the process can reach the network at
    /// all when system DNS is broken.
    static func probeConnectivity() async -> (succeeded: Bool, detail: String) {
        let url = URL(string: "\(config.projectURL)/rest/v1/exercises?select=exercise_id&limit=1")!
        var request = URLRequest(url: url)
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(await bearerToken())", forHTTPHeaderField: "Authorization")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 6

        let start = Date()
        do {
            let (data, response) = try await makeSession().data(for: request)
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            let snippet = String(data: data.prefix(120), encoding: .utf8) ?? "<binary>"
            let detail = "HTTP \(code) in \(ms)ms"
            print("[Probe] Supabase \(detail) — body: \(snippet)")
            return (code == 200, detail)
        } catch {
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            let urlError = error as? URLError
            let detail = urlError.map { "URLError.\($0.code.rawValue) after \(ms)ms" }
                ?? "\(error.localizedDescription) after \(ms)ms"
            print("[Probe] Supabase failed — \(detail) (\(error.localizedDescription))")

            // DNS-class failure — run a DoH probe to isolate the cause.
            if urlError?.code == .cannotFindHost
                || urlError?.code == .dnsLookupFailed
                || urlError?.code == .cannotConnectToHost {
                await probeDNSOverHTTPS(hostname: url.host ?? "")
            }
            return (false, detail)
        }
    }

    /// Hits Cloudflare's DoH endpoint at a hardcoded IP (`1.1.1.1`) to
    /// see whether the process can reach the open network even when
    /// system DNS is returning NXDOMAIN. Log-only diagnostic.
    private static func probeDNSOverHTTPS(hostname: String) async {
        guard !hostname.isEmpty else { return }
        do {
            let ips = try await DNSOverHTTPS.resolveIPv4(hostname)
            if ips.isEmpty {
                print("[Probe] DoH @ 1.1.1.1 reached but returned no A records for \(hostname). Network OK; hostname may be blocked.")
            } else {
                print("[Probe] DoH @ 1.1.1.1 resolved \(hostname) → \(ips.joined(separator: ", ")). Network OK; system DNS is the broken layer.")
            }
        } catch {
            let urlError = error as? URLError
            if urlError?.code == .cannotFindHost {
                print("[Probe] DoH @ 1.1.1.1 also failed with cannotFindHost — but the URL is a literal IP, so this means the process has no network access at all. Check VPN / network privacy.")
            } else {
                print("[Probe] DoH @ 1.1.1.1 failed: \(error.localizedDescription). Process likely has no outbound network.")
            }
        }
    }

    /// Two-session fetch with POSIX DNS sanity check:
    ///
    /// 1. Try the ephemeral session (no caching, fail-fast). This handles
    ///    99% of cases cleanly.
    /// 2. On `cannotFindHost` / `dnsLookupFailed`, retry with
    ///    `URLSession.shared`. The shared session uses CFNetwork's
    ///    long-lived DNS cache, which sometimes has a working entry that
    ///    the freshly-built ephemeral session doesn't.
    /// 3. If both fail, run a POSIX `getaddrinfo` probe and log the
    ///    result so we can tell whether the kernel resolver itself is
    ///    broken vs. just CFNetwork.
    private static func fetchData(
        for request: URLRequest,
        label: String
    ) async throws -> (Data, URLResponse) {
        do {
            return try await makeSession().data(for: request)
        } catch let primaryError {
            let urlError = primaryError as? URLError
            let isDNS = urlError?.code == .cannotFindHost
                || urlError?.code == .dnsLookupFailed

            if isDNS {
                print("[Supabase] GET \(label) failed on ephemeral session — \(urlError!.localizedDescription). Falling back to URLSession.shared…")
                do {
                    var fallbackRequest = request
                    fallbackRequest.cachePolicy = .useProtocolCachePolicy
                    return try await URLSession.shared.data(for: fallbackRequest)
                } catch {
                    let host = request.url?.host ?? "?"
                    let posix = posixResolve(host: host)
                    print("[Supabase] GET \(label) also failed on URLSession.shared. POSIX getaddrinfo for \(host): \(posix)")
                    throw error
                }
            }

            if let urlError {
                print("[Supabase] GET \(label) failed — URLError.\(urlError.code.rawValue): \(urlError.localizedDescription)")
            } else {
                print("[Supabase] GET \(label) failed — \(primaryError.localizedDescription)")
            }
            throw primaryError
        }
    }

    /// POSIX hostname resolution via `getaddrinfo` — bypasses CFNetwork
    /// entirely. Used as a diagnostic: if this succeeds while URLSession
    /// fails, the kernel resolver is fine and CFNetwork has a cache bug.
    /// If this also fails, OS-level DNS is genuinely broken on the host.
    private static func posixResolve(host: String) -> String {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM

        var result: UnsafeMutablePointer<addrinfo>?
        let code = getaddrinfo(host, nil, &hints, &result)
        defer { if result != nil { freeaddrinfo(result) } }

        if code != 0 {
            return "getaddrinfo failed (code=\(code), \(String(cString: gai_strerror(code))))"
        }

        var ips: [String] = []
        var cursor = result
        while let info = cursor {
            var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(info.pointee.ai_addr, info.pointee.ai_addrlen,
                           &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST) == 0 {
                ips.append(String(cString: buf))
            }
            cursor = info.pointee.ai_next
        }
        return ips.isEmpty ? "no IPs returned" : "resolved to \(ips.joined(separator: ", "))"
    }

    // MARK: - Generic GET

    private static func get<T: Decodable>(table: String, query: String) async throws -> [T] {
        guard let url = URL(string: "\(config.restBase)/\(table)?\(query)") else {
            throw ServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(await bearerToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await fetchData(for: request, label: table)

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
            // No keyDecodingStrategy — every Supabase struct has explicit
            // `CodingKeys` with snake_case raw values, which is the
            // source of truth. Adding `.convertFromSnakeCase` introduces
            // a subtle conflict where keys can resolve twice.
            let decoder = JSONDecoder()
            return try decoder.decode([T].self, from: data)
        } catch {
            // Log raw response + the exact decoding error so we can see
            // which field failed and what type mismatch caused it.
            if let raw = String(data: data, encoding: .utf8) {
                print("[Supabase] Decode error for \(table). First 500 chars: \(String(raw.prefix(500)))")
            }
            print("[Supabase] Decode error detail: \(error)")
            throw ServiceError.decodingFailed(error)
        }
    }

    // MARK: - Generic POST

    /// POSTs a JSON body to a Supabase REST endpoint. Used by write
    /// operations like `saveUserProgram`. No response payload decoded —
    /// Supabase returns the inserted row but we ignore it for now.
    private static func post(table: String, body: [String: Any]) async throws {
        guard let url = URL(string: "\(config.restBase)/\(table)") else {
            throw ServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(await bearerToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")

        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await makeSession().data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw ServiceError.httpError(statusCode: -1, body: "No HTTP response")
        }
        guard (200...299).contains(http.statusCode) else {
            let resBody = String(data: data, encoding: .utf8) ?? "No body"
            throw ServiceError.httpError(statusCode: http.statusCode, body: resBody)
        }
    }

    // MARK: - Generic RPC

    /// Calls a Postgres function through PostgREST and decodes its result.
    private static func rpc<T: Decodable>(_ function: String, params: [String: Any]) async throws -> T {
        guard let url = URL(string: "\(config.restBase)/rpc/\(function)") else {
            throw ServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(await bearerToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: params)
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await makeSession().data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw ServiceError.httpError(statusCode: -1, body: "No HTTP response")
        }
        guard (200...299).contains(http.statusCode) else {
            let resBody = String(data: data, encoding: .utf8) ?? "No body"
            throw ServiceError.httpError(statusCode: http.statusCode, body: resBody)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw ServiceError.decodingFailed(error)
        }
    }

    // MARK: - Rehab progression (server rules)

    /// What the server's progression rules decided for one injury.
    struct ProgressionDecision: Decodable {
        let decision: String      // advance | hold | regress | resolve
        let fromPhase: String?
        let toPhase: String?
        let reason: String?

        enum CodingKeys: String, CodingKey {
            case decision, reason
            case fromPhase = "from_phase"
            case toPhase   = "to_phase"
        }

        var changedPhase: Bool { ["advance", "regress", "resolve"].contains(decision) }
    }

    /// Runs the progression rules for one injury (advance, hold, regress or
    /// resolve) from logged sessions, pain and daily check-ins, and records
    /// the decision. The database function refuses injuries that aren't the
    /// caller's own.
    static func applyProgression(userInjuryID: UUID) async throws -> ProgressionDecision {
        try await rpc("apply_progression", params: ["p_user_injury_id": userInjuryID.uuidString.lowercased()])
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
    /// Every column this struct decodes, for the fetch's `select`. Keep in
    /// step with `CodingKeys` below.
    static let selectColumns = [
        "exercise_id", "name", "primary_muscle", "secondary_muscles", "strength_tier",
        "movement_pattern", "equipment", "stability_score", "joint_load_score", "unilateral",
        "exercise_type", "is_prehab", "is_rehab", "video_url", "poster_url", "video_status",
        "injury_prevention_focus", "linked_injury_ids", "clinical_notes", "default_sets",
        "default_reps_or_duration", "cervical_load", "lumbar_load", "axial_compression",
        "shoulder_load", "impact_load", "stability_demand", "balance_complexity",
    ].joined(separator: ",")


    // DB column: exercise_id  — PK, format "EX0001".."EX1000"
    // Converted to a deterministic UUID via stableUUID() for in-app lookups.
    let exerciseId: String

    // DB column: name  — human-readable, e.g. "Back Squat"
    let name: String

    // DB column: primary_muscle  — singular muscle string, e.g. "quadriceps"
    // 26 distinct values. Drives muscle-group filtering in ExerciseFilterService.
    let primaryMuscle: String?
    let secondaryMuscles: String?          // comma-separated, same vocabulary as primary_muscle
    let strengthTier: Int?                 // strength_tier 1–4, nil for non-strength rows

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
    let unilateral: Bool?

    // DB column: exercise_type — "strength"|"prehab"|"rehab"|"mobility"|"isometric"|"plyometric"
    let exerciseType: String?

    // DB column: is_prehab — TRUE for activation/corrective/prevention exercises
    let isPrehab: Bool?

    // DB column: is_rehab — TRUE for therapeutic/diagnosis-specific exercises
    let isRehab: Bool?

    // DB columns: video_url / poster_url / video_status — AI demo clip (shown only when approved)
    let videoUrl: String?
    let posterUrl: String?
    let videoStatus: String?

    // DB column: injury_prevention_focus — body region this exercise targets (prehab/rehab)
    let injuryPreventionFocus: String?

    // DB column: linked_injury_ids — pipe-delimited injury IDs (e.g. "INJ001|INJ042")
    let linkedInjuryIds: String?

    // DB column: clinical_notes — protocol rationale and coaching cues
    let clinicalNotes: String?

    // DB column: default_sets — prescribed sets (prehab/rehab exercises)
    let defaultSets: Int?

    // DB column: default_reps_or_duration — e.g. "12 reps" or "45 sec hold"
    let defaultRepsOrDuration: String?

    // DB columns: 0-10 biomechanical stress scores. When populated these are
    // used directly; when NULL, toExercise() falls back to deriveBiomechanicalLoad().
    let cervicalLoad: Int?
    let lumbarLoad: Int?
    let axialCompression: Int?
    let shoulderLoad: Int?
    let impactLoad: Int?
    let stabilityDemand: Int?
    let balanceComplexity: Int?

    enum CodingKeys: String, CodingKey {
        case exerciseId            = "exercise_id"
        case name
        case primaryMuscle         = "primary_muscle"
        case secondaryMuscles      = "secondary_muscles"
        case strengthTier          = "strength_tier"
        case movementPattern       = "movement_pattern"
        case equipment
        case stabilityScore        = "stability_score"
        case jointLoadScore        = "joint_load_score"
        case unilateral
        case exerciseType          = "exercise_type"
        case isPrehab              = "is_prehab"
        case isRehab               = "is_rehab"
        case videoUrl              = "video_url"
        case posterUrl             = "poster_url"
        case videoStatus           = "video_status"
        case injuryPreventionFocus = "injury_prevention_focus"
        case linkedInjuryIds       = "linked_injury_ids"
        case clinicalNotes         = "clinical_notes"
        case defaultSets           = "default_sets"
        case defaultRepsOrDuration = "default_reps_or_duration"
        case cervicalLoad          = "cervical_load"
        case lumbarLoad            = "lumbar_load"
        case axialCompression      = "axial_compression"
        case shoulderLoad          = "shoulder_load"
        case impactLoad            = "impact_load"
        case stabilityDemand       = "stability_demand"
        case balanceComplexity     = "balance_complexity"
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
        if ["squat", "hinge", "push", "pull", "lunge", "carry", "gait_locomotion",
            "overhead_press", "vertical_push", "horizontal_push", "vertical_pull", "horizontal_pull", "row", "press"]
            .contains(lowerPattern) {
            tags.append("compound")
        }
        if ["rotation", "anti-rotation", "anti_rotation", "isometric_stability"].contains(lowerPattern) {
            tags.append("isolation")
        }
        if lowerPattern == "mobility" || lowerPattern == "rehab" {
            tags.append("isolation")
        }
        // The catalog's exercise_type is the authoritative word on holds and
        // jumps: "isometric_stability" is also the pattern of banded clamshells
        // and calf raises, so the pattern alone can't tell a plank from a rep.
        let type = (exerciseType ?? "").lowercased()
        let repsLower = (defaultRepsOrDuration ?? "").lowercased()
        let looksLikeHold = repsLower.contains("hold")
            || repsLower.range(of: #"^\s*\d+(\s*-\s*\d+)?\s*s(ec)?\b"#, options: .regularExpression) != nil
        if type == "isometric" || (lowerPattern == "isometric_stability" && looksLikeHold) {
            tags.append("isometric")
        }
        if type == "plyometric" {
            tags.append(contentsOf: ["plyometric", "explosive"])
        }

        // Use DB flags directly — these were set by the database cleanup scripts.
        // Fall back to pattern-based detection only if the columns are NULL
        // (i.e. exercises imported before the is_rehab/is_prehab columns existed).
        let lowerName = name.lowercased()
        let isRehab = self.isRehab
            ?? (lowerPattern == "rehab" || lowerPattern == "isometric_stability"
                || lowerName.contains("rehab"))
        let isPrehab = self.isPrehab
            ?? (lowerName.contains("prehab") || lowerName.contains("activation"))

        // Use DB biomechanical scores when populated; fall back to name/pattern
        // derivation only when columns are NULL (exercises not yet scored in DB).
        let bio: Exercise.BiomechanicalScores
        let hasDBScores = cervicalLoad != nil || lumbarLoad != nil || shoulderLoad != nil
        if hasDBScores {
            bio = Exercise.BiomechanicalScores(
                cervicalLoad:     cervicalLoad     ?? 0,
                lumbarLoad:       lumbarLoad       ?? 0,
                axialCompression: axialCompression ?? 0,
                stabilityDemand:  stabilityDemand  ?? 0,
                impactLoad:       impactLoad       ?? 0,
                shoulderLoad:     shoulderLoad     ?? 0,
                balanceComplexity: balanceComplexity ?? 0
            )
        } else {
            bio = Exercise.deriveBiomechanicalLoad(
                pattern: MovementPattern.from(pattern),
                jointLoadScore: jointLoad,
                stabilityScore: stability,
                unilateral: unilateral ?? false,
                equipment: equip,
                primaryMuscle: muscle,
                movementTags: tags,
                name: name
            )
        }

        return Exercise(
            id: SupabaseService.stableUUID(from: exerciseId),
            name: name,
            category: category,
            movementPattern: pattern.lowercased(),
            movementTags: tags,
            primaryMuscles: muscle.isEmpty ? [] : [muscle],
            secondaryMuscles: SupabaseService.splitMuscleList(secondaryMuscles),
            equipment: [equip],
            difficulty: difficulty,
            unilateral: unilateral ?? false,
            impactLevel: impact,
            spinalLoad: spinal,
            contraindications: [],
            injuryTags: [],
            // Only PT-approved AI clips are shown to users
            videoURL: videoStatus == "approved" ? (videoUrl ?? "") : "",
            isRehab: isRehab,
            isPrehab: isPrehab,
            injuryPreventionFocus: injuryPreventionFocus,
            linkedInjuryIds: linkedInjuryIds,
            clinicalNotes: clinicalNotes,
            strengthTier: strengthTier,
            cervicalLoad: bio.cervicalLoad,
            lumbarLoad: bio.lumbarLoad,
            axialCompression: bio.axialCompression,
            stabilityDemand: bio.stabilityDemand,
            impactLoad: bio.impactLoad,
            shoulderLoad: bio.shoulderLoad,
            balanceComplexity: bio.balanceComplexity,
            sourceId: exerciseId,
            exerciseType: exerciseType?.lowercased(),
            defaultSets: defaultSets,
            defaultReps: defaultRepsOrDuration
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
/// One row of `rehab_protocols`: what a PT prescribes for a diagnosis in a
/// given phase. `exerciseNames[i]` is dosed by `setRepPrescription[i]`
/// ("3×10 RPE 2", "5×10 s RPE 3", "30 s each RPE 1").
struct SupabaseRehabProtocol: Decodable {
    let protocolId: String
    let catalogId: String
    let rehabPhase: String
    let exerciseNames: [String]
    let setRepPrescription: [String]?
    let weeksTypical: Int?

    enum CodingKeys: String, CodingKey {
        case protocolId = "protocol_id"
        case catalogId = "catalog_id"
        case rehabPhase = "rehab_phase"
        case exerciseNames = "exercise_names"
        case setRepPrescription = "set_rep_prescription"
        case weeksTypical = "weeks_typical"
    }

    /// Sets and reps for the i-th exercise, parsed from the protocol's own
    /// wording. "3×10 RPE 2" → 3 × "10"; "5×10 s RPE 3" → 5 × "10 sec";
    /// "30 s each RPE 1" → 1 × "30 sec each". Nil when nothing is written.
    func prescription(at index: Int) -> (sets: Int, reps: String, rpe: Int?)? {
        guard let raw = setRepPrescription?[safe: index]?.trimmingCharacters(in: .whitespaces), !raw.isEmpty else {
            return nil
        }
        var text = raw
        var rpe: Int?
        if let range = text.range(of: #"\s*RPE\s*(\d+)\s*$"#, options: [.regularExpression, .caseInsensitive]) {
            let digits = text[range].filter(\.isNumber)
            rpe = Int(digits)
            text.removeSubrange(range)
        }
        let parts = text.split(separator: "×", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count == 2, let sets = Int(parts[0]), sets > 0 {
            return (sets, WorkoutGenerator.normalizeReps(parts[1]), rpe)
        }
        return (1, WorkoutGenerator.normalizeReps(text), rpe)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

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

    // DB column: region_key  — the app's region vocabulary (knee, lower_back,
    // neck …), added by migration 20261020_injury_rule_bridge. This is what
    // lets a user's injury find the INJ rows that key the rule tables.
    let regionKey: String?

    // DB column: severity_level  — 1 mild / 2 moderate / 3 severe when the
    // diagnosis name implies one ("Grade 2", "(Mild)"); nil = any severity.
    let severityLevel: Int?

    // DB column: catalog_id  — injury_catalog diagnosis (e.g. KNEE_ACL) when
    // the row describes one, so a picked diagnosis matches exactly.
    let catalogId: String?

    enum CodingKeys: String, CodingKey {
        case injuryId = "injury_id"
        case injuryName = "injury_name"
        case side
        case bodyRegion = "body_region"
        case restrictedMovements = "restricted_movements"
        case loadTolerance = "load_tolerance"
        case stabilityTolerance = "stability_tolerance"
        case clinicalNotes = "clinical_notes"
        case regionKey = "region_key"
        case severityLevel = "severity_level"
        case catalogId = "catalog_id"
    }

    /// Region in the app's vocabulary. Falls back to the legacy `body_region`
    /// mapping for a database that has not run the bridge migration.
    var resolvedRegionKey: String? {
        if let regionKey, !regionKey.isEmpty { return regionKey }
        switch bodyRegion?.lowercased() {
        case "spine":       return "lower_back"
        case "cervical":    return "neck"
        case "foot_ankle":  return "ankle"
        case "abdominal":   return "core"
        case let other?:    return other
        case nil:           return nil
        }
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

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseProgression — `progressions` table
// ═══════════════════════════════════════════════════════════════════════════
//
// Each row describes how to make a base exercise easier ("regression") or
// harder ("progression") for a given injury: a name such as "Back Squat –
// Reduce to Bodyweight Only", the clinical rationale, and the direction of
// the load and stability change. The rows name variants, not other catalog
// exercises, so they are applied as coaching instructions on the base lift.
//
// Columns: prog_id, type, name, base_exercise_id, injury_id,
//          clinical_rationale, load_change, stability_change,
//          typical_timeline_weeks

struct SupabaseProgression: Decodable {
    let progId: String
    let type: String                // "regression" | "progression"
    let name: String
    let baseExerciseId: String
    let injuryId: String?
    let clinicalRationale: String?
    let loadChange: Int?
    let stabilityChange: Int?
    let typicalTimelineWeeks: String?

    enum CodingKeys: String, CodingKey {
        case progId               = "prog_id"
        case type
        case name
        case baseExerciseId       = "base_exercise_id"
        case injuryId             = "injury_id"
        case clinicalRationale    = "clinical_rationale"
        case loadChange           = "load_change"
        case stabilityChange      = "stability_change"
        case typicalTimelineWeeks = "typical_timeline_weeks"
    }

    var isRegression: Bool { type.lowercased() == "regression" }

    /// "Back Squat – Reduce to Bodyweight Only" → "Reduce to bodyweight only"
    var instruction: String {
        let parts = name.components(separatedBy: " – ")
        let tail = parts.count > 1 ? parts.dropFirst().joined(separator: " – ") : name
        return tail.prefix(1).uppercased() + tail.dropFirst()
    }
}

// ═══════════════════════════════════════════════════════════════════════════
// SupabasePrehabExercise — `prehab_exercises` table
// ═══════════════════════════════════════════════════════════════════════════
//
// Curated activation/prehab exercises. Used when building Mobility &
// Prehab programs or warmups before higher-intensity sessions.

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseRehabExercise — `rehab_exercises` table
// ═══════════════════════════════════════════════════════════════════════════
//
// Diagnosis-specific therapeutic exercises kept entirely separate from the
// strength/prehab catalog. Only fetched when the user has an active injury.

struct SupabaseRehabExercise: Decodable {
    let rehabExerciseId:    String           // rehab_exercise_id (PK) e.g. "REHAB_CERV_001"
    let name:               String
    let bodyRegion:         String           // "cervical" | "knee" | "shoulder" | "lumbar" | etc.
    let rehabPhase:         String           // "acute" | "subacute" | "return_to_function" | "return_to_sport"
    let linkedInjuryIds:    String?          // pipe-delimited e.g. "INJ001|INJ042"
    let movementPattern:    String?          // "isometric_stability" | "mobility" | "rehab"
    let primaryMuscle:      String?
    let secondaryMuscles:   String?
    let equipment:          String?
    let sets:               Int?
    let repsOrDuration:     String?          // "10 reps" | "45 sec"
    let frequency:          String?
    let cervicalLoad:       Int?             // 0-10
    let lumbarLoad:         Int?             // 0-10
    let shoulderLoad:       Int?             // 0-10
    let impactLoad:         Int?             // 0-10
    let clinicalNotes:      String?
    let isPrehab:           Bool?            // TRUE if also useful as prehab

    enum CodingKeys: String, CodingKey {
        case rehabExerciseId = "rehab_exercise_id"
        case name
        case bodyRegion      = "body_region"
        case rehabPhase      = "rehab_phase"
        case linkedInjuryIds = "linked_injury_ids"
        case movementPattern = "movement_pattern"
        case primaryMuscle   = "primary_muscle"
        case secondaryMuscles = "secondary_muscles"
        case equipment
        case sets
        case repsOrDuration  = "reps_or_duration"
        case frequency
        case cervicalLoad    = "cervical_load"
        case lumbarLoad      = "lumbar_load"
        case shoulderLoad    = "shoulder_load"
        case impactLoad      = "impact_load"
        case clinicalNotes   = "clinical_notes"
        case isPrehab        = "is_prehab"
    }

    /// Converts to an `Exercise` with all rehab-specific fields populated.
    func toExercise() -> Exercise {
        let repsLower = (repsOrDuration ?? "").lowercased()
        let looksLikeHold = repsLower.contains("hold")
            || repsLower.range(of: #"^\s*\d+(\s*-\s*\d+)?\s*s(ec)?\b"#, options: .regularExpression) != nil
        var tags = ["rehab", "therapeutic", rehabPhase]
        if (movementPattern ?? "").lowercased().contains("isometric") && looksLikeHold {
            tags.append("isometric")
        }
        return Exercise(
            id: SupabaseService.stableUUID(from: rehabExerciseId),
            name: name,
            category: "Rehab",
            movementPattern: movementPattern ?? "rehab",
            movementTags: tags,
            primaryMuscles: primaryMuscle.map { [$0] } ?? [],
            secondaryMuscles: SupabaseService.splitMuscleList(secondaryMuscles),
            equipment: [equipment ?? "Bodyweight"],
            difficulty: rehabPhase == "acute" ? "Beginner" : "Intermediate",
            unilateral: false,
            impactLevel: (impactLoad ?? 0) <= 2 ? "Low" : "Moderate",
            spinalLoad: (lumbarLoad ?? 0) <= 2 ? "Low" : "Moderate",
            contraindications: [],
            injuryTags: [],
            videoURL: "",
            isRehab: true,
            isPrehab: isPrehab ?? false,
            injuryPreventionFocus: bodyRegion,
            linkedInjuryIds: linkedInjuryIds,
            clinicalNotes: clinicalNotes,
            cervicalLoad: cervicalLoad ?? 0,
            lumbarLoad: lumbarLoad ?? 0,
            axialCompression: 0,
            stabilityDemand: 0,
            impactLoad: impactLoad ?? 0,
            shoulderLoad: shoulderLoad ?? 0,
            balanceComplexity: 0,
            sourceId: rehabExerciseId,
            exerciseType: "rehab",
            defaultSets: sets,
            defaultReps: repsOrDuration
        )
    }
}

struct SupabasePrehabExercise: Decodable {
    let prehabId:              String           // prehab_id (PK)
    let name:                  String
    let targetStructure:       String?          // target_structure
    let injuryPreventionFocus: String?          // injury_prevention_focus
    let linkedInjuryIds:       String?          // linked_injury_ids (comma or pipe-delimited)
    let sets:                  Int?             // default sets
    let repsOrDuration:        String?          // reps_or_duration (e.g. "12" or "30s")
    let frequency:             String?          // e.g. "daily" | "3x/week"
    let clinicalNotes:         String?          // clinical_notes

    enum CodingKeys: String, CodingKey {
        case prehabId              = "prehab_id"
        case name
        case targetStructure       = "target_structure"
        case injuryPreventionFocus = "injury_prevention_focus"
        case linkedInjuryIds       = "linked_injury_ids"
        case sets
        case repsOrDuration        = "reps_or_duration"
        case frequency
        case clinicalNotes         = "clinical_notes"
    }
}

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseAICacheEntry — `ai_contraindication_cache` table
// ═══════════════════════════════════════════════════════════════════════════
//
// Cached OpenAI responses. Keyed by SHA-256 hash of the normalized
// prompt so identical inputs hit the cache and avoid model calls.

// ═══════════════════════════════════════════════════════════════════════════
// SupabaseUserInjury — `user_injuries` table
// One row per injury the user has reported. RLS-gated to the owning user.
// ═══════════════════════════════════════════════════════════════════════════
struct SupabaseUserInjury: Codable {
    let id: String
    let userId: String
    let catalogId: String?
    let bodyPart: String
    let severity: String
    let side: String
    let name: String?
    let notes: String?
    let painScore: Int?
    let isActive: Bool
    let dateReported: String
    let symptoms: [String]?
    /// Set by the server's progression rules (acute → subacute → …).
    let rehabPhase: String?

    enum CodingKeys: String, CodingKey {
        case id, severity, side, notes, name, symptoms
        case userId       = "user_id"
        case catalogId    = "catalog_id"
        case bodyPart     = "body_part"
        case painScore    = "pain_score"
        case isActive     = "is_active"
        case dateReported = "date_reported"
        case rehabPhase   = "rehab_phase"
    }

    func toInjury() -> Injury {
        let bp = BodyPart(rawValue: bodyPart) ?? .lowerBack
        let sev = Severity(rawValue: severity) ?? .mild
        let sd = SupabaseService.side(fromServer: side)
        let date = ISO8601DateFormatter().date(from: dateReported) ?? Date()
        return Injury(
            id: UUID(uuidString: id) ?? UUID(),
            name: name ?? bp.displayName,
            bodyPart: bp,
            side: sd,
            severity: sev,
            notes: notes,
            isActive: isActive,
            dateReported: date,
            painScore: painScore,
            catalogId: catalogId,
            // The server's phase wins over the pain-and-age estimate
            phaseOverride: rehabPhase.flatMap(RehabPhase.init(serverValue:)),
            symptoms: (symptoms ?? []).compactMap(InjurySymptom.init(rawValue:))
        )
    }
}

/// `user_flare_ups` row.
struct SupabaseFlareUp: Decodable {
    let id: String
    let userInjuryId: String?
    let injuryName: String?
    let exerciseUuid: String
    let exerciseName: String
    let primaryMuscles: [String]?
    let secondaryMuscles: [String]?
    let painLevel: Int
    let workoutId: String?
    let reportedAt: String
    let note: String?
    let clearedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, note
        case userInjuryId     = "user_injury_id"
        case injuryName       = "injury_name"
        case exerciseUuid     = "exercise_uuid"
        case exerciseName     = "exercise_name"
        case primaryMuscles   = "primary_muscles"
        case secondaryMuscles = "secondary_muscles"
        case painLevel        = "pain_level"
        case workoutId        = "workout_id"
        case reportedAt       = "reported_at"
        case clearedAt        = "cleared_at"
    }

    func toFlareUp() -> FlareUp? {
        guard let flareID = UUID(uuidString: id), let exerciseID = UUID(uuidString: exerciseUuid) else { return nil }
        let iso = ISO8601DateFormatter()
        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let reported = iso.date(from: reportedAt) ?? isoFractional.date(from: reportedAt) ?? Date()
        // The stored muscles are what the rule runs on, so rebuild from them
        let exercise = Exercise(
            id: exerciseID,
            name: exerciseName,
            primaryMuscles: primaryMuscles ?? [],
            secondaryMuscles: secondaryMuscles ?? []
        )
        var flare = FlareUp(
            id: flareID,
            injuryId: userInjuryId.flatMap(UUID.init(uuidString:)),
            injuryName: injuryName ?? "injury",
            exercise: exercise,
            painLevel: painLevel,
            workoutId: workoutId.flatMap(UUID.init(uuidString:)),
            reportedAt: reported,
            note: note
        )
        if let cleared = clearedAt { flare.clearedAt = iso.date(from: cleared) ?? isoFractional.date(from: cleared) }
        return flare
    }
}

struct SupabaseAICacheEntry: Decodable {
    let promptHash: String
    let response: AICacheResponse
    let model: String?
    let tokensUsed: Int?
    let createdAt: String?
    let expiresAt: String?
}

/// Wraps the cached AI response. Decoded as raw JSON via Data so callers
/// can re-decode into their domain type (e.g. `OpenAIProgramResponse`).
struct AICacheResponse: Decodable {
    let raw: Data

    init(from decoder: Decoder) throws {
        // The Supabase column is jsonb — we re-serialize it back to Data
        // so the caller's domain decoder can pick it up.
        let container = try decoder.singleValueContainer()
        if let object = try? container.decode([String: AnyCodable].self) {
            self.raw = (try? JSONEncoder().encode(object)) ?? Data()
        } else if let array = try? container.decode([AnyCodable].self) {
            self.raw = (try? JSONEncoder().encode(array)) ?? Data()
        } else {
            self.raw = Data()
        }
    }
}

/// Tiny type-erased Codable used by `AICacheResponse` to round-trip
/// arbitrary JSON without losing structure.
struct AnyCodable: Codable {
    let value: Any

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self)         { value = b }
        else if let i = try? c.decode(Int.self)     { value = i }
        else if let d = try? c.decode(Double.self)  { value = d }
        else if let s = try? c.decode(String.self)  { value = s }
        else if let a = try? c.decode([AnyCodable].self) { value = a.map(\.value) }
        else if let o = try? c.decode([String: AnyCodable].self) {
            value = o.mapValues(\.value)
        } else { value = NSNull() }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch value {
        case let b as Bool:   try c.encode(b)
        case let i as Int:    try c.encode(i)
        case let d as Double: try c.encode(d)
        case let s as String: try c.encode(s)
        case let a as [Any]:  try c.encode(a.map { AnyCodable(wrapping: $0) })
        case let o as [String: Any]:
            try c.encode(o.mapValues { AnyCodable(wrapping: $0) })
        default: try c.encodeNil()
        }
    }

    private init(wrapping value: Any) { self.value = value }
}
