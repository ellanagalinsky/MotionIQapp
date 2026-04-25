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
    
    init(
        id: UUID = UUID(),
        name: String = "",
        bodyPart: BodyPart,
        side: Side = .center,
        severity: Severity = .mild,
        notes: String? = nil,
        isActive: Bool = true,
        dateReported: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.bodyPart = bodyPart
        self.side = side
        self.severity = severity
        self.notes = notes
        self.isActive = isActive
        self.dateReported = dateReported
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
