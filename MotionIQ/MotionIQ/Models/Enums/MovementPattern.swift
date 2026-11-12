import Foundation

/// The primary movement pattern of an exercise. Used by the workout engine to
/// ensure variety (one compound per pattern) and by the injury system to
/// restrict unsafe movement categories.
enum MovementPattern: String, CaseIterable, Identifiable, Hashable {
    case push
    case pull
    case squat
    case hinge
    case lunge
    case core
    case mobility
    case rehab
    case rotation
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .push:     "Push"
        case .pull:     "Pull"
        case .squat:    "Squat"
        case .hinge:    "Hinge"
        case .lunge:    "Lunge"
        case .core:     "Core"
        case .mobility: "Mobility"
        case .rehab:    "Rehab"
        case .rotation: "Rotation"
        }
    }
    
    var description: String {
        switch self {
        case .push:     "Pressing movements away from the body"
        case .pull:     "Pulling movements toward the body"
        case .squat:    "Knee-dominant lower body movements"
        case .hinge:    "Hip-dominant lower body movements"
        case .lunge:    "Single-leg stance movements"
        case .core:     "Trunk stabilization and anti-movement patterns"
        case .mobility: "Range of motion and flexibility work"
        case .rehab:    "Rehabilitative and corrective exercises"
        case .rotation: "Rotational and anti-rotation movements"
        }
    }
    
    /// The primary muscle groups trained by this pattern.
    var primaryMuscleGroups: [MuscleGroup] {
        switch self {
        case .push:     [.chest, .shoulders, .triceps]
        case .pull:     [.lats, .upperBack, .biceps, .rhomboids]
        case .squat:    [.quadriceps, .glutes]
        case .hinge:    [.hamstrings, .glutes, .lowerBack]
        case .lunge:    [.quadriceps, .glutes, .hamstrings]
        case .core:     [.core, .obliques]
        case .rotation: [.obliques, .core]
        case .mobility: []
        case .rehab:    []
        }
    }
    
    /// Creates a MovementPattern from a raw JSON string.
    /// Handles Supabase-specific patterns (anti-rotation, carry, etc.)
    /// before falling back to `.rehab`.
    static func from(_ raw: String) -> MovementPattern {
        let key = raw.lowercased().trimmingCharacters(in: .whitespaces)
        if let direct = MovementPattern(rawValue: key) { return direct }
        switch key {
        case "anti-rotation", "anti_rotation": return .core
        case "carry", "loaded_carry": return .core
        case "gait_locomotion", "gait": return .lunge
        // Seated or supported machine cardio (the bike or rower that stands
        // in for running). Not gait, not a lift, and not rehab: the default
        // below would exempt it from the safety gates.
        case "cardio": return .core
        case "isometric_stability", "isometric": return .core
        // Loaded pressing/pulling variants must NOT fall through to .rehab —
        // the contraindication guard exempts rehab-pattern exercises, so an
        // unmapped "overhead_press" would bypass the overhead block.
        case "overhead_press", "vertical_push", "horizontal_push", "press": return .push
        case "vertical_pull", "horizontal_pull", "row": return .pull
        default: return .rehab
        }
    }
}

// MARK: - Codable (case-insensitive)

extension MovementPattern: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        let key = raw.lowercased().trimmingCharacters(in: .whitespaces)
        self = MovementPattern(rawValue: key) ?? .rehab
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
