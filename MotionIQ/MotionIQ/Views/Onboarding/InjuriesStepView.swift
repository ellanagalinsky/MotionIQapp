import SwiftUI

/// Tap the body where it hurts, then say what it is, how bad, and what it feels
/// like. Replaces the old list-based injury step.
struct InjuriesStepView: View {
    @Binding var injuries: [Injury]
    @State private var pending: PendingRegion?

    private struct PendingRegion: Identifiable {
        let id = UUID()
        let bodyPart: BodyPart
        let side: Side
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                MIQFlowHeader(
                    eyebrow: "Your body",
                    title: "Where does it hurt?",
                    subtitle: "Tap the spot. Add as many as you need, or skip.",
                    compact: true
                )

                BodyRegionPickerView { part, sideHint in
                    pending = PendingRegion(bodyPart: part, side: Self.side(from: sideHint))
                }

                if !injuries.isEmpty {
                    VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                        Text("Added".uppercased())
                            .font(.miqEyebrow)
                            .tracking(1.4)
                            .foregroundStyle(Color.miqTextTertiary)
                        ForEach(injuries) { injury in
                            InjurySummaryCard(injury: injury) {
                                withAnimation(DesignSystem.Animation.quick) {
                                    injuries.removeAll { $0.id == injury.id }
                                }
                            }
                        }
                    }
                }

                ClinicalNotice(text: ClinicalNotice.notMedicalAdvice)
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.md)
            .padding(.bottom, MIQSpacing.xl)
        }
        .sheet(item: $pending) { region in
            InjuryEntrySheet(bodyPart: region.bodyPart, side: region.side) { injury in
                withAnimation(DesignSystem.Animation.quick) {
                    injuries.removeAll { $0.bodyPart == injury.bodyPart && $0.side == injury.side }
                    injuries.append(injury)
                }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    static func side(from hint: BodySide?) -> Side {
        switch hint {
        case .left:  .left
        case .right: .right
        case .both:  .both
        case .none:  .center
        }
    }
}

// MARK: - Summary card

struct InjurySummaryCard: View {
    let injury: Injury
    let onRemove: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: MIQSpacing.md) {
            Circle()
                .fill(injury.severity.color)
                .frame(width: 12, height: 12)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 4) {
                Text(injury.spokenName)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.miqTextPrimary)
                Text(detail)
                    .font(.miqBodySm)
                    .foregroundStyle(Color.miqTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if injury.needsClinician {
                    Label("See a clinician before training this", systemImage: "stethoscope")
                        .font(.miqCaption.weight(.semibold))
                        .foregroundStyle(Color.miqDanger)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.miqTextSecondary)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Color.miqSurfaceOverlay))
            }
            .buttonStyle(ScaleButtonStyle())
        }
        .padding(MIQSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.miqSurfaceElevated)
        )
    }

    private var detail: String {
        var parts = [injury.severity.displayName]
        if !injury.symptoms.isEmpty {
            parts.append(injury.symptoms.map(\.displayName).joined(separator: ", "))
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Entry sheet

struct InjuryEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    let bodyPart: BodyPart
    let side: Side
    let onSave: (Injury) -> Void

    @State private var selectedEntry: InjuryCatalogEntry?
    @State private var severity: Severity?
    @State private var symptoms: Set<InjurySymptom> = []
    @State private var notes = ""

    private var entries: [InjuryCatalogEntry] { InjuryCatalog.entries(for: bodyPart) }

    /// "Left knee" — but body parts that already carry their side ("Left Knee") are left alone.
    private var regionName: String {
        let name = bodyPart.displayName
        if name.hasPrefix("Left ") || name.hasPrefix("Right ") { return name }
        switch side {
        case .left:  return "Left \(name.lowercased())"
        case .right: return "Right \(name.lowercased())"
        default:     return name
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: MIQSpacing.xl) {
                    MIQFlowHeader(eyebrow: regionName, title: "Tell us about it.")
                        .padding(.top, MIQSpacing.lg)

                    if !entries.isEmpty {
                        section("What is it?") {
                            VStack(spacing: MIQSpacing.xs) {
                                ForEach(entries) { entry in
                                    MIQChoiceCard(
                                        title: entry.displayName,
                                        subtitle: entry.symptomsLocal,
                                        isSelected: selectedEntry?.catalogId == entry.catalogId
                                    ) {
                                        selectedEntry = selectedEntry?.catalogId == entry.catalogId ? nil : entry
                                        if severity == nil { severity = entry.defaultSeverity }
                                    }
                                }
                                MIQChoiceCard(
                                    title: "Not sure, it just hurts",
                                    subtitle: "We'll treat the whole area carefully",
                                    isSelected: selectedEntry == nil
                                ) { selectedEntry = nil }
                            }
                        }
                    }

                    if let flag = selectedEntry?.redFlag {
                        Label(flag, systemImage: "exclamationmark.triangle.fill")
                            .font(.miqBodySmMed)
                            .foregroundStyle(Color.miqCaution)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if selectedEntry?.requiresPhysician == true {
                        Label("See a physician before starting rehab for this one.", systemImage: "stethoscope")
                            .font(.miqBodySmMed)
                            .foregroundStyle(Color.miqDanger)
                    }
                    // Red flags from the answers themselves, catalog entry or not
                    if symptoms.contains(.numbnessTingling) || symptoms.contains(.instability) || severity == .severe {
                        Label("Numbness, tingling, giving way or severe pain can mean a nerve or ligament problem. Get it checked by a clinician before training it.",
                              systemImage: "stethoscope")
                            .font(.miqBodySmMed)
                            .foregroundStyle(Color.miqDanger)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    section("How bad is it?") {
                        VStack(spacing: MIQSpacing.xs) {
                            ForEach(Severity.allCases) { level in
                                MIQChoiceCard(
                                    icon: level.icon,
                                    title: level.displayName,
                                    subtitle: level.description,
                                    isSelected: severity == level
                                ) { severity = level }
                            }
                        }
                    }

                    section("What does it feel like?") {
                        MIQChipFlow {
                            ForEach(InjurySymptom.allCases) { symptom in
                                MIQToggleChip(title: symptom.displayName, isSelected: symptoms.contains(symptom)) {
                                    if symptoms.contains(symptom) { symptoms.remove(symptom) } else { symptoms.insert(symptom) }
                                }
                            }
                        }
                    }

                    MIQField(label: "Anything else (optional)", text: $notes,
                             placeholder: "e.g. started after a deadlift session", autocapitalization: .sentences)
                }
                .padding(.horizontal, MIQSpacing.lg)
                .padding(.bottom, MIQSpacing.xl)
            }

            VStack(spacing: MIQSpacing.sm) {
                MIQPillButton(title: "Add this injury", isDisabled: severity == nil, action: save)
                Button("Cancel") { dismiss() }
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.miqTextSecondary)
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.sm)
            .padding(.bottom, MIQSpacing.md)
            .background(Color.miqBackground)
        }
        .background(Color.miqBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Color.miqTextPrimary)
            content()
        }
    }

    private func save() {
        guard let severity else { return }
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(Injury(
            name: selectedEntry?.displayName ?? bodyPart.displayName,
            bodyPart: bodyPart,
            side: side,
            severity: severity,
            notes: trimmed.isEmpty ? nil : trimmed,
            catalogId: selectedEntry?.catalogId,
            symptoms: InjurySymptom.allCases.filter { symptoms.contains($0) }
        ))
        dismiss()
    }
}

#Preview {
    InjuriesStepView(injuries: .constant([
        Injury(name: "Patellar Tendinitis", bodyPart: .kneeLeft, side: .left, severity: .moderate,
               symptoms: [.painWithMovement, .stiffness])
    ]))
    .background(Color.miqBackground)
    .preferredColorScheme(.dark)
}
