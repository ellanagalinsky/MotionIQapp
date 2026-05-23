import Foundation

/// Aggregated information for a body region. Produced on-demand when a user
/// taps a region on the body map, collecting the muscle groups, matching
/// exercises, active injuries, and any movement restrictions for that area.
struct BodyRegion: Identifiable, Equatable {
    let bodyPart: BodyPart
    let muscleGroups: [MuscleGroup]
    let exercises: [Exercise]
    let injuries: [Injury]
    let restrictions: [String]
    /// Exercises that were removed by injury filtering.
    let removedExercises: [Exercise]
    /// Safe alternative exercises mapped by removed exercise ID.
    let alternatives: [UUID: [Exercise]]
    /// Which side of the body this region represents.
    let side: BodySide

    init(
        bodyPart: BodyPart,
        muscleGroups: [MuscleGroup],
        exercises: [Exercise],
        injuries: [Injury],
        restrictions: [String],
        removedExercises: [Exercise],
        alternatives: [UUID: [Exercise]],
        side: BodySide = .both
    ) {
        self.bodyPart = bodyPart
        self.muscleGroups = muscleGroups
        self.exercises = exercises
        self.injuries = injuries
        self.restrictions = restrictions
        self.removedExercises = removedExercises
        self.alternatives = alternatives
        self.side = side
    }

    var id: String { bodyPart.rawValue }
    
    var displayName: String { bodyPart.displayName }
    
    /// True if any active injury exists for this region.
    var isInjured: Bool { !injuries.isEmpty }
    
    /// The highest severity among active injuries, if any.
    var maxSeverity: Severity? {
        injuries.map(\.severity).max(by: { $0.sortOrder < $1.sortOrder })
    }
    
    /// Safe exercises that target this region as a primary muscle.
    var primaryExercises: [Exercise] {
        let groups = Set(muscleGroups)
        return exercises.filter { exercise in
            exercise.primaryMuscleGroups.contains { groups.contains($0) }
        }
    }
    
    /// Safe exercises that target this region as a secondary muscle.
    var secondaryExercises: [Exercise] {
        let groups = Set(muscleGroups)
        return exercises.filter { exercise in
            !exercise.primaryMuscleGroups.contains { groups.contains($0) }
        }
    }
    
    /// Removed exercises that had this region as a primary target.
    var removedPrimaryExercises: [Exercise] {
        let groups = Set(muscleGroups)
        return removedExercises.filter { exercise in
            exercise.primaryMuscleGroups.contains { groups.contains($0) }
        }
    }
    
    /// Whether any exercises were removed for this region.
    var hasRemovedExercises: Bool { !removedExercises.isEmpty }
    
    /// Matching named injury profiles for this body part.
    var injuryProfiles: [InjuryProfile] {
        InjuryFilter.profiles(for: bodyPart)
    }
    
    /// Builds a BodyRegion by collecting relevant data for a given body part,
    /// applying injury filtering to separate safe and contraindicated exercises.
    ///
    /// - Parameters:
    ///   - bodyPart: The tapped body region.
    ///   - allExercises: The full exercise pool to search.
    ///   - activeInjuries: The user's current active injuries.
    static func build(
        for bodyPart: BodyPart,
        allExercises: [Exercise],
        activeInjuries: [Injury]
    ) -> BodyRegion {
        let muscleGroups = bodyPart.muscleGroups
        let groups = Set(muscleGroups)
        
        // Find exercises targeting any muscle group in this region
        let matchingExercises = allExercises.filter { exercise in
            exercise.allMuscleGroups.contains { groups.contains($0) }
        }
        
        // Find injuries for this body part
        let regionInjuries = activeInjuries.filter { $0.bodyPart == bodyPart && $0.isActive }
        
        // Apply injury filter to get safe vs removed exercises
        let filterResult = InjuryFilter.filter(
            exercises: matchingExercises,
            injuries: activeInjuries
        )
        
        // Collect movement restrictions from active injuries
        var restrictions: [String] = []
        for injury in regionInjuries {
            restrictions.append(contentsOf: injury.restrictedMovements)
        }
        
        return BodyRegion(
            bodyPart: bodyPart,
            muscleGroups: muscleGroups,
            exercises: filterResult.safeExercises,
            injuries: regionInjuries,
            restrictions: Array(Set(restrictions)),
            removedExercises: filterResult.removedExercises,
            alternatives: filterResult.alternatives,
            side: bodySide(for: bodyPart)
        )
    }
    
    /// Equatable conformance (ignores alternatives closures).
    static func == (lhs: BodyRegion, rhs: BodyRegion) -> Bool {
        lhs.bodyPart == rhs.bodyPart
            && lhs.muscleGroups == rhs.muscleGroups
            && lhs.exercises == rhs.exercises
            && lhs.injuries == rhs.injuries
            && lhs.restrictions == rhs.restrictions
            && lhs.removedExercises == rhs.removedExercises
            && lhs.side == rhs.side
    }

    // MARK: - Private

    /// Derives the body side from a BodyPart's raw value.
    private static func bodySide(for part: BodyPart) -> BodySide {
        let raw = part.rawValue
        if raw.hasSuffix("Left") { return .left }
        if raw.hasSuffix("Right") { return .right }
        return .both
    }
}

// MARK: - Severity Sort Order

extension Severity {
    /// Numeric order for comparison (higher = more severe).
    var sortOrder: Int {
        switch self {
        case .mild: 0
        case .moderate: 1
        case .severe: 2
        }
    }
}
