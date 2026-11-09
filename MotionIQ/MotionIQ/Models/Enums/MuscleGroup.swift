import Foundation

enum MuscleGroup: String, Codable, CaseIterable, Identifiable, Hashable {
    // Upper body
    case chest
    case upperBack = "upper_back"
    case lats
    case shoulders
    case biceps
    case triceps
    case forearms
    case traps
    case neck
    case rhomboids
    case rotatorCuff = "rotator_cuff"
    
    // Core
    case core
    case obliques
    case lowerBack = "lower_back"
    case hipFlexors = "hip_flexors"
    
    // Lower body
    case quadriceps
    case hamstrings
    case glutes
    case calves
    case adductors
    case abductors
    case tibialis
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .chest: "Chest"
        case .upperBack: "Upper Back"
        case .lats: "Lats"
        case .shoulders: "Shoulders"
        case .biceps: "Biceps"
        case .triceps: "Triceps"
        case .forearms: "Forearms"
        case .traps: "Traps"
        case .neck: "Neck"
        case .rhomboids: "Rhomboids"
        case .rotatorCuff: "Rotator Cuff"
        case .core: "Core"
        case .obliques: "Obliques"
        case .lowerBack: "Lower Back"
        case .hipFlexors: "Hip Flexors"
        case .quadriceps: "Quadriceps"
        case .hamstrings: "Hamstrings"
        case .glutes: "Glutes"
        case .calves: "Calves"
        case .adductors: "Adductors"
        case .abductors: "Abductors"
        case .tibialis: "Tibialis"
        }
    }
    
    var isUpperBody: Bool {
        switch self {
        case .chest, .upperBack, .lats, .shoulders, .biceps, .triceps,
             .forearms, .traps, .neck, .rhomboids, .rotatorCuff:
            return true
        default:
            return false
        }
    }
    
    var isLowerBody: Bool {
        switch self {
        case .quadriceps, .hamstrings, .glutes, .calves,
             .adductors, .abductors, .tibialis:
            return true
        default:
            return false
        }
    }
    
    var isCore: Bool {
        switch self {
        case .core, .obliques, .lowerBack, .hipFlexors:
            return true
        default:
            return false
        }
    }
    
    // MARK: - Body Region Links
    
    /// The body diagram regions (front view) where this muscle group is visible.
    var frontBodyParts: [BodyPart] {
        switch self {
        case .chest:        return [.chest]
        case .shoulders:    return [.shoulderLeft, .shoulderRight]
        case .biceps:       return [.upperArmLeft, .upperArmRight]
        case .triceps:      return [.upperArmLeft, .upperArmRight]
        case .forearms:     return [.forearmLeft, .forearmRight]
        case .traps:        return [.cervicalSpineLeft, .cervicalSpineRight, .shoulderLeft, .shoulderRight]
        case .neck:         return [.cervicalSpineLeft, .cervicalSpineRight]
        case .rotatorCuff:  return [.shoulderLeft, .shoulderRight]
        case .core:         return [.coreAbs]
        case .obliques:     return [.coreAbs]
        case .hipFlexors:   return [.hipLeft, .hipRight]
        case .quadriceps:   return [.upperLegLeft, .upperLegRight]
        case .adductors:    return [.upperLegLeft, .upperLegRight]
        case .tibialis:     return [.lowerLegLeft, .lowerLegRight]
        case .calves:       return [.lowerLegLeft, .lowerLegRight]
        // Back-only muscles return empty for front view
        case .upperBack, .lats, .rhomboids, .lowerBack,
             .hamstrings, .glutes, .abductors:
            return []
        }
    }
    
    /// The body diagram regions (back view) where this muscle group is visible.
    var backBodyParts: [BodyPart] {
        switch self {
        case .upperBack:    return [.upperBack]
        case .lats:         return [.upperBack]
        case .rhomboids:    return [.upperBack]
        case .traps:        return [.cervicalSpineLeft, .cervicalSpineRight, .shoulderLeft, .shoulderRight]
        case .neck:         return [.cervicalSpineLeft, .cervicalSpineRight]
        case .lowerBack:    return [.lowerBack]
        case .glutes:       return [.hipLeft, .hipRight]
        case .abductors:    return [.hipLeft, .hipRight]
        case .hamstrings:   return [.upperLegLeft, .upperLegRight]
        case .calves:       return [.lowerLegLeft, .lowerLegRight]
        case .triceps:      return [.upperArmLeft, .upperArmRight]
        case .shoulders:    return [.shoulderLeft, .shoulderRight]
        case .rotatorCuff:  return [.shoulderLeft, .shoulderRight]
        case .forearms:     return [.forearmLeft, .forearmRight]
        // Front-only muscles return empty for back view
        case .chest, .core, .obliques, .hipFlexors,
             .quadriceps, .adductors, .tibialis, .biceps:
            return []
        }
    }
    
    /// All body diagram regions where this muscle is represented (either view).
    var allBodyParts: [BodyPart] {
        Array(Set(frontBodyParts + backBodyParts))
    }
    
    // MARK: - Muscle Name Matching
    
    /// Maps the granular muscle names from exercise_data.json to this enum.
    /// The JSON contains ~56 distinct muscle names like "Anterior Deltoid",
    /// "Gastrocnemius", "VMO (Quadriceps)" etc. This provides the canonical
    /// grouping so exercises can link to the enum.
    static func from(_ rawMuscle: String) -> MuscleGroup? {
        // Catalog rows use snake_case ("erector_spinae", "gluteus_medius");
        // the maps below are keyed with spaces. Normalise before lookup.
        let key = rawMuscle.lowercased()
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespaces)
        
        // Direct matches
        if let direct = directMap[key] { return direct }
        
        // Substring matches for compound names like "VMO (Quadriceps)"
        for (substring, group) in substringMap {
            if key.contains(substring) { return group }
        }
        
        return nil
    }
    
    private static let directMap: [String: MuscleGroup] = [
        // Chest
        "pectorals": .chest, "chest": .chest,
        "upper pectorals": .chest, "lower pectorals": .chest,
        // Back
        "latissimus dorsi": .lats, "lats": .lats,
        "upper back": .upperBack,
        "rhomboids": .rhomboids,
        "trapezius": .traps, "traps": .traps,
        "upper trapezius": .traps, "lower trapezius": .traps,
        // Shoulders
        "shoulders": .shoulders, "shoulder": .shoulders,
        "deltoids (all heads)": .shoulders,
        "anterior deltoid": .shoulders, "lateral deltoid": .shoulders,
        "posterior deltoid": .shoulders, "rear deltoid": .shoulders,
        "serratus anterior": .shoulders,
        // Rotator cuff
        "rotator cuff": .rotatorCuff, "infraspinatus": .rotatorCuff,
        "teres minor": .rotatorCuff, "supraspinatus": .rotatorCuff,
        "teres major": .rotatorCuff,
        // Arms
        "biceps": .biceps, "brachialis": .biceps,
        "biceps (long head)": .biceps, "brachioradialis": .forearms,
        "triceps": .triceps,
        "forearms": .forearms, "flexors": .forearms, "grip": .forearms,
        // Core
        "core": .core, "rectus abdominis": .core,
        "lower rectus abdominis": .core, "transverse abdominis": .core,
        "obliques": .obliques,
        // Back / spine
        "lower back": .lowerBack, "erector spinae": .lowerBack,
        "erectors": .lowerBack, "lumbar extensors": .lowerBack,
        "spinal extensors": .lowerBack,
        // Hip
        "hip flexors": .hipFlexors, "iliopsoas": .hipFlexors,
        "psoas": .hipFlexors, "rectus femoris": .hipFlexors,
        "hip external rotators": .hipFlexors, "hip rotators": .hipFlexors,
        // Glutes
        "glutes": .glutes, "glute medius": .glutes, "glute minimus": .glutes,
        "hip abductors": .abductors,
        // Legs
        "quadriceps": .quadriceps, "vmo (quadriceps)": .quadriceps,
        "quadriceps (vmo)": .quadriceps, "quads": .quadriceps,
        "hamstrings": .hamstrings, "hamstrings (eccentric)": .hamstrings,
        "adductors": .adductors,
        "abductors": .abductors,
        "calves": .calves, "gastrocnemius": .calves,
        "gastrocnemius (eccentric)": .calves, "soleus": .calves,
        "tibialis anterior": .tibialis, "tibialis": .tibialis,
        // Misc
        "achilles": .calves, "achilles tendon": .calves,
        "levator scapulae": .traps,
        "ankles": .calves,
    ]
    
    /// Order matters: the first match wins, so specific names come before
    /// the short tokens they contain. "peroneus longus", "extensor carpi
    /// radialis longus" and "abductor pollicis longus" used to land on
    /// `.neck` through the bare "longus" token (meant for longus colli),
    /// which made a neck injury exclude ankle and elbow rehab rows.
    private static let substringMap: [(String, MuscleGroup)] = [
        // Lower leg and foot before anything that could catch "longus"
        ("peroneus", .tibialis), ("peroneal", .tibialis), ("tibialis", .tibialis),
        ("flexor digitorum brevis", .calves), ("intrinsic foot", .calves),
        // Forearm and hand before the cuff tokens ("pronator teres" is not a cuff muscle)
        ("pronator", .forearms), ("supinator", .forearms), ("carpi", .forearms),
        ("pollicis", .forearms), ("digitorum", .forearms), ("brachioradialis", .forearms),
        ("forearm", .forearms), ("wrist", .forearms), ("grip", .forearms),
        ("pectoral", .chest),
        ("posterior shoulder", .shoulders), ("deltoid", .shoulders),
        ("trapez", .traps),
        ("quadricep", .quadriceps),
        ("hamstring", .hamstrings),
        ("glute", .glutes),
        ("bicep", .biceps),
        ("tricep", .triceps),
        ("oblique", .obliques),
        ("thoracic", .upperBack),
        ("cervical", .neck),
        ("lumbar", .lowerBack),
        ("spinal", .lowerBack),
        ("erector", .lowerBack), ("multifidus", .lowerBack), ("quadratus lumborum", .lowerBack),
        ("abdominis", .core), ("pelvic floor", .core), ("diaphragm", .core), ("intercostal", .core),
        ("neck flexor", .neck), ("longus colli", .neck), ("longus capitis", .neck), ("scalene", .neck),
        ("sternocleido", .neck), ("suboccipital", .neck), ("levator", .traps),
        ("rhomboid", .rhomboids), ("serratus", .shoulders),
        ("rotator", .rotatorCuff), ("teres", .rotatorCuff), ("supraspinatus", .rotatorCuff),
        ("infraspinatus", .rotatorCuff), ("subscapularis", .rotatorCuff), ("posterior capsule", .rotatorCuff),
        ("latissimus", .lats),
        ("anconeus", .triceps), ("brachialis", .biceps),
        ("soleus", .calves), ("gastroc", .calves), ("calf", .calves),
        ("lower leg", .calves), ("foot", .calves), ("plantar", .calves), ("ankle", .calves),
        ("tensor fasciae", .abductors), ("abductor", .abductors),
        ("adductor", .adductors), ("gracilis", .adductors),
        ("vastus", .quadriceps), ("rectus femoris", .hipFlexors),
        ("psoas", .hipFlexors), ("hip flexor", .hipFlexors), ("hip external", .hipFlexors),
        ("piriformis", .glutes), ("hip capsule", .glutes),
    ]
}
