import Foundation

struct Exercise: Codable, Identifiable, Equatable, Hashable {
    let id: UUID
    var name: String
    var category: String
    var movementPattern: String
    var movementTags: [String]
    var primaryMuscles: [String]
    var secondaryMuscles: [String]
    var equipment: [String]
    var difficulty: String
    var unilateral: Bool
    var impactLevel: String
    var spinalLoad: String
    var contraindications: [String]
    var injuryTags: [String]
    var videoURL: String
    var isRehab: Bool
    var isPrehab: Bool
    var injuryPreventionFocus: String?  // body region this exercise targets (from DB)
    var linkedInjuryIds: String?         // pipe-delimited injury IDs (e.g. "INJ001|INJ042")
    var clinicalNotes: String?           // protocol rationale and coaching cues
    /// The catalog's own text id (e.g. "EX0412"). `id` is a stable UUID derived
    /// from it; the server's log tables key on this original value.
    var sourceId: String?

    /// Strength selection tier from the catalog (`exercises.strength_tier`):
    /// 1 primary compound, 2 secondary compound, 3 loaded accessory /
    /// bodyweight compound, 4 bodyweight regression. nil = not strength work
    /// or unscored — see `effectiveStrengthTier` for the derived fallback.
    var strengthTier: Int?

    /// Catalog `exercise_type`: strength, rehab, prehab, isometric, mobility,
    /// plyometric. nil for rows built in the app.
    var exerciseType: String?

    /// The catalog's own prescription for therapeutic rows ("3 × 45s",
    /// "15 reps, 3 s lower"). The generator uses these for rehab, prehab and
    /// isometric work instead of a generic hold.
    var defaultSets: Int?
    var defaultReps: String?

    // MARK: - Biomechanical Stress Profile (0-10 clinical scale)
    //
    // Populated by SupabaseService.toExercise() via deriveBiomechanicalLoad()
    // using movement pattern, joint/stability scores, equipment, and load
    // characteristics. Default 0 = unscored (mock/supplemental exercises),
    // treated as "no signal" by tolerance checks rather than "safe".

    /// Cervical spine compressive/shearing load.
    /// High: loaded overhead pressing, front-rack positions, heavy carries.
    var cervicalLoad: Int

    /// Lumbar spine load (compression + shear + erector demand).
    /// High: deadlifts, loaded squats, standing OHP, bent-over rows.
    var lumbarLoad: Int

    /// Axial compressive load through the spine.
    /// High: any loaded standing or overhead movement.
    var axialCompression: Int

    /// Neuromuscular control demand (separate from MovementProfile 1-3 scale).
    /// High: single-leg, free-weight standing, unstable surfaces.
    var stabilityDemand: Int

    /// Ground reaction force / joint impact.
    /// High: plyometrics, jumping, running, drop landings.
    var impactLoad: Int

    /// Glenohumeral (shoulder) joint stress.
    /// High: overhead pressing, behind-the-neck, full-ROM benching.
    var shoulderLoad: Int

    /// Coordinative / skill complexity.
    /// High: olympic lifts, single-leg variations, BOSU/unstable work.
    var balanceComplexity: Int

    init(
        id: UUID = UUID(),
        name: String,
        category: String = "",
        movementPattern: String = "",
        movementTags: [String] = [],
        primaryMuscles: [String] = [],
        secondaryMuscles: [String] = [],
        equipment: [String] = ["Bodyweight"],
        difficulty: String = "Beginner",
        unilateral: Bool = false,
        impactLevel: String = "Low",
        spinalLoad: String = "Low",
        contraindications: [String] = [],
        injuryTags: [String] = [],
        videoURL: String = "",
        isRehab: Bool = false,
        isPrehab: Bool = false,
        injuryPreventionFocus: String? = nil,
        linkedInjuryIds: String? = nil,
        clinicalNotes: String? = nil,
        strengthTier: Int? = nil,
        cervicalLoad: Int = 0,
        lumbarLoad: Int = 0,
        axialCompression: Int = 0,
        stabilityDemand: Int = 0,
        impactLoad: Int = 0,
        shoulderLoad: Int = 0,
        balanceComplexity: Int = 0,
        sourceId: String? = nil,
        exerciseType: String? = nil,
        defaultSets: Int? = nil,
        defaultReps: String? = nil
    ) {
        self.id = id
        self.name = name
        self.exerciseType = exerciseType
        self.defaultSets = defaultSets
        self.defaultReps = defaultReps
        self.category = category
        self.movementPattern = movementPattern
        self.movementTags = movementTags
        self.primaryMuscles = primaryMuscles
        self.secondaryMuscles = secondaryMuscles
        self.equipment = equipment
        self.difficulty = difficulty
        self.unilateral = unilateral
        self.impactLevel = impactLevel
        self.spinalLoad = spinalLoad
        self.contraindications = contraindications
        self.injuryTags = injuryTags
        self.videoURL = videoURL
        self.isRehab = isRehab
        self.isPrehab = isPrehab
        self.injuryPreventionFocus = injuryPreventionFocus
        self.linkedInjuryIds = linkedInjuryIds
        self.clinicalNotes = clinicalNotes
        self.strengthTier = strengthTier
        self.cervicalLoad = cervicalLoad
        self.lumbarLoad = lumbarLoad
        self.axialCompression = axialCompression
        self.stabilityDemand = stabilityDemand
        self.impactLoad = impactLoad
        self.shoulderLoad = shoulderLoad
        self.balanceComplexity = balanceComplexity
        self.sourceId = sourceId
    }

    // MARK: - Codable (backward-compatible decoding)

    /// Custom init handles JSON missing the new biomechanical fields
    /// (e.g. older cached payloads) by defaulting them to 0.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.name = try c.decode(String.self, forKey: .name)
        self.category = try c.decodeIfPresent(String.self, forKey: .category) ?? ""
        self.movementPattern = try c.decodeIfPresent(String.self, forKey: .movementPattern) ?? ""
        self.movementTags = try c.decodeIfPresent([String].self, forKey: .movementTags) ?? []
        self.primaryMuscles = try c.decodeIfPresent([String].self, forKey: .primaryMuscles) ?? []
        self.secondaryMuscles = try c.decodeIfPresent([String].self, forKey: .secondaryMuscles) ?? []
        self.equipment = try c.decodeIfPresent([String].self, forKey: .equipment) ?? ["Bodyweight"]
        self.difficulty = try c.decodeIfPresent(String.self, forKey: .difficulty) ?? "Beginner"
        self.unilateral = try c.decodeIfPresent(Bool.self, forKey: .unilateral) ?? false
        self.impactLevel = try c.decodeIfPresent(String.self, forKey: .impactLevel) ?? "Low"
        self.spinalLoad = try c.decodeIfPresent(String.self, forKey: .spinalLoad) ?? "Low"
        self.contraindications = try c.decodeIfPresent([String].self, forKey: .contraindications) ?? []
        self.injuryTags = try c.decodeIfPresent([String].self, forKey: .injuryTags) ?? []
        self.videoURL = try c.decodeIfPresent(String.self, forKey: .videoURL) ?? ""
        self.isRehab = try c.decodeIfPresent(Bool.self, forKey: .isRehab) ?? false
        self.isPrehab = try c.decodeIfPresent(Bool.self, forKey: .isPrehab) ?? false
        self.injuryPreventionFocus = try c.decodeIfPresent(String.self, forKey: .injuryPreventionFocus)
        self.linkedInjuryIds = try c.decodeIfPresent(String.self, forKey: .linkedInjuryIds)
        self.clinicalNotes = try c.decodeIfPresent(String.self, forKey: .clinicalNotes)
        self.strengthTier = try c.decodeIfPresent(Int.self, forKey: .strengthTier)
        self.cervicalLoad = try c.decodeIfPresent(Int.self, forKey: .cervicalLoad) ?? 0
        self.lumbarLoad = try c.decodeIfPresent(Int.self, forKey: .lumbarLoad) ?? 0
        self.axialCompression = try c.decodeIfPresent(Int.self, forKey: .axialCompression) ?? 0
        self.stabilityDemand = try c.decodeIfPresent(Int.self, forKey: .stabilityDemand) ?? 0
        self.impactLoad = try c.decodeIfPresent(Int.self, forKey: .impactLoad) ?? 0
        self.shoulderLoad = try c.decodeIfPresent(Int.self, forKey: .shoulderLoad) ?? 0
        self.balanceComplexity = try c.decodeIfPresent(Int.self, forKey: .balanceComplexity) ?? 0
        self.sourceId = try c.decodeIfPresent(String.self, forKey: .sourceId)
        self.exerciseType = try c.decodeIfPresent(String.self, forKey: .exerciseType)
        self.defaultSets = try c.decodeIfPresent(Int.self, forKey: .defaultSets)
        self.defaultReps = try c.decodeIfPresent(String.self, forKey: .defaultReps)
    }
    
    // MARK: - Typed Relationships
    
    /// The movement pattern as a typed enum.
    var pattern: MovementPattern {
        MovementPattern.from(movementPattern)
    }

    /// Tier used for strength-day ordering. Uses the catalog value when
    /// present; otherwise derives one so AI-generated / legacy rows still
    /// rank sensibly: barbell or trap-bar multi-joint → 1, other loaded
    /// multi-joint → 2, loaded isolation or bodyweight compound → 3,
    /// bodyweight/band regressions → 4. Rehab, prehab and mobility → 5
    /// (sorts last; they are never strength picks).
    var effectiveStrengthTier: Int {
        if let strengthTier { return strengthTier }
        if isRehab || isPrehab || pattern == .rehab || pattern == .mobility { return 5 }
        let equip = equipment.map { $0.lowercased() }
        let barbell = equip.contains { $0.contains("barbell") || $0.contains("trap bar") || $0.contains("trap_bar") }
        let loaded = barbell || equip.contains {
            $0.contains("dumbbell") || $0.contains("kettlebell") || $0.contains("machine")
            || $0.contains("cable") || $0.contains("landmine") || $0.contains("sled") || $0.contains("pull_up_bar")
        }
        let multiJoint = [MovementPattern.squat, .hinge, .push, .pull, .lunge].contains(pattern)
        if barbell && multiJoint { return 1 }
        if loaded && multiJoint { return 2 }
        if loaded || multiJoint { return 3 }
        return 4
    }
    
    /// Primary muscles resolved to typed MuscleGroup values.
    /// Maps the granular JSON muscle names (e.g. "Anterior Deltoid") to their
    /// canonical MuscleGroup (e.g. .shoulders).
    var primaryMuscleGroups: [MuscleGroup] {
        let groups = primaryMuscles.compactMap { MuscleGroup.from($0) }
        return Array(Set(groups)).sorted { $0.displayName < $1.displayName }
    }
    
    /// Secondary muscles resolved to typed MuscleGroup values.
    var secondaryMuscleGroups: [MuscleGroup] {
        let groups = secondaryMuscles.compactMap { MuscleGroup.from($0) }
        return Array(Set(groups)).sorted { $0.displayName < $1.displayName }
    }
    
    /// All muscle groups involved (primary + secondary), deduplicated.
    var allMuscleGroups: [MuscleGroup] {
        let all = Set(primaryMuscleGroups + secondaryMuscleGroups)
        return Array(all).sorted { $0.displayName < $1.displayName }
    }
    
    /// Body regions on the front diagram that this exercise targets.
    var frontBodyParts: [BodyPart] {
        let parts = allMuscleGroups.flatMap(\.frontBodyParts)
        return Array(Set(parts))
    }
    
    /// Body regions on the back diagram that this exercise targets.
    var backBodyParts: [BodyPart] {
        let parts = allMuscleGroups.flatMap(\.backBodyParts)
        return Array(Set(parts))
    }
    
    /// Whether this exercise is a compound movement.
    var isCompound: Bool { movementTags.contains("compound") }
    
    /// Whether this exercise is an isolation movement.
    var isIsolation: Bool { movementTags.contains("isolation") }
    
    /// Whether this exercise is isometric (static hold).
    var isIsometric: Bool { movementTags.contains("isometric") }

    /// Rehab, prehab or mobility work: prescribed for the injury rather than
    /// for strength, so it keeps its own dose and is exempt from strength rules.
    var isTherapeutic: Bool {
        isRehab || isPrehab || pattern == .rehab || pattern == .mobility
    }

    /// "cable_machine" → "Cable Machine" for labels. The catalog stores
    /// equipment as lowercase snake_case tokens.
    static func displayEquipment(_ token: String) -> String {
        token.replacingOccurrences(of: "_", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }

    // MARK: - Biomechanical Load Derivation

    /// 0-10 biomechanical scores derived from movement pattern, equipment,
    /// and Supabase load/stability scores. Source of truth for the rules
    /// engine until per-exercise columns are populated in the database.
    ///
    /// Clinical references:
    /// - Cervical/lumbar load: Cholewicki & McGill (Spine, 1996); McGill (2010)
    /// - Axial compression: Schoenfeld (J Strength Cond Res, 2010)
    /// - Shoulder load: Reinold et al. (JOSPT, 2009) on overhead pressing
    /// - Balance complexity: Behm & Anderson (Sports Med, 2006)
    struct BiomechanicalScores {
        let cervicalLoad: Int
        let lumbarLoad: Int
        let axialCompression: Int
        let stabilityDemand: Int
        let impactLoad: Int
        let shoulderLoad: Int
        let balanceComplexity: Int
    }

    static func deriveBiomechanicalLoad(
        pattern: MovementPattern,
        jointLoadScore: Int,    // 1-3 from Supabase joint_load_score
        stabilityScore: Int,    // 1-3 from Supabase stability_score
        unilateral: Bool,
        equipment: String,
        primaryMuscle: String,
        movementTags: [String] = [],
        name: String = ""
    ) -> BiomechanicalScores {
        let equip = equipment.lowercased()
        let muscle = primaryMuscle.lowercased()
        let n = name.lowercased()
        let tags = Set(movementTags.map { $0.lowercased() })

        let isOverhead = n.contains("overhead") || tags.contains("overhead")
            || (n.contains("press") && (n.contains("shoulder") || n.contains("military") || n.contains("push")))
            || n.contains("jerk") || n.contains("snatch") || n.contains("handstand") || n.contains("thruster")
        let isLoadedCarry = pattern == .core && (n.contains("carry") || n.contains("farmer"))
        let isFrontRack = n.contains("front squat") || n.contains("front rack") || n.contains("clean")
        let isBackSquat = pattern == .squat && (n.contains("back squat") || equip.contains("barbell"))
        let isDeadlift = pattern == .hinge && (n.contains("deadlift") || n.contains("rdl"))
        let isBentRow = pattern == .pull && (n.contains("bent") || n.contains("barbell row"))
        let isPlyo = tags.contains("plyometric") || tags.contains("explosive")
            || tags.contains("ballistic") || tags.contains("jumping")
        let isMachine = equip.contains("machine") || equip.contains("smith") || tags.contains("machine")
        let isSeated = n.contains("seated") || n.contains("supine") || n.contains("prone") || n.contains("lying")
        let isLowerBodyMuscle = ["quadriceps", "hamstrings", "glutes", "calves", "tibialis", "adductors", "abductors"]
            .contains(where: { muscle.contains($0) })

        // CERVICAL LOAD — overhead/front-loaded/heavy axial movements
        let cervical: Int
        if isOverhead { cervical = unilateral ? 7 : 9 }
        else if isFrontRack { cervical = 8 }
        else if isBackSquat { cervical = 6 }
        else if isLoadedCarry { cervical = 6 }
        else if isDeadlift { cervical = 4 }
        else if pattern == .push && !isSeated { cervical = 3 }
        else if isLowerBodyMuscle && isSeated { cervical = 0 }
        else { cervical = max(0, jointLoadScore - 1) }

        // LUMBAR LOAD — anything that loads the spine through hip hinge / standing
        let lumbar: Int
        if isDeadlift { lumbar = 9 }
        else if isBackSquat { lumbar = 8 }
        else if isFrontRack { lumbar = 7 }
        else if isBentRow { lumbar = 7 }
        else if isOverhead && !isSeated { lumbar = 7 }
        else if isLoadedCarry { lumbar = 6 }
        else if pattern == .hinge { lumbar = 5 }
        else if pattern == .squat && !isMachine { lumbar = 5 }
        else if isMachine || isSeated { lumbar = 1 }
        else { lumbar = jointLoadScore * 2 }

        // AXIAL COMPRESSION — compressive load through vertebral column
        let axial: Int
        if isOverhead && !isSeated { axial = 9 }
        else if isBackSquat || isFrontRack { axial = 9 }
        else if isDeadlift { axial = 8 }
        else if isLoadedCarry { axial = 8 }
        else if pattern == .squat && !isMachine { axial = 6 }
        else if pattern == .push && !isSeated { axial = 5 }
        else if isMachine || isSeated { axial = 1 }
        else { axial = jointLoadScore * 2 + 1 }

        // STABILITY DEMAND — neuromuscular control on 0-10
        let stability: Int
        if unilateral && !isMachine { stability = 8 }
        else if isOverhead && !isSeated { stability = 7 }
        else if isFrontRack { stability = 8 }
        else if isMachine { stability = max(0, stabilityScore - 1) }
        else { stability = min(10, stabilityScore * 3) }

        // IMPACT LOAD — ground reaction / joint impact
        let impact: Int
        if isPlyo { impact = 9 }
        else if n.contains("jump") || n.contains("hop") || n.contains("box") { impact = 8 }
        else if n.contains("sprint") || n.contains("run") { impact = 7 }
        else if isSeated || equip.contains("bodyweight") && pattern == .mobility { impact = 0 }
        else if pattern == .rehab || pattern == .mobility { impact = 1 }
        else { impact = jointLoadScore * 2 }

        // SHOULDER LOAD — glenohumeral stress
        let shoulder: Int
        if isOverhead { shoulder = unilateral ? 8 : 9 }
        else if n.contains("behind") && n.contains("neck") { shoulder = 10 }
        else if pattern == .push && (n.contains("bench") || n.contains("dip")) { shoulder = 6 }
        else if pattern == .pull && (n.contains("pull-up") || n.contains("pullup") || n.contains("chin")) { shoulder = 6 }
        else if isBentRow { shoulder = 5 }
        else if pattern == .push || pattern == .pull { shoulder = 4 }
        else if isLowerBodyMuscle { shoulder = 0 }
        else { shoulder = max(0, jointLoadScore - 1) }

        // BALANCE COMPLEXITY — coordinative demand
        let balance: Int
        if n.contains("snatch") || n.contains("clean") || n.contains("jerk") { balance = 9 }
        else if unilateral && (pattern == .squat || pattern == .lunge) { balance = 8 }
        else if unilateral { balance = 6 }
        else if isOverhead { balance = 6 }
        else if isMachine || isSeated { balance = 1 }
        else { balance = stabilityScore * 2 }

        return BiomechanicalScores(
            cervicalLoad: min(10, cervical),
            lumbarLoad: min(10, lumbar),
            axialCompression: min(10, axial),
            stabilityDemand: min(10, stability),
            impactLoad: min(10, impact),
            shoulderLoad: min(10, shoulder),
            balanceComplexity: min(10, balance)
        )
    }
}
