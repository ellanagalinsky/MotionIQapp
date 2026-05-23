import SwiftUI

struct InjuryDetailSheet: View {
    let bodyPart: BodyPart
    let existingInjury: Injury?
    let onSave: (Injury) -> Void
    let onRemove: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @State private var severity: Severity
    @State private var notes: String
    @State private var injuryName: String
    @State private var selectedProfile: InjuryProfile?
    
    /// Named injury profiles available for this body part.
    private var availableProfiles: [InjuryProfile] {
        InjuryFilter.profiles(for: bodyPart)
    }
    
    init(bodyPart: BodyPart, existingInjury: Injury?, onSave: @escaping (Injury) -> Void, onRemove: @escaping () -> Void) {
        self.bodyPart = bodyPart
        self.existingInjury = existingInjury
        self.onSave = onSave
        self.onRemove = onRemove
        _severity = State(initialValue: existingInjury?.severity ?? .mild)
        _notes = State(initialValue: existingInjury?.notes ?? "")
        _injuryName = State(initialValue: existingInjury?.name ?? "")
        
        // Pre-select matching profile if editing
        if let existing = existingInjury {
            _selectedProfile = State(initialValue: InjuryFilter.findProfile(for: existing))
        } else {
            _selectedProfile = State(initialValue: nil)
        }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Circle()
                            .fill(severity.color)
                            .frame(width: 12, height: 12)
                        Text(bodyPart.displayName)
                            .font(MIQTypography.title3)
                    }
                }
                
                // Named injury presets
                if !availableProfiles.isEmpty {
                    Section("Common Injuries") {
                        ForEach(availableProfiles, id: \.id) { profile in
                            Button {
                                selectProfile(profile)
                            } label: {
                                HStack(spacing: MIQSpacing.sm) {
                                    Image(systemName: selectedProfile?.id == profile.id
                                          ? "checkmark.circle.fill"
                                          : "circle")
                                        .foregroundStyle(
                                            selectedProfile?.id == profile.id
                                            ? MIQColors.accent
                                            : MIQColors.tertiaryText
                                        )
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(profile.name)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(MIQColors.primaryText)
                                        
                                        Text("Default: \(profile.defaultSeverity.displayName)")
                                            .font(.caption)
                                            .foregroundStyle(MIQColors.secondaryText)
                                    }
                                    
                                    Spacer()
                                    
                                    Text("\(profile.restrictedTags.count) restrictions")
                                        .font(.caption2)
                                        .foregroundStyle(MIQColors.tertiaryText)
                                }
                            }
                        }
                        
                        // Custom option
                        Button {
                            selectedProfile = nil
                            injuryName = ""
                        } label: {
                            HStack(spacing: MIQSpacing.sm) {
                                Image(systemName: selectedProfile == nil
                                      ? "checkmark.circle.fill"
                                      : "circle")
                                    .foregroundStyle(
                                        selectedProfile == nil
                                        ? MIQColors.accent
                                        : MIQColors.tertiaryText
                                    )
                                
                                Text("Other / Custom")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(MIQColors.primaryText)
                            }
                        }
                    }
                }
                
                // Custom name (shown when no profile selected or always for editing)
                if selectedProfile == nil {
                    Section("Injury Name") {
                        TextField("e.g., Rotator cuff strain", text: $injuryName)
                    }
                }
                
                Section("Severity") {
                    Picker("Severity", selection: $severity) {
                        ForEach(Severity.allCases) { sev in
                            Text(sev.displayName).tag(sev)
                        }
                    }
                    .pickerStyle(.segmented)
                    
                    Text(severity.description)
                        .font(MIQTypography.caption)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                
                // Impact preview
                if selectedProfile != nil || !injuryName.isEmpty {
                    impactPreviewSection
                }
                
                Section("Notes") {
                    TextField("Additional details...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
                
                if existingInjury != nil {
                    Section {
                        Button(role: .destructive) {
                            onRemove()
                            dismiss()
                        } label: {
                            HStack {
                                Spacer()
                                Text("Remove Injury")
                                Spacer()
                            }
                        }
                    }
                }
            }
            .navigationTitle(existingInjury != nil ? "Edit Injury" : "Add Injury")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveInjury()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    // MARK: - Impact Preview
    
    private var impactPreviewSection: some View {
        Section("Impact Preview") {
            let testInjury = Injury(
                name: selectedProfile?.name ?? injuryName,
                bodyPart: bodyPart,
                severity: severity
            )
            let allExercises = appState.allExercises
            let result = InjuryFilter.filter(exercises: allExercises, injuries: [testInjury])
            
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(result.removedCount) exercises removed")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(MIQColors.error)
                    Text("\(result.safeExercises.count) exercises remain safe")
                        .font(.caption)
                        .foregroundStyle(MIQColors.accent)
                }
                
                Spacer()
                
                // Severity-scaled bar
                GeometryReader { geo in
                    let safeRatio = CGFloat(result.safeExercises.count) / CGFloat(max(allExercises.count, 1))
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(MIQColors.error.opacity(0.2))
                            .frame(height: 8)
                        Capsule()
                            .fill(MIQColors.accent)
                            .frame(width: geo.size.width * safeRatio, height: 8)
                    }
                }
                .frame(width: 80, height: 8)
            }
            
            if let profile = selectedProfile {
                if !profile.restrictedPatterns.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "nosign")
                            .font(.caption2)
                            .foregroundStyle(MIQColors.error)
                        Text("Restricted patterns: " + profile.restrictedPatterns.map(\.displayName).joined(separator: ", "))
                            .font(.caption)
                            .foregroundStyle(MIQColors.secondaryText)
                    }
                }
            }
        }
    }
    
    // MARK: - Actions
    
    private func selectProfile(_ profile: InjuryProfile) {
        selectedProfile = profile
        injuryName = profile.name
        severity = profile.defaultSeverity
    }
    
    private func saveInjury() {
        let name = selectedProfile?.name ?? injuryName
        let injury = Injury(
            id: existingInjury?.id ?? UUID(),
            name: name,
            bodyPart: bodyPart,
            severity: severity,
            notes: notes.isEmpty ? nil : notes
        )
        onSave(injury)
        dismiss()
    }
}

#Preview {
    InjuryDetailSheet(
        bodyPart: .hipLeft,
        existingInjury: nil,
        onSave: { _ in },
        onRemove: {}
    )
}
