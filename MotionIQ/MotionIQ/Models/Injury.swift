import Foundation

struct Injury: Codable, Identifiable, Equatable, Hashable {
    let id: UUID
    var name: String
    var bodyPart: BodyPart
    var side: Side
    var severity: Severity
    var notes: String?
    var isActive: Bool
    var dateReported: Date
    /// Current pain level 0–10 reported by the user. nil = not yet logged.
    /// Feeds RehabPhaseEngine to gate exercise phase more accurately than
    /// severity + weeks-since-onset alone.
    var painScore: Int?
    /// Links this injury to injury_catalog for protocol lookups and auto-seeded contraindications.
    /// e.g. "CERV_C6", "KNEE_PAIN", "LUMB_L4L5"
    var catalogId: String?
    /// Milestone IDs the user has self-reported as cleared. Used by RehabPhaseEngine
    /// to gate advancement to the next rehab phase.
    var clearedMilestones: [String]
    /// Manual phase override — lets the user advance or hold against the engine's recommendation.
    /// Persisted so the override survives app restarts.
    var phaseOverride: RehabPhase?
    /// What the person reported feeling when they added the injury.
    var symptoms: [InjurySymptom]

    init(
        id: UUID = UUID(),
        name: String = "",
        bodyPart: BodyPart,
        side: Side = .center,
        severity: Severity = .mild,
        notes: String? = nil,
        isActive: Bool = true,
        dateReported: Date = Date(),
        painScore: Int? = nil,
        catalogId: String? = nil,
        clearedMilestones: [String] = [],
        phaseOverride: RehabPhase? = nil,
        symptoms: [InjurySymptom] = []
    ) {
        self.id = id
        self.name = name
        self.bodyPart = bodyPart
        self.side = side
        self.severity = severity
        self.notes = notes
        self.isActive = isActive
        self.dateReported = dateReported
        self.painScore = painScore
        self.catalogId = catalogId
        self.clearedMilestones = clearedMilestones
        self.phaseOverride = phaseOverride
        self.symptoms = symptoms
    }

    // MARK: - Codable (backward-compatible — old serialized injuries lack the new keys)

    enum CodingKeys: CodingKey {
        case id, name, bodyPart, side, severity, notes, isActive, dateReported,
             painScore, catalogId, clearedMilestones, phaseOverride, symptoms
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id                = try c.decode(UUID.self, forKey: .id)
        name              = try c.decode(String.self, forKey: .name)
        bodyPart          = try c.decode(BodyPart.self, forKey: .bodyPart)
        side              = try c.decode(Side.self, forKey: .side)
        severity          = try c.decode(Severity.self, forKey: .severity)
        notes             = try c.decodeIfPresent(String.self, forKey: .notes)
        isActive          = try c.decode(Bool.self, forKey: .isActive)
        dateReported      = try c.decode(Date.self, forKey: .dateReported)
        painScore         = try c.decodeIfPresent(Int.self, forKey: .painScore)
        catalogId         = try c.decodeIfPresent(String.self, forKey: .catalogId)
        clearedMilestones = try c.decodeIfPresent([String].self, forKey: .clearedMilestones) ?? []
        phaseOverride     = try c.decodeIfPresent(RehabPhase.self, forKey: .phaseOverride)
        symptoms          = try c.decodeIfPresent([InjurySymptom].self, forKey: .symptoms) ?? []
    }

    /// Returns a copy of this injury with the given side. Used when the
    /// body map captures a side hint (Left Pec vs Right Pec) after the
    /// detail sheet has already constructed the Injury without one.
    func with(side: Side) -> Injury {
        Injury(
            id: id, name: name, bodyPart: bodyPart, side: side, severity: severity,
            notes: notes, isActive: isActive, dateReported: dateReported,
            painScore: painScore, catalogId: catalogId,
            clearedMilestones: clearedMilestones, phaseOverride: phaseOverride,
            symptoms: symptoms
        )
    }

    /// "Left knee", "Lower back" — how the injury is named in conversation.
    /// Body parts whose name already carries a side ("Left Knee") are not prefixed twice.
    /// True when the catalog flags this diagnosis for a physician, or the
    /// answers themselves are red flags (numbness or tingling, giving way,
    /// severe pain). Screens use it to say "see a clinician".
    var needsClinician: Bool {
        if let catalogId, InjuryCatalog.all.first(where: { $0.catalogId == catalogId })?.requiresPhysician == true {
            return true
        }
        return severity == .severe || symptoms.contains(.numbnessTingling) || symptoms.contains(.instability)
    }

    var spokenName: String {
        let base = name.isEmpty ? bodyPart.displayName : name
        if base.hasPrefix("Left ") || base.hasPrefix("Right ") { return base }
        switch side {
        case .left:  return "Left \(base)"
        case .right: return "Right \(base)"
        default:     return base
        }
    }

    // MARK: - Relationships
    
    /// The muscle groups affected by this injury.
    var affectedMuscleGroups: [MuscleGroup] {
        bodyPart.muscleGroups
    }
    
    /// Movement restriction tags for this injury, derived from the body region
    /// and the injury rules engine. These are the `injury_tags` from
    /// exercise_data.json that should be excluded.
    var restrictedMovements: [String] {
        let key = WorkoutEngine.injuryKey(for: bodyPart)
        return WorkoutEngine.injuryRules[key] ?? []
    }
    
    /// Movement patterns that are restricted by this injury's severity.
    /// Severe injuries restrict more broadly; mild injuries only restrict
    /// high-load patterns.
    var restrictedPatterns: [MovementPattern] {
        switch severity {
        case .severe:
            // Severe: restrict all patterns that load this region
            patternsForRegion
        case .moderate:
            // Moderate: restrict compound patterns for this region
            patternsForRegion.filter { !$0.primaryMuscleGroups.isEmpty }
        case .mild:
            // Mild: only restrict high-load compound patterns
            patternsForRegion.filter { pattern in
                pattern.primaryMuscleGroups.contains { affectedMuscleGroups.contains($0) }
            }
        }
    }
    
    /// Checks whether a specific exercise is safe given this injury.
    func isSafe(for exercise: Exercise) -> Bool {
        let restricted = Set(restrictedMovements)
        
        // Check if any exercise injury tags match our restrictions
        let hasRestrictedTag = exercise.injuryTags.contains { restricted.contains($0) }
        if hasRestrictedTag { return false }
        
        // Check contraindications for body region keyword match
        let injuryKey = WorkoutEngine.injuryKey(for: bodyPart)
        let term = injuryKey.replacingOccurrences(of: "_", with: " ").lowercased()
        let hasMatchingContra = exercise.contraindications.contains {
            $0.lowercased().contains(term)
        }
        
        return !hasMatchingContra
    }
    
    // MARK: - Private
    
    private var patternsForRegion: [MovementPattern] {
        let muscles = Set(affectedMuscleGroups)
        return MovementPattern.allCases.filter { pattern in
            pattern.primaryMuscleGroups.contains { muscles.contains($0) }
        }
    }
}
