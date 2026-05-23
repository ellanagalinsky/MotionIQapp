import SwiftUI

enum BodyPart: String, Codable, CaseIterable, Identifiable, Hashable {
    // Cervical Spine
    case cervicalSpineLeft
    case cervicalSpineRight
    
    // Shoulders
    case shoulderLeft
    case shoulderRight
    
    // Torso - front
    case chest
    case coreAbs
    
    // Torso - back
    case upperBack
    case lowerBack
    
    // Arms
    case upperArmLeft
    case upperArmRight
    case elbowLeft
    case elbowRight
    case forearmLeft
    case forearmRight
    case wristHandLeft
    case wristHandRight
    
    // Hips
    case hipLeft
    case hipRight
    
    // Upper Legs
    case upperLegLeft
    case upperLegRight
    
    // Knees
    case kneeLeft
    case kneeRight
    
    // Lower Legs
    case lowerLegLeft
    case lowerLegRight
    
    // Ankles / Feet
    case ankleFootLeft
    case ankleFootRight
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .cervicalSpineLeft: "Left Cervical Spine"
        case .cervicalSpineRight: "Right Cervical Spine"
        case .shoulderLeft: "Left Shoulder"
        case .shoulderRight: "Right Shoulder"
        case .chest: "Chest"
        case .coreAbs: "Core / Abs"
        case .upperBack: "Upper Back"
        case .lowerBack: "Lower Back"
        case .upperArmLeft: "Left Upper Arm"
        case .upperArmRight: "Right Upper Arm"
        case .elbowLeft: "Left Elbow"
        case .elbowRight: "Right Elbow"
        case .forearmLeft: "Left Forearm"
        case .forearmRight: "Right Forearm"
        case .wristHandLeft: "Left Wrist / Hand"
        case .wristHandRight: "Right Wrist / Hand"
        case .hipLeft: "Left Hip"
        case .hipRight: "Right Hip"
        case .upperLegLeft: "Left Thigh"
        case .upperLegRight: "Right Thigh"
        case .kneeLeft: "Left Knee"
        case .kneeRight: "Right Knee"
        case .lowerLegLeft: "Left Lower Leg"
        case .lowerLegRight: "Right Lower Leg"
        case .ankleFootLeft: "Left Ankle / Foot"
        case .ankleFootRight: "Right Ankle / Foot"
        }
    }
    
    var isFrontView: Bool {
        switch self {
        case .chest, .coreAbs: true
        case .upperBack, .lowerBack: false
        default: true // Most bilateral parts appear on both views
        }
    }
    
    var isBackView: Bool {
        switch self {
        case .chest, .coreAbs: false
        case .upperBack, .lowerBack: true
        default: true
        }
    }
    
    var mirrorPart: BodyPart? {
        switch self {
        case .cervicalSpineLeft: .cervicalSpineRight
        case .cervicalSpineRight: .cervicalSpineLeft
        case .shoulderLeft: .shoulderRight
        case .shoulderRight: .shoulderLeft
        case .upperArmLeft: .upperArmRight
        case .upperArmRight: .upperArmLeft
        case .elbowLeft: .elbowRight
        case .elbowRight: .elbowLeft
        case .forearmLeft: .forearmRight
        case .forearmRight: .forearmLeft
        case .wristHandLeft: .wristHandRight
        case .wristHandRight: .wristHandLeft
        case .hipLeft: .hipRight
        case .hipRight: .hipLeft
        case .upperLegLeft: .upperLegRight
        case .upperLegRight: .upperLegLeft
        case .kneeLeft: .kneeRight
        case .kneeRight: .kneeLeft
        case .lowerLegLeft: .lowerLegRight
        case .lowerLegRight: .lowerLegLeft
        case .ankleFootLeft: .ankleFootRight
        case .ankleFootRight: .ankleFootLeft
        default: nil
        }
    }
    
    /// The muscle groups that this body region contains.
    /// Used to link tapped regions to exercises, injuries, and restrictions.
    var muscleGroups: [MuscleGroup] {
        switch self {
        case .cervicalSpineLeft,
             .cervicalSpineRight:  [.neck, .traps]
        case .shoulderLeft,
             .shoulderRight:    [.shoulders, .rotatorCuff, .traps]
        case .chest:            [.chest]
        case .coreAbs:          [.core, .obliques]
        case .upperBack:        [.upperBack, .lats, .rhomboids, .traps]
        case .lowerBack:        [.lowerBack]
        case .upperArmLeft,
             .upperArmRight:    [.biceps, .triceps]
        case .elbowLeft,
             .elbowRight:       [.biceps, .triceps]
        case .forearmLeft,
             .forearmRight:     [.forearms]
        case .wristHandLeft,
             .wristHandRight:   [.forearms]
        case .hipLeft,
             .hipRight:         [.glutes, .hipFlexors, .adductors, .abductors]
        case .upperLegLeft,
             .upperLegRight:    [.quadriceps, .hamstrings, .adductors]
        case .kneeLeft,
             .kneeRight:        [.quadriceps, .hamstrings]
        case .lowerLegLeft,
             .lowerLegRight:    [.calves, .tibialis]
        case .ankleFootLeft,
             .ankleFootRight:   [.calves, .tibialis]
        }
    }
    
    /// The primary display muscle group for this region (used for labels).
    var primaryMuscleGroup: MuscleGroup {
        switch self {
        case .cervicalSpineLeft,
             .cervicalSpineRight:               .neck
        case .shoulderLeft, .shoulderRight:     .shoulders
        case .chest:                            .chest
        case .coreAbs:                          .core
        case .upperBack:                        .upperBack
        case .lowerBack:                        .lowerBack
        case .upperArmLeft, .upperArmRight:     .biceps
        case .elbowLeft, .elbowRight:           .biceps
        case .forearmLeft, .forearmRight:        .forearms
        case .wristHandLeft, .wristHandRight:   .forearms
        case .hipLeft, .hipRight:               .glutes
        case .upperLegLeft, .upperLegRight:     .quadriceps
        case .kneeLeft, .kneeRight:             .quadriceps
        case .lowerLegLeft, .lowerLegRight:     .calves
        case .ankleFootLeft, .ankleFootRight:   .calves
        }
    }
    
    /// Color for injured region based on severity
    static func severityColor(for severity: Severity) -> Color {
        switch severity {
        case .mild: MIQColors.severityMild
        case .moderate: MIQColors.severityModerate
        case .severe: MIQColors.severitySevere
        }
    }
    
    /// Front-view parts for the body diagram
    static let frontParts: [BodyPart] = [
        .cervicalSpineLeft, .cervicalSpineRight,
        .shoulderLeft, .shoulderRight, .chest, .coreAbs,
        .upperArmLeft, .upperArmRight, .elbowLeft, .elbowRight,
        .forearmLeft, .forearmRight, .wristHandLeft, .wristHandRight,
        .hipLeft, .hipRight, .upperLegLeft, .upperLegRight,
        .kneeLeft, .kneeRight, .lowerLegLeft, .lowerLegRight,
        .ankleFootLeft, .ankleFootRight
    ]

    /// Back-view parts for the body diagram
    static let backParts: [BodyPart] = [
        .cervicalSpineLeft, .cervicalSpineRight,
        .shoulderLeft, .shoulderRight, .upperBack, .lowerBack,
        .upperArmLeft, .upperArmRight, .elbowLeft, .elbowRight,
        .forearmLeft, .forearmRight, .wristHandLeft, .wristHandRight,
        .hipLeft, .hipRight, .upperLegLeft, .upperLegRight,
        .kneeLeft, .kneeRight, .lowerLegLeft, .lowerLegRight,
        .ankleFootLeft, .ankleFootRight
    ]
}
