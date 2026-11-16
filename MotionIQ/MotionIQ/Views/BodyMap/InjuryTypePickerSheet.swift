import SwiftUI

// MARK: - Injury Type

enum InjuryType: String, CaseIterable, Identifiable {
    case fracture       = "fracture"
    case dislocation    = "dislocation"
    case sprainStrain   = "sprain_strain"
    case nerve          = "nerve"
    case disc           = "disc"
    case pain           = "pain"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fracture:    return "Fracture"
        case .dislocation: return "Dislocation"
        case .sprainStrain: return "Sprain or Strain"
        case .nerve:       return "Nerve Pain / Numbness"
        case .disc:        return "Disc / Herniation"
        case .pain:        return "General Pain or Tightness"
        }
    }

    var icon: String {
        switch self {
        case .fracture:    return "bolt.fill"
        case .dislocation: return "arrow.triangle.2.circlepath"
        case .sprainStrain: return "bandage.fill"
        case .nerve:       return "waveform.path.ecg"
        case .disc:        return "circle.grid.2x1.fill"
        case .pain:        return "hand.raised.fill"
        }
    }

    var description: String {
        switch self {
        case .fracture:    return "Broken or cracked bone — confirmed or suspected"
        case .dislocation: return "Joint knocked out of normal position"
        case .sprainStrain: return "Torn or overstretched ligament, tendon, or muscle"
        case .nerve:       return "Shooting pain, numbness, or tingling down the limb"
        case .disc:        return "Disc bulge or herniation pressing on a nerve"
        case .pain:        return "Aching, tightness, or soreness without a specific diagnosis"
        }
    }

    /// Whether to show the physician warning banner for this type.
    var requiresPhysicianWarning: Bool {
        switch self {
        case .fracture, .dislocation: return true
        default: return false
        }
    }

    /// Whether nerve/disc symptoms need a physician flag.
    var requiresNeurologicalWarning: Bool {
        switch self {
        case .nerve, .disc: return true
        default: return false
        }
    }

    /// Suggested catalogId for the selected body region + injury type.
    /// Helps pre-select the right catalog entry in the detail sheet.
    func suggestedCatalogId(for bodyPart: BodyPart) -> String? {
        switch self {
        case .fracture:
            switch bodyPart {
            case .wristHandLeft, .wristHandRight:   return "WRIST_FRACTURE"
            case .hipLeft, .hipRight:               return "HIP_FRACTURE"
            case .ankleFootLeft, .ankleFootRight:   return "FOOT_FRACTURE"
            case .elbowLeft, .elbowRight:           return "ELBOW_FRACTURE"
            default: return nil
            }
        case .dislocation:
            switch bodyPart {
            case .shoulderLeft, .shoulderRight:     return "SHOULDER_DISLO"
            case .kneeLeft, .kneeRight:             return "KNEE_DISLO"
            default: return nil
            }
        case .sprainStrain:
            switch bodyPart {
            case .ankleFootLeft, .ankleFootRight:   return "ANKLE_SPRAIN"
            case .kneeLeft, .kneeRight:             return "KNEE_PAIN"
            case .shoulderLeft, .shoulderRight:     return "SHOULDER_PAIN"
            case .elbowLeft, .elbowRight:           return "ELBOW_PAIN"
            case .wristHandLeft, .wristHandRight:   return "HAND_PAIN"
            case .hipLeft, .hipRight:               return "HIP_TIGHTNESS"
            case .chest:                            return "PEC_INJURY"
            case .coreAbs:                          return "ABD_INJURY"
            case .upperLegLeft, .upperLegRight:     return "GLUTE_INJURY"
            case .lowerLegLeft, .lowerLegRight:     return "CALF_STRAIN"
            default: return nil
            }
        case .nerve:
            switch bodyPart {
            case .cervicalSpineLeft, .cervicalSpineRight: return "CERV_C7"
            case .lowerBack:                        return "LUMB_L4L5"
            case .upperBack:                        return "THOR_T1T2"
            case .elbowLeft, .elbowRight:           return "FOREARM_PAIN"
            case .wristHandLeft, .wristHandRight:   return "HAND_PAIN"
            default: return nil
            }
        case .disc:
            switch bodyPart {
            case .cervicalSpineLeft, .cervicalSpineRight: return "CERV_C7"
            case .lowerBack:                        return "LUMB_L4L5"
            case .upperBack:                        return "THOR_T1T2"
            default: return nil
            }
        case .pain:
            switch bodyPart {
            case .cervicalSpineLeft, .cervicalSpineRight: return "NECK_TENSION"
            case .shoulderLeft, .shoulderRight:     return "SHOULDER_PAIN"
            case .kneeLeft, .kneeRight:             return "KNEE_PAIN"
            case .hipLeft, .hipRight:               return "HIP_PAIN"
            case .lowerBack:                        return "LUMB_L4L5"
            case .upperBack:                        return "THOR_T1T2"
            case .elbowLeft, .elbowRight:           return "ELBOW_PAIN"
            case .ankleFootLeft, .ankleFootRight:   return "ANKLE_SPRAIN"
            case .upperLegLeft, .upperLegRight:     return "GLUTE_INJURY"
            default: return nil
            }
        }
    }
}

// MARK: - Sheet

/// Bottom sheet shown immediately when the user taps a body region.
/// Asks "what kind of injury?" before opening the full detail form.
/// Shows a physician warning for serious types — does NOT block the flow.
struct InjuryTypePickerSheet: View {
    let bodyPart: BodyPart
    /// Called when the user picks a type; carries the selected type and
    /// a suggested catalog ID so the detail form can pre-fill.
    let onSelect: (InjuryType, String?) -> Void
    let onDismiss: () -> Void

    @State private var selectedType: InjuryType? = nil

    var body: some View {
        VStack(spacing: 0) {
            // Handle bar
            Capsule()
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 36, height: 4)
                .padding(.top, 12)
                .padding(.bottom, 20)

            // Region label
            HStack(spacing: 8) {
                Image(systemName: "mappin.circle.fill")
                    .foregroundStyle(DesignSystem.Colors.accent)
                Text(bodyPart.displayName)
                    .font(.headline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
            }

            Text("What type of injury?")
                .font(.subheadline)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .padding(.top, 2)
                .padding(.bottom, 20)

            // The choices scroll and Continue stays pinned below them. Laid
            // out as one column the button fell off the bottom of the
            // half-height sheet as soon as a type was picked.
            ScrollView {
                VStack(spacing: 8) {
                    // Warning banner (shown when a serious type is selected)
                    if let type = selectedType, type.requiresPhysicianWarning {
                        physicianWarningBanner(type: type)
                            .padding(.bottom, 8)
                            .transition(.opacity)
                    } else if let type = selectedType, type.requiresNeurologicalWarning {
                        neurologicalWarningBanner
                            .padding(.bottom, 8)
                            .transition(.opacity)
                    }

                    ForEach(InjuryType.allCases) { type in
                        typeRow(type)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }

            if let type = selectedType {
                Button {
                    onSelect(type, type.suggestedCatalogId(for: bodyPart))
                } label: {
                    Text("Continue")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(DesignSystem.Colors.accent)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedType)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(24)
        .background(DesignSystem.Colors.background)
    }

    // MARK: - Type Row

    private func typeRow(_ type: InjuryType) -> some View {
        let isSelected = selectedType == type
        return Button {
            withAnimation {
                selectedType = (selectedType == type) ? nil : type
            }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.surface)
                        .frame(width: 40, height: 40)
                    Image(systemName: type.icon)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(isSelected ? .white : DesignSystem.Colors.textSecondary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(type.displayName)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                    Text(type.description)
                        .font(.caption)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                        .lineLimit(2)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DesignSystem.Colors.accent)
                        .font(.system(size: 18))
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected
                          ? DesignSystem.Colors.accent.opacity(0.08)
                          : DesignSystem.Colors.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        isSelected ? DesignSystem.Colors.accent.opacity(0.4) : Color.clear,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Warning Banners

    private func physicianWarningBanner(type: InjuryType) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "cross.case.fill")
                .font(.system(size: 16))
                .foregroundStyle(DesignSystem.Colors.error)

            VStack(alignment: .leading, spacing: 3) {
                Text("See a physician before training")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignSystem.Colors.error)
                Text(type == .fracture
                     ? "A suspected fracture needs imaging before any loading. The app will adjust your program to be upper-body-only and avoid impact until you're cleared."
                     : "A dislocation needs orthopaedic assessment. The app will remove high-risk movements but you should get clearance before returning to sport.")
                    .font(.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(DesignSystem.Colors.error.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(DesignSystem.Colors.error.opacity(0.2), lineWidth: 0.5)
        )
    }

    private var neurologicalWarningBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundStyle(Color.orange)

            VStack(alignment: .leading, spacing: 3) {
                Text("Nerve symptoms need monitoring")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.orange)
                Text("If you have constant or worsening numbness, tingling, or weakness in a limb, see a physician. The app will remove axial compression and nerve-loading exercises.")
                    .font(.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(Color.orange.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.orange.opacity(0.2), lineWidth: 0.5)
        )
    }
}

#Preview {
    Color.gray.opacity(0.2)
        .sheet(isPresented: .constant(true)) {
            InjuryTypePickerSheet(
                bodyPart: .cervicalSpineLeft,
                onSelect: { _, _ in },
                onDismiss: {}
            )
        }
}
