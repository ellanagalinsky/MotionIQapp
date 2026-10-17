import Foundation

// MARK: - InjuryCatalogEntry

struct InjuryCatalogEntry: Identifiable, Hashable {
    let catalogId: String
    let displayName: String
    let subRegion: String
    let injuryType: String
    let symptomsLocal: String
    let symptomsReferred: String?
    let dermatomeHint: String?
    let defaultRehabPhase: RehabPhase
    let defaultSeverity: Severity
    let requiresPhysician: Bool
    let isNeurological: Bool
    let redFlag: String?
    /// The BodyPart cases this catalog entry applies to.
    let bodyParts: [BodyPart]
    /// Restriction tokens (see `Exercise.matchesRestriction`) that apply at every
    /// severity for this diagnosis, e.g. overhead loading for cervical radiculopathy.
    var contraindicatedMovements: [String] = []

    var id: String { catalogId }
}

// MARK: - Catalog

enum InjuryCatalog {

    static let all: [InjuryCatalogEntry] = [

        // MARK: Cervical Spine
        .init(
            catalogId: "CERV_C1C2",
            displayName: "C1–C2 Instability / Atlas Pain",
            subRegion: "C1–C2",
            injuryType: "spinal_instability",
            symptomsLocal: "Occipital headache, upper neck stiffness",
            symptomsReferred: "Headache radiating to occiput / behind eyes",
            dermatomeHint: "Occiput, top of head",
            defaultRehabPhase: .acute,
            defaultSeverity: .severe,
            requiresPhysician: true,
            isNeurological: true,
            redFlag: "Drop attacks, dysphagia, bilateral upper-extremity weakness",
            bodyParts: [.cervicalSpineLeft, .cervicalSpineRight]
,
            contraindicatedMovements: ["overhead", "axial_compression", "heavy_pull", "shrug", "neck_load"]
        ),
        .init(
            catalogId: "CERV_C3C4",
            displayName: "C3–C4 Disc / Radiculopathy",
            subRegion: "C3–C4",
            injuryType: "radiculopathy",
            symptomsLocal: "Mid-neck pain, stiffness",
            symptomsReferred: "Shoulder cap pain, possible diaphragm irritation",
            dermatomeHint: "Shoulder top / clavicle",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: true,
            redFlag: "Bilateral symptoms, bladder/bowel changes",
            bodyParts: [.cervicalSpineLeft, .cervicalSpineRight]
,
            contraindicatedMovements: ["overhead", "axial_compression", "heavy_pull", "shrug", "neck_load"]
        ),
        .init(
            catalogId: "CERV_C5",
            displayName: "C5 Radiculopathy",
            subRegion: "C5",
            injuryType: "radiculopathy",
            symptomsLocal: "Lateral neck / shoulder pain",
            symptomsReferred: "Outer upper arm, deltoid weakness",
            dermatomeHint: "Lateral shoulder, upper arm",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: true,
            redFlag: "Severe deltoid weakness, bilateral symptoms",
            bodyParts: [.cervicalSpineLeft, .cervicalSpineRight, .shoulderLeft, .shoulderRight]
,
            contraindicatedMovements: ["overhead", "axial_compression", "heavy_pull", "shrug", "neck_load"]
        ),
        .init(
            catalogId: "CERV_C6",
            displayName: "C6 Radiculopathy",
            subRegion: "C6",
            injuryType: "radiculopathy",
            symptomsLocal: "Neck and lateral arm pain",
            symptomsReferred: "Thumb & index finger numbness / tingling",
            dermatomeHint: "Lateral forearm, thumb, index finger",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: true,
            redFlag: "Wrist extensor weakness, myelopathy signs",
            bodyParts: [.cervicalSpineLeft, .cervicalSpineRight, .forearmLeft, .forearmRight, .wristHandLeft, .wristHandRight]
,
            contraindicatedMovements: ["overhead", "axial_compression", "heavy_pull", "shrug", "neck_load"]
        ),
        .init(
            catalogId: "CERV_C7",
            displayName: "C7 Radiculopathy",
            subRegion: "C7",
            injuryType: "radiculopathy",
            symptomsLocal: "Posterior neck and triceps area pain",
            symptomsReferred: "Middle finger numbness, triceps weakness",
            dermatomeHint: "Posterior arm, middle finger",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: true,
            redFlag: "Significant triceps weakness, falls",
            bodyParts: [.cervicalSpineLeft, .cervicalSpineRight, .upperArmLeft, .upperArmRight]
,
            contraindicatedMovements: ["overhead", "axial_compression", "heavy_pull", "shrug", "neck_load"]
        ),
        .init(
            catalogId: "CERV_C8",
            displayName: "C8 Radiculopathy",
            subRegion: "C8",
            injuryType: "radiculopathy",
            symptomsLocal: "Inner arm and hand pain",
            symptomsReferred: "Ring & pinky finger numbness, grip weakness",
            dermatomeHint: "Medial forearm, ring & pinky fingers",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: true,
            redFlag: "Hand intrinsic weakness, Horner's syndrome",
            bodyParts: [.cervicalSpineLeft, .cervicalSpineRight, .forearmLeft, .forearmRight, .wristHandLeft, .wristHandRight]
,
            contraindicatedMovements: ["overhead", "axial_compression", "heavy_pull", "shrug", "neck_load"]
        ),

        // MARK: Thoracic Spine
        .init(
            catalogId: "THOR_T1T4",
            displayName: "Upper Thoracic (T1–T4) Pain",
            subRegion: "T1–T4",
            injuryType: "spinal_pain",
            symptomsLocal: "Upper back stiffness, inter-scapular pain",
            symptomsReferred: "Anterior chest or inner arm (T1)",
            dermatomeHint: "Inner upper arm (T1), chest wall (T2–T4)",
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Chest pain, signs of cardiac origin",
            bodyParts: [.upperBack, .chest]
        ),
        .init(
            catalogId: "THOR_T5T8",
            displayName: "Mid Thoracic (T5–T8) Pain",
            subRegion: "T5–T8",
            injuryType: "spinal_pain",
            symptomsLocal: "Mid-back pain, rib/costal stiffness",
            symptomsReferred: "Band-like chest wall pain",
            dermatomeHint: "Mid chest / epigastric",
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Sudden severe thoracic pain (aortic red flag)",
            bodyParts: [.upperBack]
        ),

        // MARK: Lumbar Spine
        .init(
            catalogId: "LUMB_L1L3",
            displayName: "L1–L3 Lumbar Pain / Radiculopathy",
            subRegion: "L1–L3",
            injuryType: "radiculopathy",
            symptomsLocal: "Upper lumbar and flank pain",
            symptomsReferred: "Groin, anterior thigh",
            dermatomeHint: "Inguinal region, anterior thigh",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: true,
            redFlag: "Bowel/bladder changes, saddle anaesthesia",
            bodyParts: [.lowerBack, .hipLeft, .hipRight]
        ),
        .init(
            catalogId: "LUMB_L4L5",
            displayName: "L4–L5 Disc / Radiculopathy",
            subRegion: "L4–L5",
            injuryType: "radiculopathy",
            symptomsLocal: "Lower lumbar / SI region pain",
            symptomsReferred: "Outer thigh, shin, dorsum of foot",
            dermatomeHint: "Medial shin (L4), dorsum foot (L5)",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: true,
            redFlag: "Foot drop, bilateral sciatica",
            bodyParts: [.lowerBack, .upperLegLeft, .upperLegRight, .lowerLegLeft, .lowerLegRight]
        ),
        .init(
            catalogId: "LUMB_L5S1",
            displayName: "L5–S1 Disc / Sciatica",
            subRegion: "L5–S1",
            injuryType: "radiculopathy",
            symptomsLocal: "Lower back and buttock pain",
            symptomsReferred: "Posterior thigh, calf, lateral foot / heel",
            dermatomeHint: "Posterior leg, lateral foot, heel",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: true,
            redFlag: "Bowel/bladder dysfunction, bilateral leg weakness",
            bodyParts: [.lowerBack, .hipLeft, .hipRight, .upperLegLeft, .upperLegRight, .lowerLegLeft, .lowerLegRight]
        ),

        // MARK: Sacral
        .init(
            catalogId: "SACR_PAIN",
            displayName: "Sacral / SI Joint Pain",
            subRegion: "Sacrum / SI Joint",
            injuryType: "joint_pain",
            symptomsLocal: "Deep buttock and sacral pain",
            symptomsReferred: "Posterior thigh, groin",
            dermatomeHint: "Perineum (S2–S4)",
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Saddle anaesthesia, loss of bladder control",
            bodyParts: [.lowerBack, .hipLeft, .hipRight]
        ),

        // MARK: Shoulder
        .init(
            catalogId: "SHLDR_RC",
            displayName: "Rotator Cuff Strain / Tear",
            subRegion: "Rotator Cuff",
            injuryType: "muscle_tendon",
            symptomsLocal: "Anterolateral shoulder pain with overhead motion",
            symptomsReferred: "Lateral arm pain",
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Complete tear with significant weakness — refer for imaging",
            bodyParts: [.shoulderLeft, .shoulderRight]
        ),
        .init(
            catalogId: "SHLDR_IMPINGE",
            displayName: "Shoulder Impingement",
            subRegion: "Subacromial Space",
            injuryType: "impingement",
            symptomsLocal: "Pain with arm elevation / reaching overhead",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: nil,
            bodyParts: [.shoulderLeft, .shoulderRight]
        ),
        .init(
            catalogId: "SHLDR_INSTAB",
            displayName: "Shoulder Instability / Dislocation",
            subRegion: "Glenohumeral Joint",
            injuryType: "instability",
            symptomsLocal: "Apprehension, clicking, giving way",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .acute,
            defaultSeverity: .severe,
            requiresPhysician: true,
            isNeurological: false,
            redFlag: "Acute dislocation — requires reduction before rehab",
            bodyParts: [.shoulderLeft, .shoulderRight]
        ),

        // MARK: Elbow
        .init(
            catalogId: "ELBOW_LAT",
            displayName: "Lateral Epicondylitis (Tennis Elbow)",
            subRegion: "Lateral Epicondyle",
            injuryType: "tendinopathy",
            symptomsLocal: "Lateral elbow pain with gripping / wrist extension",
            symptomsReferred: "Forearm extensor referral",
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: nil,
            bodyParts: [.elbowLeft, .elbowRight, .forearmLeft, .forearmRight]
        ),
        .init(
            catalogId: "ELBOW_MED",
            displayName: "Medial Epicondylitis (Golfer's Elbow)",
            subRegion: "Medial Epicondyle",
            injuryType: "tendinopathy",
            symptomsLocal: "Medial elbow pain with gripping / wrist flexion",
            symptomsReferred: "Forearm flexor referral",
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: nil,
            bodyParts: [.elbowLeft, .elbowRight, .forearmLeft, .forearmRight]
        ),

        // MARK: Wrist / Hand
        .init(
            catalogId: "WRIST_PAIN",
            displayName: "Wrist Sprain / Tendinopathy",
            subRegion: "Wrist",
            injuryType: "sprain",
            symptomsLocal: "Wrist pain with loading, extension, or flexion",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Scaphoid tenderness — rule out fracture",
            bodyParts: [.wristHandLeft, .wristHandRight]
        ),
        .init(
            catalogId: "FOREARM_PAIN",
            displayName: "Forearm Strain / Compartment Tightness",
            subRegion: "Forearm",
            injuryType: "muscle_strain",
            symptomsLocal: "Forearm ache with resistance or gripping",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Tense, non-compressible forearm — rule out exertional compartment syndrome",
            bodyParts: [.forearmLeft, .forearmRight]
        ),

        // MARK: Chest / Pec
        .init(
            catalogId: "PEC_STRAIN",
            displayName: "Pectoralis Strain / Tear",
            subRegion: "Pectoralis Major",
            injuryType: "muscle_tendon",
            symptomsLocal: "Anterior chest / axilla pain with pressing",
            symptomsReferred: "Inner arm bruising (complete tear)",
            dermatomeHint: nil,
            defaultRehabPhase: .acute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Complete pec major rupture — surgical referral",
            bodyParts: [.chest]
        ),

        // MARK: Hip / Glute
        .init(
            catalogId: "HIP_FLEX",
            displayName: "Hip Flexor Strain",
            subRegion: "Hip Flexors",
            injuryType: "muscle_strain",
            symptomsLocal: "Anterior hip / groin pain with hip flexion or sprinting",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: nil,
            bodyParts: [.hipLeft, .hipRight]
        ),
        .init(
            catalogId: "GLUTE_PAIN",
            displayName: "Gluteal / Piriformis Strain",
            subRegion: "Glutes / Piriformis",
            injuryType: "muscle_strain",
            symptomsLocal: "Deep buttock pain, worse with sitting or external rotation",
            symptomsReferred: "Posterior thigh (piriformis syndrome)",
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: nil,
            bodyParts: [.hipLeft, .hipRight]
        ),

        // MARK: Knee
        .init(
            catalogId: "KNEE_ACL",
            displayName: "ACL Sprain / Tear",
            subRegion: "ACL",
            injuryType: "ligament",
            symptomsLocal: "Anterior knee instability, giving way, swelling",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .acute,
            defaultSeverity: .severe,
            requiresPhysician: true,
            isNeurological: false,
            redFlag: "Complete ACL tear — surgical vs conservative decision needed",
            bodyParts: [.kneeLeft, .kneeRight]
        ),
        .init(
            catalogId: "KNEE_PATELLA",
            displayName: "Patellofemoral Pain / Patellar Tendinopathy",
            subRegion: "Patellofemoral",
            injuryType: "tendinopathy",
            symptomsLocal: "Anterior knee pain with stairs, squatting, prolonged sitting",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: nil,
            bodyParts: [.kneeLeft, .kneeRight]
        ),
        .init(
            catalogId: "KNEE_MENISCUS",
            displayName: "Meniscus Tear / Irritation",
            subRegion: "Meniscus",
            injuryType: "cartilage",
            symptomsLocal: "Joint-line pain, clicking, locking with deep flexion",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .acute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "True locking — refer for imaging",
            bodyParts: [.kneeLeft, .kneeRight]
        ),

        // MARK: Shin / Lower Leg
        .init(
            catalogId: "SHIN_SPLINTS",
            displayName: "Shin Splints (Medial Tibial Stress Syndrome)",
            subRegion: "Tibia",
            injuryType: "overuse",
            symptomsLocal: "Medial shin pain with running, worse early in activity",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .acute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Point-tender tibia — rule out stress fracture",
            bodyParts: [.lowerLegLeft, .lowerLegRight]
        ),
        .init(
            catalogId: "CALF_STRAIN",
            displayName: "Calf Strain (Gastrocnemius / Soleus)",
            subRegion: "Calf",
            injuryType: "muscle_strain",
            symptomsLocal: "Posterior calf pain, worse with plantarflexion or push-off",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .acute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Palpable gap or sudden pop — rule out Achilles tendon rupture",
            bodyParts: [.lowerLegLeft, .lowerLegRight, .ankleFootLeft, .ankleFootRight]
        ),

        // MARK: Ankle
        .init(
            catalogId: "ANKLE_SPRAIN",
            displayName: "Lateral Ankle Sprain",
            subRegion: "ATFL / CFL",
            injuryType: "ligament",
            symptomsLocal: "Lateral ankle pain, swelling, instability with inversion",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .acute,
            defaultSeverity: .moderate,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Ottawa rules positive — X-ray to rule out fracture",
            bodyParts: [.ankleFootLeft, .ankleFootRight]
        ),

        // MARK: Abdominal / Core
        .init(
            catalogId: "CORE_STRAIN",
            displayName: "Abdominal / Core Strain",
            subRegion: "Core",
            injuryType: "muscle_strain",
            symptomsLocal: "Abdominal pain with trunk flexion, rotation, or Valsalva",
            symptomsReferred: nil,
            dermatomeHint: nil,
            defaultRehabPhase: .acute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: "Hernia presentation — refer to physician",
            bodyParts: [.coreAbs]

        ),
        .init(
            catalogId: "NECK_TRAP",
            displayName: "Neck / Trapezius Strain",
            subRegion: "Cervicothoracic Junction",
            injuryType: "muscle_strain",
            symptomsLocal: "Upper trapezius tightness, levator scapulae pain",
            symptomsReferred: "Occipital headache, shoulder referral",
            dermatomeHint: nil,
            defaultRehabPhase: .subacute,
            defaultSeverity: .mild,
            requiresPhysician: false,
            isNeurological: false,
            redFlag: nil,
            bodyParts: [.cervicalSpineLeft, .cervicalSpineRight, .upperBack, .shoulderLeft, .shoulderRight]
,
            contraindicatedMovements: ["overhead", "heavy_pull"] // slow shrugs help trapezius myalgia (Andersen 2008)
        ),
    ]

    // MARK: - Lookup helpers

    static func entries(for bodyPart: BodyPart) -> [InjuryCatalogEntry] {
        all.filter { $0.bodyParts.contains(bodyPart) }
    }

    static func entry(for catalogId: String) -> InjuryCatalogEntry? {
        all.first { $0.catalogId == catalogId }
    }

    static var groupedByRegion: [(region: String, entries: [InjuryCatalogEntry])] {
        let order = [
            "Cervical Spine", "Thoracic Spine", "Lumbar Spine", "Sacral",
            "Shoulder", "Elbow", "Wrist / Hand", "Chest / Pec",
            "Hip / Glute", "Knee", "Shin / Lower Leg", "Ankle", "Core"
        ]
        let regionMap: [(region: String, bodyParts: [BodyPart])] = [
            ("Cervical Spine", [.cervicalSpineLeft, .cervicalSpineRight]),
            ("Thoracic Spine", [.upperBack]),
            ("Lumbar Spine", [.lowerBack]),
            ("Sacral", [.lowerBack, .hipLeft, .hipRight]),
            ("Shoulder", [.shoulderLeft, .shoulderRight]),
            ("Elbow", [.elbowLeft, .elbowRight]),
            ("Wrist / Hand", [.wristHandLeft, .wristHandRight, .forearmLeft, .forearmRight]),
            ("Chest / Pec", [.chest]),
            ("Hip / Glute", [.hipLeft, .hipRight]),
            ("Knee", [.kneeLeft, .kneeRight]),
            ("Shin / Lower Leg", [.lowerLegLeft, .lowerLegRight]),
            ("Ankle", [.ankleFootLeft, .ankleFootRight]),
            ("Core", [.coreAbs]),
        ]
        var seen = Set<String>()
        return regionMap.compactMap { pair in
            let entries = all.filter { entry in
                !seen.contains(entry.catalogId) &&
                entry.bodyParts.contains(where: { pair.bodyParts.contains($0) })
            }
            entries.forEach { seen.insert($0.catalogId) }
            guard !entries.isEmpty else { return nil }
            return (region: pair.region, entries: entries)
        }
    }
}
