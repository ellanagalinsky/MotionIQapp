import Foundation

/// Static catalog mapping every movement pattern in the Supabase
/// exercises table to a clinical AnatomicalProfile. Used by:
///   - `ExerciseFilterService` for joint-specific injury hard-blocks
///   - `ClinicalCoachingEngine` to generate cues
///   - `ProgramAlgorithmService` to enrich the OpenAI payload
///
/// To get the profile for any exercise, call `profile(for: exercise)`.
/// The lookup uses `exercise.pattern` plus name heuristics for special
/// cases (e.g. overhead-pressing variants get extra shoulder load).
enum ExerciseAnatomyService {

    // MARK: - Public API

    /// Returns the anatomical profile that best describes the exercise.
    /// Falls back to the movement-pattern default when no name match exists.
    static func profile(for exercise: Exercise) -> AnatomicalProfile {
        let name = exercise.name.lowercased()

        // Name-level overrides for high-stakes variants. Lower-body lifts
        // are matched first: an overhead squat or a snatch-grip deadlift
        // loads the knees and hips like the squat or hinge it is, not like
        // a press, so a knee injury must see the squat profile.
        if name.contains("deadlift") || name.contains("rdl") || name.contains("romanian") {
            return deadlift
        }
        if name.contains("back squat") || name.contains("front squat") || name.contains("overhead squat")
            || name.contains("barbell squat") || name.contains("low bar") || name.contains("high bar")
            || name.contains("goblet squat") || name.contains("hack squat") || name.contains("zercher")
            || (name.contains("squat") && exercise.equipment.contains { item in
                let e = item.lowercased()
                return e.contains("barbell") || e.contains("dumbbell") || e.contains("kettlebell")
            }) {
            return barbellSquat
        }
        if name.contains("overhead") || name.contains("ohp") || name.contains("military")
            || name.contains("push press") || name.contains("push jerk") || name.contains("snatch") {
            return overheadPress
        }
        if name.contains("bench press") || name.contains("chest press") {
            return benchPress
        }
        if name.contains("pull-up") || name.contains("pullup") || name.contains("chin") {
            return pullUp
        }
        // Loaded carries: therapeutic cervical load (deep flexor activation),
        // not compressive — use dedicated loadedCarry profile, not barbellSquat.
        if name.contains("farmer") || name.contains("carry") || name.contains("suitcase")
            || name.contains("yoke") || name.contains("loaded carry") {
            return loadedCarry
        }

        // Pattern-level defaults
        return profile(for: exercise.pattern)
    }

    /// Returns the default anatomical profile for a movement pattern.
    static func profile(for pattern: MovementPattern) -> AnatomicalProfile {
        switch pattern {
        case .squat:    squat
        case .hinge:    hinge
        case .push:     horizontalPush
        case .pull:     horizontalPull
        case .lunge:    lunge
        case .rotation: rotation
        case .core:     antiRotation
        case .mobility: mobility
        case .rehab:    rehab
        }
    }

    // MARK: - Pattern Profiles

    static let squat = AnatomicalProfile(
        primaryMovers: [.rectusFemoris, .vastusLateralis, .vastusMedialis,
                        .vastusIntermedius, .gluteusMaximus],
        synergists: [.bicepsFemoris, .semitendinosus, .semimembranosus, .soleus],
        stabilizers: [.gluteusMedius, .transverseAbdominis, .multifidus,
                      .tibialisAnterior, .peroneals, .erectorSpinae],
        antagonists: [.psoas, .iliacus, .rectusAbdominis],
        loadedJoints: [
            JointLoad(joint: .knee, compressionScore: 7, shearScore: 5,
                      rotationalDemand: 2, ROMRequired: 90, isWeightBearing: true),
            JointLoad(joint: .patellofemoral, compressionScore: 7, shearScore: 3,
                      rotationalDemand: 1, ROMRequired: 90, isWeightBearing: true),
            JointLoad(joint: .hip, compressionScore: 6, shearScore: 3,
                      rotationalDemand: 2, ROMRequired: 90, isWeightBearing: true),
            JointLoad(joint: .lumbarSpine, compressionScore: 6, shearScore: 4,
                      rotationalDemand: 1, ROMRequired: 15, isWeightBearing: true),
            // Bodyweight squat: mild isometric cervical demand (head-neutral position).
            JointLoad(joint: .cervicalSpine, compressionScore: 2, shearScore: 1,
                      rotationalDemand: 1, ROMRequired: 0, isWeightBearing: false),
            JointLoad(joint: .ankle, compressionScore: 5, shearScore: 2,
                      rotationalDemand: 1, ROMRequired: 25, isWeightBearing: true)
        ],
        stressedBones: [.axialCompression(bone: "Tibia", score: 6),
                        .axialCompression(bone: "Femur", score: 7),
                        .axialCompression(bone: "L1–L5 Vertebrae", score: 6)],
        movementPlanes: [.sagittal],
        kineticChain: .closed
    )

    /// Heavily-loaded barbell squat — increases lumbar/spine and cervical compression.
    /// The bar resting on the upper traps/cervical-thoracic junction transmits axial
    /// load directly through the cervical spine (McGill 2010, ~700 N at C5-C6 at 60 kg).
    static let barbellSquat: AnatomicalProfile = {
        var p = squat
        p.loadedJoints = p.loadedJoints.map { jl in
            switch jl.joint {
            case .lumbarSpine:
                return JointLoad(joint: .lumbarSpine, compressionScore: 8, shearScore: 5,
                                 rotationalDemand: 1, ROMRequired: 15, isWeightBearing: true)
            case .knee:
                return JointLoad(joint: .knee, compressionScore: 8, shearScore: 5,
                                 rotationalDemand: 2, ROMRequired: 90, isWeightBearing: true)
            case .cervicalSpine:
                // Bar contact point at C7-T1 creates direct axial compression + shear
                return JointLoad(joint: .cervicalSpine, compressionScore: 6, shearScore: 4,
                                 rotationalDemand: 1, ROMRequired: 0, isWeightBearing: true)
            default: return jl
            }
        }
        return p
    }()

    static let hinge = AnatomicalProfile(
        primaryMovers: [.gluteusMaximus, .bicepsFemoris,
                        .semitendinosus, .semimembranosus, .erectorSpinae],
        synergists: [.latissimusDorsi, .quadratusLumborum],
        stabilizers: [.transverseAbdominis, .multifidus, .gluteusMedius,
                      .rhomboids, .trapeziusMiddle],
        antagonists: [.rectusAbdominis, .psoas, .iliacus],
        loadedJoints: [
            JointLoad(joint: .hip, compressionScore: 7, shearScore: 4,
                      rotationalDemand: 1, ROMRequired: 90, isWeightBearing: true),
            JointLoad(joint: .lumbarSpine, compressionScore: 8, shearScore: 6,
                      rotationalDemand: 1, ROMRequired: 20, isWeightBearing: true),
            JointLoad(joint: .knee, compressionScore: 3, shearScore: 2,
                      rotationalDemand: 1, ROMRequired: 20, isWeightBearing: true),
            // Isometric cervical hold required during hip-hinged position under load.
            // Deep cervical flexors must resist gravity; compression moderate.
            JointLoad(joint: .cervicalSpine, compressionScore: 4, shearScore: 3,
                      rotationalDemand: 1, ROMRequired: 0, isWeightBearing: false)
        ],
        stressedBones: [.axialCompression(bone: "L1–L5 Vertebrae", score: 8),
                        .shearForce(bone: "L4–L5", score: 6)],
        movementPlanes: [.sagittal],
        kineticChain: .closed
    )

    static let deadlift: AnatomicalProfile = {
        var p = hinge
        p.loadedJoints = p.loadedJoints.map { jl in
            switch jl.joint {
            case .lumbarSpine:
                return JointLoad(joint: .lumbarSpine, compressionScore: 9, shearScore: 7,
                                 rotationalDemand: 1, ROMRequired: 20, isWeightBearing: true)
            default: return jl
            }
        }
        p.stressedBones = [.axialCompression(bone: "L1–L5 Vertebrae", score: 9),
                           .shearForce(bone: "L4–L5", score: 7),
                           .axialCompression(bone: "Femur", score: 6)]
        return p
    }()

    static let horizontalPush = AnatomicalProfile(
        primaryMovers: [.pectoralisMajor, .anteriorDeltoid, .tricepsBrachii],
        synergists: [.serratusAnterior, .pectoralisMinor],
        stabilizers: [.rotatorCuffComposite, .transverseAbdominis],
        antagonists: [.latissimusDorsi, .rhomboids, .posteriorDeltoid],
        loadedJoints: [
            JointLoad(joint: .glenohumeral, compressionScore: 5, shearScore: 4,
                      rotationalDemand: 2, ROMRequired: 90, isWeightBearing: false),
            JointLoad(joint: .acromioclavicular, compressionScore: 3, shearScore: 2,
                      rotationalDemand: 1, ROMRequired: 20, isWeightBearing: false),
            JointLoad(joint: .elbow, compressionScore: 3, shearScore: 2,
                      rotationalDemand: 1, ROMRequired: 100, isWeightBearing: false),
            JointLoad(joint: .wrist, compressionScore: 3, shearScore: 1,
                      rotationalDemand: 1, ROMRequired: 30, isWeightBearing: false)
        ],
        stressedBones: [],
        movementPlanes: [.sagittal, .transverse],
        kineticChain: .open
    )

    static let benchPress: AnatomicalProfile = {
        var p = horizontalPush
        p.loadedJoints = p.loadedJoints.map { jl in
            jl.joint == .glenohumeral
                ? JointLoad(joint: .glenohumeral, compressionScore: 6, shearScore: 5,
                            rotationalDemand: 2, ROMRequired: 110, isWeightBearing: false)
                : jl
        }
        return p
    }()

    /// Overhead pressing — significantly higher shoulder and cervical demand.
    static let overheadPress = AnatomicalProfile(
        primaryMovers: [.anteriorDeltoid, .lateralDeltoid, .tricepsBrachii],
        synergists: [.serratusAnterior, .trapeziusUpper, .pectoralisMajor],
        stabilizers: [.rotatorCuffComposite, .transverseAbdominis,
                      .erectorSpinae, .deepCervicalFlexors],
        antagonists: [.latissimusDorsi, .pectoralisMinor],
        loadedJoints: [
            JointLoad(joint: .glenohumeral, compressionScore: 9, shearScore: 6,
                      rotationalDemand: 3, ROMRequired: 180, isWeightBearing: false),
            JointLoad(joint: .acromioclavicular, compressionScore: 7, shearScore: 4,
                      rotationalDemand: 2, ROMRequired: 30, isWeightBearing: false),
            JointLoad(joint: .scapulothoracic, compressionScore: 5, shearScore: 4,
                      rotationalDemand: 3, ROMRequired: 60, isWeightBearing: false),
            JointLoad(joint: .cervicalSpine, compressionScore: 5, shearScore: 3,
                      rotationalDemand: 2, ROMRequired: 10, isWeightBearing: false),
            JointLoad(joint: .lumbarSpine, compressionScore: 6, shearScore: 5,
                      rotationalDemand: 1, ROMRequired: 10, isWeightBearing: true)
        ],
        stressedBones: [.axialCompression(bone: "C1–C7 Vertebrae", score: 5),
                        .axialCompression(bone: "L1–L5 Vertebrae", score: 6)],
        movementPlanes: [.sagittal, .frontal],
        kineticChain: .open
    )

    static let horizontalPull = AnatomicalProfile(
        primaryMovers: [.latissimusDorsi, .rhomboids, .posteriorDeltoid,
                        .trapeziusMiddle, .bicepsBrachii],
        synergists: [.brachialis, .brachioradialis, .teresMajor],
        stabilizers: [.rotatorCuffComposite, .transverseAbdominis,
                      .erectorSpinae, .serratusAnterior],
        antagonists: [.pectoralisMajor, .anteriorDeltoid],
        loadedJoints: [
            JointLoad(joint: .glenohumeral, compressionScore: 5, shearScore: 3,
                      rotationalDemand: 2, ROMRequired: 90, isWeightBearing: false),
            JointLoad(joint: .scapulothoracic, compressionScore: 4, shearScore: 3,
                      rotationalDemand: 2, ROMRequired: 45, isWeightBearing: false),
            JointLoad(joint: .elbow, compressionScore: 3, shearScore: 2,
                      rotationalDemand: 1, ROMRequired: 100, isWeightBearing: false),
            JointLoad(joint: .lumbarSpine, compressionScore: 5, shearScore: 4,
                      rotationalDemand: 1, ROMRequired: 15, isWeightBearing: true),
            // Bent-over rows require sustained isometric cervical extension
            // against gravity — moderate cervical compression and shear.
            JointLoad(joint: .cervicalSpine, compressionScore: 3, shearScore: 3,
                      rotationalDemand: 1, ROMRequired: 0, isWeightBearing: false)
        ],
        stressedBones: [],
        movementPlanes: [.sagittal, .transverse],
        kineticChain: .open
    )

    static let pullUp: AnatomicalProfile = {
        var p = horizontalPull
        p.kineticChain = .closed
        p.loadedJoints = p.loadedJoints.map { jl in
            jl.joint == .glenohumeral
                ? JointLoad(joint: .glenohumeral, compressionScore: 6, shearScore: 4,
                            rotationalDemand: 3, ROMRequired: 180, isWeightBearing: false)
                : jl
        }
        return p
    }()

    static let lunge = AnatomicalProfile(
        primaryMovers: [.gluteusMaximus, .rectusFemoris, .vastusLateralis,
                        .vastusMedialis, .vastusIntermedius],
        synergists: [.bicepsFemoris, .gluteusMedius, .soleus],
        stabilizers: [.gluteusMedius, .transverseAbdominis, .multifidus,
                      .tibialisAnterior, .peroneals],
        antagonists: [.psoas, .iliacus, .rectusAbdominis],
        loadedJoints: [
            JointLoad(joint: .knee, compressionScore: 6, shearScore: 5,
                      rotationalDemand: 4, ROMRequired: 100, isWeightBearing: true),
            JointLoad(joint: .patellofemoral, compressionScore: 6, shearScore: 3,
                      rotationalDemand: 2, ROMRequired: 100, isWeightBearing: true),
            JointLoad(joint: .hip, compressionScore: 5, shearScore: 3,
                      rotationalDemand: 3, ROMRequired: 100, isWeightBearing: true),
            JointLoad(joint: .ankle, compressionScore: 5, shearScore: 3,
                      rotationalDemand: 3, ROMRequired: 30, isWeightBearing: true)
        ],
        stressedBones: [],
        movementPlanes: [.sagittal, .frontal],
        kineticChain: .closed
    )

    static let rotation = AnatomicalProfile(
        primaryMovers: [.externalOblique, .internalOblique, .quadratusLumborum],
        synergists: [.serratusAnterior, .latissimusDorsi],
        stabilizers: [.transverseAbdominis, .multifidus, .erectorSpinae],
        antagonists: [.rectusAbdominis],
        loadedJoints: [
            JointLoad(joint: .thoracicSpine, compressionScore: 4, shearScore: 4,
                      rotationalDemand: 8, ROMRequired: 30, isWeightBearing: false),
            JointLoad(joint: .lumbarSpine, compressionScore: 4, shearScore: 5,
                      rotationalDemand: 6, ROMRequired: 15, isWeightBearing: false),
            // Rotational movements couple with cervical rotation; the cervical spine
            // must resist the rotational moment — low-moderate cervical demand.
            JointLoad(joint: .cervicalSpine, compressionScore: 2, shearScore: 2,
                      rotationalDemand: 4, ROMRequired: 15, isWeightBearing: false)
        ],
        stressedBones: [.torsion(bone: "Lumbar Vertebrae", score: 5)],
        movementPlanes: [.transverse],
        kineticChain: .open
    )

    static let antiRotation = AnatomicalProfile(
        primaryMovers: [.transverseAbdominis, .internalOblique, .externalOblique],
        synergists: [.rectusAbdominis, .multifidus],
        stabilizers: [.erectorSpinae, .quadratusLumborum, .gluteusMedius],
        antagonists: [],
        loadedJoints: [
            JointLoad(joint: .lumbarSpine, compressionScore: 3, shearScore: 3,
                      rotationalDemand: 7, ROMRequired: 5, isWeightBearing: false)
        ],
        stressedBones: [],
        movementPlanes: [.transverse],
        kineticChain: .closed
    )

    /// Loaded carries (farmer, suitcase, yoke, trap-bar carry).
    ///
    /// Cervical load is deliberately low-to-moderate (score 2): the deep cervical
    /// flexors work isometrically to hold a neutral head position, which is the
    /// same mechanism used in cervical strengthening protocols. This makes carries
    /// therapeutic for mild/moderate cervical injuries and contraindicated only for
    /// severe/acute pain (severity cap for "neck" severe = 0, moderate cap = 2).
    ///
    /// The key difference from barbell squat (cervical=6): there is no bar-on-traps
    /// compressive contact point — load transfers through the arms and thoracic spine.
    static let loadedCarry = AnatomicalProfile(
        primaryMovers: [.trapeziusUpper, .erectorSpinae, .gluteusMaximus,
                        .quadratusLumborum, .wristFlexors],
        synergists: [.gluteusMedius, .latissimusDorsi, .rhomboids],
        stabilizers: [.transverseAbdominis, .multifidus, .deepCervicalFlexors,
                      .tibialisAnterior, .peroneals],
        antagonists: [],
        loadedJoints: [
            JointLoad(joint: .lumbarSpine, compressionScore: 6, shearScore: 3,
                      rotationalDemand: 3, ROMRequired: 5, isWeightBearing: true),
            JointLoad(joint: .hip, compressionScore: 5, shearScore: 2,
                      rotationalDemand: 2, ROMRequired: 10, isWeightBearing: true),
            // Isometric cervical hold in neutral — therapeutic load, not compressive.
            // cervicalLoad=2 passes mild cap (4) and moderate cap (2); blocked by severe cap (0).
            JointLoad(joint: .cervicalSpine, compressionScore: 2, shearScore: 1,
                      rotationalDemand: 1, ROMRequired: 0, isWeightBearing: false),
            JointLoad(joint: .wrist, compressionScore: 4, shearScore: 2,
                      rotationalDemand: 1, ROMRequired: 0, isWeightBearing: true)
        ],
        stressedBones: [.axialCompression(bone: "L1–L5 Vertebrae", score: 6)],
        movementPlanes: [.sagittal, .frontal],
        kineticChain: .closed
    )

    static let mobility = AnatomicalProfile(
        primaryMovers: [],
        synergists: [],
        stabilizers: [.transverseAbdominis, .multifidus],
        antagonists: [],
        loadedJoints: [],
        stressedBones: [],
        movementPlanes: [.multiplanar],
        kineticChain: .open
    )

    static let rehab = AnatomicalProfile(
        primaryMovers: [],
        synergists: [],
        stabilizers: [.transverseAbdominis, .multifidus, .gluteusMedius,
                      .deepCervicalFlexors],
        antagonists: [],
        loadedJoints: [],
        stressedBones: [],
        movementPlanes: [.multiplanar],
        kineticChain: .open
    )
}

// MARK: - Convenience: composite rotator-cuff stand-in
// The rotator cuff has 4 muscles; for stabilizer lists we often want
// "the cuff" as a collective. This extension lets us write `.rotatorCuffComposite`
// in profiles to mean "treat all 4 cuff muscles as stabilizers".

extension Muscle {
    /// Sentinel value that callers can expand into the 4 cuff muscles
    /// when constructing payloads. Same case-only enum can't have computed
    /// members, so this is implemented as a static set.
    static let rotatorCuffComposite: Muscle = .supraspinatus  // primary cuff representative

    static let rotatorCuffSet: Set<Muscle> = [
        .supraspinatus, .infraspinatus, .teresMinor, .subscapularis
    ]
}
