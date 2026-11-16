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
            InjuryEntrySheet(
                bodyPart: region.bodyPart,
                side: region.side,
                // Tapping a spot already added opens it to change
                existing: injuries.first { $0.bodyPart == region.bodyPart && $0.side == region.side },
                onSave: { injury in
                    withAnimation(DesignSystem.Animation.quick) {
                        injuries.removeAll { $0.bodyPart == injury.bodyPart && $0.side == injury.side }
                        injuries.append(injury)
                    }
                },
                onRemove: {
                    withAnimation(DesignSystem.Animation.quick) {
                        injuries.removeAll { $0.bodyPart == region.bodyPart && $0.side == region.side }
                    }
                }
            )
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
        var parts = [injury.severity.displayName, "Started \(injury.onset.title.lowercased())"]
        if !injury.symptoms.isEmpty {
            parts.append(injury.symptoms.map(\.displayName).joined(separator: ", "))
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Entry sheet

/// The one screen for describing an injury: what it is, how bad, when it
/// started and what it feels like. First-run setup, the Body tab and the
/// Profile all use it, to add an injury or to change one.
struct InjuryEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    let bodyPart: BodyPart
    let side: Side
    /// The injury being changed; nil when adding one.
    let existing: Injury?
    let onSave: (Injury) -> Void
    /// Shown as "Remove this injury" when changing one.
    let onRemove: (() -> Void)?

    @State private var selectedEntry: InjuryCatalogEntry?
    @State private var severity: Severity?
    @State private var onset: InjuryOnset?
    @State private var symptoms: Set<InjurySymptom>
    @State private var notes: String

    private var entries: [InjuryCatalogEntry] { InjuryCatalog.entries(for: bodyPart) }

    /// - Parameter suggestedCatalogId: a diagnosis to start on (the Body
    ///   tab's type picker suggests one).
    init(
        bodyPart: BodyPart,
        side: Side,
        existing: Injury? = nil,
        suggestedCatalogId: String? = nil,
        onSave: @escaping (Injury) -> Void,
        onRemove: (() -> Void)? = nil
    ) {
        self.bodyPart = bodyPart
        self.side = side
        self.existing = existing
        self.onSave = onSave
        self.onRemove = onRemove
        let entry = (existing?.catalogId ?? suggestedCatalogId).flatMap { id in
            InjuryCatalog.entries(for: bodyPart).first { $0.catalogId == id }
        }
        _selectedEntry = State(initialValue: entry)
        _severity = State(initialValue: existing?.severity ?? entry?.defaultSeverity)
        _onset = State(initialValue: existing?.onset)
        _symptoms = State(initialValue: Set(existing?.symptoms ?? []))
        _notes = State(initialValue: existing?.notes ?? "")
    }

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
                    MIQFlowHeader(eyebrow: regionName, title: existing == nil ? "Tell us about it." : "Update it.")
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

                    section("When did it start?") {
                        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                            MIQChipFlow {
                                ForEach(InjuryOnset.allCases) { choice in
                                    MIQToggleChip(title: choice.title, isSelected: onset == choice) {
                                        onset = choice
                                    }
                                }
                            }
                            Text("A newer injury gets gentler work. The plan opens up as it heals.")
                                .font(.miqCaption)
                                .foregroundStyle(Color.miqTextTertiary)
                                .fixedSize(horizontal: false, vertical: true)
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
                if let missing {
                    Text(missing)
                        .font(.miqCaption)
                        .foregroundStyle(Color.miqTextTertiary)
                }
                MIQPillButton(title: existing == nil ? "Add this injury" : "Save changes",
                              isDisabled: missing != nil, action: save)
                HStack(spacing: MIQSpacing.xl) {
                    Button("Cancel") { dismiss() }
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.miqTextSecondary)
                    if existing != nil, let onRemove {
                        Button("Remove this injury") {
                            onRemove()
                            dismiss()
                        }
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.miqDanger)
                    }
                }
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

    /// What still has to be answered before the injury can be saved.
    private var missing: String? {
        switch (severity, onset) {
        case (nil, nil): "Choose how bad it is and when it started."
        case (nil, _):   "Choose how bad it is."
        case (_, nil):   "Choose when it started."
        default:         nil
        }
    }

    private func save() {
        guard let severity, let onset else { return }
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        // Changing an injury keeps everything this screen does not ask about:
        // its id, pain score, cleared milestones and whether it is active
        var injury = existing ?? Injury(bodyPart: bodyPart, side: side)
        if let selectedEntry {
            injury.name = selectedEntry.displayName
        } else if existing?.catalogId != nil || injury.name.isEmpty {
            // No diagnosis picked (or one un-picked): the region names it
            injury.name = bodyPart.displayName
        }
        injury.severity = severity
        injury.notes = trimmed.isEmpty ? nil : trimmed
        injury.catalogId = selectedEntry?.catalogId
        injury.symptoms = InjurySymptom.allCases.filter { symptoms.contains($0) }
        // The start date moves only when the answer does, so an injury keeps
        // ageing from its real start. A new answer also restates the phase:
        // it goes back to what the injury's age and pain say.
        if existing == nil || injury.onset != onset {
            injury.dateReported = onset.date()
            if existing != nil {
                injury.phaseOverride = nil
                injury.clearedMilestones = []
            }
        }
        onSave(injury)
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
