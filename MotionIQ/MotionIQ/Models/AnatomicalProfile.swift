import Foundation

// MARK: - AnatomicalProfile

/// Clinical-grade anatomical model carried by every exercise.
/// Powers joint-specific injury filtering, coaching cue generation,
/// and the OpenAI clinical prompt payload.
struct AnatomicalProfile: Codable, Equatable, Hashable {
    /// Muscles doing the actual force production.
    var primaryMovers: [Muscle]
    /// Muscles that assist the primary movers.
    var synergists: [Muscle]
    /// Muscles holding joint position during the lift.
    var stabilizers: [Muscle]
    /// Muscles being eccentrically loaded / stretched.
    var antagonists: [Muscle]
    /// Joints under measurable load (compression/shear/rotation).
    var loadedJoints: [JointLoad]
    /// Bones experiencing axial/shear/torsional stress.
    var stressedBones: [BoneStress]
    /// Movement planes the exercise occurs in.
    var movementPlanes: [MovementPlane]
    /// Whether the distal segment (foot/hand) is fixed (closed) or free (open).
    var kineticChain: KineticChain
}

// MARK: - Body Region (for muscle grouping)

/// Coarse anatomical grouping. Maps Muscle → broader region for filtering
/// and matching against existing BodyPart-based injuries.
enum AnatomicalRegion: String, Codable, CaseIterable {
    case cervical
    case thoracic
    case lumbar
    case shoulderGirdle
    case arm
    case forearm
    case core
    case hip
    case thigh
    case knee
    case lowerLeg
    case ankleFoot
}

// MARK: - Muscle

/// Named muscle catalog covering the full clinical anatomy. Used by
/// AnatomicalProfile.primaryMovers / synergists / stabilizers / antagonists.
enum Muscle: String, Codable, CaseIterable, Hashable {
    // Spine & Core
    case erectorSpinae, multifidus, quadratusLumborum
    case rectusAbdominis, transverseAbdominis, internalOblique, externalOblique
    case psoas, iliacus

    // Shoulder girdle
    case anteriorDeltoid, lateralDeltoid, posteriorDeltoid
    case supraspinatus, infraspinatus, teresMinor, subscapularis
    case serratusAnterior, trapeziusUpper, trapeziusMiddle, trapeziusLower
    case rhomboids, levatorScapulae, pectoralisMajor, pectoralisMinor
    case latissimusDorsi, teresMajor, coracobrachialis

    // Arm
    case bicepsBrachii, brachialis, brachioradialis
    case tricepsBrachii, anconeus
    case wristFlexors, wristExtensors

    // Hip & Glutes
    case gluteusMaximus, gluteusMedius, gluteusMinimus
    case piriformis, deepHipRotators
    case hipAdductors, hipAbductors, tensorFasciaeLatae

    // Thigh
    case rectusFemoris, vastusLateralis, vastusMedialis, vastusIntermedius
    case bicepsFemoris, semitendinosus, semimembranosus
    case gracilis, sartorius

    // Lower leg
    case gastrocnemius, soleus, tibialisAnterior
    case peroneals, deepCalfMuscles

    // Neck
    case sternocleidomastoid, scalenes, deepCervicalFlexors
    case cervicalErectors

    /// Convenience: anatomical region this muscle belongs to.
    var bodyRegion: AnatomicalRegion {
        switch self {
        case .deepCervicalFlexors, .sternocleidomastoid, .scalenes, .cervicalErectors:
            .cervical
        case .erectorSpinae, .multifidus, .trapeziusMiddle, .trapeziusLower, .rhomboids, .latissimusDorsi:
            .thoracic
        case .quadratusLumborum, .psoas, .iliacus:
            .lumbar
        case .anteriorDeltoid, .lateralDeltoid, .posteriorDeltoid,
             .supraspinatus, .infraspinatus, .teresMinor, .subscapularis,
             .serratusAnterior, .trapeziusUpper, .levatorScapulae,
             .pectoralisMajor, .pectoralisMinor, .teresMajor, .coracobrachialis:
            .shoulderGirdle
        case .bicepsBrachii, .brachialis, .tricepsBrachii, .anconeus, .coracobrachialis as Muscle:
            .arm
        case .brachioradialis, .wristFlexors, .wristExtensors:
            .forearm
        case .rectusAbdominis, .transverseAbdominis, .internalOblique, .externalOblique:
            .core
        case .gluteusMaximus, .gluteusMedius, .gluteusMinimus,
             .piriformis, .deepHipRotators, .hipAdductors, .hipAbductors,
             .tensorFasciaeLatae:
            .hip
        case .rectusFemoris, .vastusLateralis, .vastusMedialis, .vastusIntermedius,
             .bicepsFemoris, .semitendinosus, .semimembranosus,
             .gracilis, .sartorius:
            .thigh
        case .gastrocnemius, .soleus, .tibialisAnterior, .peroneals, .deepCalfMuscles:
            .lowerLeg
        }
    }

    /// Human-readable name (camelCase → spaced words).
    var displayName: String {
        let raw = rawValue
        var result = ""
        for char in raw {
            if char.isUppercase && !result.isEmpty {
                result.append(" ")
            }
            result.append(char)
        }
        return result.capitalized
    }
}

// MARK: - Joint

enum Joint: String, Codable, CaseIterable, Hashable {
    case cervicalSpine, thoracicSpine, lumbarSpine, sacroiliac
    case glenohumeral, acromioclavicular, sternoclavicular, scapulothoracic
    case elbow, radioulnar, wrist
    case hip, knee, patellofemoral
    case ankle, subtalar, midtarsal, mtp

    /// Approximate safe physiological range of motion (degrees) for the
    /// primary motion axis. Used by the OpenAI prompt and clinical caps.
    var safeROMDegrees: ClosedRange<Double> {
        switch self {
        case .cervicalSpine:     0...45
        case .thoracicSpine:     0...30
        case .lumbarSpine:       0...60      // flexion
        case .sacroiliac:        0...4       // mobility joint, not motion
        case .glenohumeral:      0...180     // full abduction
        case .acromioclavicular: 0...30
        case .sternoclavicular:  0...30
        case .scapulothoracic:   0...60
        case .elbow:             0...145
        case .radioulnar:        0...160     // supination + pronation
        case .wrist:             0...85      // flexion
        case .hip:               0...120     // flexion
        case .knee:              0...140
        case .patellofemoral:    0...140
        case .ankle:             0...50      // dorsi + plantar flexion
        case .subtalar:          0...30
        case .midtarsal:         0...20
        case .mtp:               0...45
        }
    }

    var displayName: String {
        switch self {
        case .cervicalSpine:     "Cervical Spine"
        case .thoracicSpine:     "Thoracic Spine"
        case .lumbarSpine:       "Lumbar Spine"
        case .sacroiliac:        "Sacroiliac Joint"
        case .glenohumeral:      "Glenohumeral (Shoulder)"
        case .acromioclavicular: "Acromioclavicular (AC)"
        case .sternoclavicular:  "Sternoclavicular (SC)"
        case .scapulothoracic:   "Scapulothoracic"
        case .elbow:             "Elbow"
        case .radioulnar:        "Radioulnar"
        case .wrist:             "Wrist"
        case .hip:               "Hip"
        case .knee:               "Knee"
        case .patellofemoral:    "Patellofemoral"
        case .ankle:             "Ankle"
        case .subtalar:          "Subtalar"
        case .midtarsal:         "Midtarsal"
        case .mtp:               "MTP (Toe Joint)"
        }
    }

    /// Maps a Joint to the BodyPart it corresponds to (best match).
    /// Used to cross-reference user injuries against loaded joints.
    var bodyParts: [BodyPart] {
        switch self {
        case .cervicalSpine:                          [.cervicalSpineLeft, .cervicalSpineRight]
        case .thoracicSpine:                          [.upperBack]
        case .lumbarSpine, .sacroiliac:               [.lowerBack]
        case .glenohumeral, .acromioclavicular,
             .sternoclavicular, .scapulothoracic:     [.shoulderLeft, .shoulderRight]
        case .elbow, .radioulnar:                     [.elbowLeft, .elbowRight]
        case .wrist:                                  [.wristHandLeft, .wristHandRight]
        case .hip:                                    [.hipLeft, .hipRight]
        case .knee, .patellofemoral:                  [.kneeLeft, .kneeRight]
        case .ankle, .subtalar, .midtarsal, .mtp:     [.ankleFootLeft, .ankleFootRight]
        }
    }
}

// MARK: - JointLoad

/// Per-joint quantification of mechanical stress in an exercise.
/// Used by ExerciseFilterService for joint-specific injury matching.
struct JointLoad: Codable, Equatable, Hashable {
    let joint: Joint
    /// Compressive force along the joint axis (0–10).
    let compressionScore: Int
    /// Shear / translation force across the joint (0–10).
    let shearScore: Int
    /// Rotational / torsional demand (0–10).
    let rotationalDemand: Int
    /// ROM required to perform the lift (degrees of primary motion).
    let ROMRequired: Double
    /// True if the joint bears bodyweight (or external load) during the lift.
    let isWeightBearing: Bool
}

// MARK: - BoneStress

/// Per-bone mechanical stress profile. Useful for stress-fracture risk
/// modeling and bone-density-aware programming.
enum BoneStress: Codable, Equatable, Hashable {
    case axialCompression(bone: String, score: Int)
    case shearForce(bone: String, score: Int)
    case torsion(bone: String, score: Int)
}

// MARK: - Movement Plane & Kinetic Chain

enum MovementPlane: String, Codable, CaseIterable, Hashable {
    case sagittal    // forward/back (flexion, extension)
    case frontal     // side to side (abduction, adduction)
    case transverse  // rotation
    case multiplanar
}

enum KineticChain: String, Codable, CaseIterable, Hashable {
    case closed      // distal segment fixed (squat, push-up, pull-up)
    case open        // distal segment free (leg extension, dumbbell curl)
}
