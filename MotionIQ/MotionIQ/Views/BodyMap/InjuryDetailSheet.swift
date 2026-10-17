import SwiftUI

struct InjuryDetailSheet: View {
    let bodyPart: BodyPart
    let existingInjury: Injury?
    /// Two-way binding to the panel's screen position. Drag gesture writes
    /// directly through this binding — owner re-renders on every drag tick.
    @Binding var position: CGPoint
    let onSave: (Injury) -> Void
    let onRemove: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @State private var severity: Severity
    @State private var notes: String
    @State private var injuryName: String
    @State private var selectedProfile: InjuryProfile?
    @State private var painScore: Double

    /// Current position of the panel (translation from original anchor).
    /// Updated on every drag change so the panel follows the cursor and
    /// persists at the final location when released.
    @State private var dragOffset: CGSize = .zero
    /// Snapshot of dragOffset at the start of the current drag.
    /// Without this, each drag would teleport the panel to the cursor's
    /// translation delta instead of moving relative to its current position.
    @State private var dragStart: CGSize = .zero
    
    /// Named injury profiles available for this body part.
    private var availableProfiles: [InjuryProfile] {
        InjuryFilter.profiles(for: bodyPart)
    }
    
    init(
        bodyPart: BodyPart,
        existingInjury: Injury?,
        position: Binding<CGPoint>,
        onSave: @escaping (Injury) -> Void,
        onRemove: @escaping () -> Void
    ) {
        self.bodyPart = bodyPart
        self.existingInjury = existingInjury
        self._position = position
        self.onSave = onSave
        self.onRemove = onRemove
        _severity = State(initialValue: existingInjury?.severity ?? .mild)
        _notes = State(initialValue: existingInjury?.notes ?? "")
        _injuryName = State(initialValue: existingInjury?.name ?? "")
        _painScore = State(initialValue: Double(existingInjury?.painScore ?? 5))
        
        // Pre-select matching profile if editing
        if let existing = existingInjury {
            _selectedProfile = State(initialValue: InjuryFilter.findProfile(for: existing))
        } else {
            _selectedProfile = State(initialValue: nil)
        }
    }
    
    /// Drag gesture writes the new screen position directly through the
    /// binding to MainTabView's @State. SwiftUI re-renders the parent
    /// on every change, repositioning the panel via .position().
    ///
    /// `minimumDistance: 4` lets quick taps under 4pt pass through to
    /// button hit areas (X close, reset) instead of being absorbed by
    /// the drag handler. Anything ≥ 4pt of cursor movement counts as a drag.
    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { value in
                let newX = dragStart.width + value.translation.width
                let newY = dragStart.height + value.translation.height
                position = CGPoint(x: newX, y: newY)
                dragOffset = CGSize(width: newX, height: newY)
            }
            .onEnded { _ in
                dragStart = CGSize(width: position.x, height: position.y)
            }
    }

    /// Bold, obvious draggable header bar — grab anywhere on this bar to
    /// move the entire window around the app screen.
    private var draggableHeader: some View {
        HStack(spacing: MIQSpacing.sm) {
            // Drag indicator dots
            HStack(spacing: 3) {
                Circle().fill(MIQColors.tertiaryText.opacity(0.7)).frame(width: 5, height: 5)
                Circle().fill(MIQColors.tertiaryText.opacity(0.7)).frame(width: 5, height: 5)
                Circle().fill(MIQColors.tertiaryText.opacity(0.7)).frame(width: 5, height: 5)
            }

            Text(existingInjury != nil ? "EDIT INJURY" : "ADD INJURY")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .tracking(2)

            Spacer()

            // Reset position
            Button {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    position = CGPoint(x: 240, y: 360)
                    dragOffset = CGSize(width: 240, height: 360)
                    dragStart = CGSize(width: 240, height: 360)
                }
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(MIQColors.tertiaryText)
            }
            .buttonStyle(.plain)

            // Close
            Button {
                appState.injuryPanelBodyPart = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(MIQColors.tertiaryText)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, MIQSpacing.lg)
        .padding(.vertical, MIQSpacing.md)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 48)
        .background(
            DesignSystem.Colors.surface
                .overlay(Rectangle().fill(MIQColors.tertiaryText.opacity(0.15)).frame(height: 1), alignment: .bottom)
        )
        // Make the entire header the drag handle. highPriorityGesture
        // ensures the drag wins against any underlying Form/ScrollView
        // gesture recognizers that would otherwise eat the drag.
        .contentShape(Rectangle())
        .highPriorityGesture(dragGesture)
    }

    /// Save / Cancel bar at the bottom of the panel (replaces the
    /// NavigationStack toolbar so the panel is just a plain floating view).
    private var actionBar: some View {
        HStack {
            Button("Cancel") {
                appState.injuryPanelBodyPart = nil
            }
            .buttonStyle(.bordered)

            Spacer()

            Button("Save") {
                saveInjury()
            }
            .buttonStyle(.borderedProminent)
            .tint(DesignSystem.Colors.accent)
        }
        .padding(MIQSpacing.lg)
        .background(
            DesignSystem.Colors.surface
                .overlay(Rectangle().fill(MIQColors.tertiaryText.opacity(0.15)).frame(height: 1), alignment: .top)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            draggableHeader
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
                
                Section("Current Pain (0–10)") {
                    VStack(spacing: MIQSpacing.sm) {
                        HStack {
                            Text("None")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.secondaryText)
                            Spacer()
                            Text("\(Int(painScore))")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(painScoreColor)
                            Spacer()
                            Text("Severe")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.secondaryText)
                        }
                        Slider(value: $painScore, in: 0...10, step: 1)
                            .tint(painScoreColor)
                            .onChange(of: painScore) { _, newValue in
                                // Auto-update severity to match pain level.
                                // Pain gates rehab phase; severity gates exercise load caps.
                                // Keeping them in sync means both systems agree on restriction.
                                severity = Severity.fromPainScore(Int(newValue))
                            }
                        Text(painScoreLabel)
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.secondaryText)
                        Text("Severity auto-set to: \(severity.displayName)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(severity.color)
                    }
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
                            // onRemove clears appState.injuryPanelBodyPart.
                            // Do NOT call dismiss() here — would close the
                            // parent window on macOS.
                            onRemove()
                        } label: {
                            HStack {
                                Spacer()
                                Text("Remove Injury")
                                Spacer()
                            }
                        }
                    }
                }
            }  // Form
            .formStyle(.columns)
            .scrollContentBackground(.hidden)
            .contentMargins(0, for: .scrollContent)
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.vertical, MIQSpacing.sm)
            .frame(maxHeight: .infinity)
            .background(DesignSystem.Colors.background)
            actionBar
        }  // VStack: header + Form + actionBar
        // Floating-panel chrome — used when presented as an overlay (not as a sheet).
        .frame(width: 480, height: 600)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(DesignSystem.Colors.background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(MIQColors.tertiaryText.opacity(0.3), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.5), radius: 20, x: 0, y: 8)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onAppear {
            // Seed drag tracker from current panel position so the first
            // drag continues from where the panel actually is.
            dragStart = CGSize(width: position.x, height: position.y)
            dragOffset = CGSize(width: position.x, height: position.y)

            // Pre-select the injury profile suggested by InjuryTypePickerSheet.
            if let catalogId = appState.pendingInjuryCatalogId, existingInjury == nil {
                appState.pendingInjuryCatalogId = nil
                // Try catalogId match first, then fall back to fuzzy name match.
                let match = availableProfiles.first(where: { $0.catalogId == catalogId })
                    ?? availableProfiles.first(where: {
                        catalogId.lowercased().contains($0.name.lowercased().components(separatedBy: " ").first ?? "")
                    })
                if let match { selectProfile(match) }
            }
        }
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
    
    // MARK: - Pain Score Helpers

    private var painScoreColor: Color {
        switch Int(painScore) {
        case 0...2: return MIQColors.accent
        case 3...5: return .yellow
        case 6...7: return .orange
        default:    return MIQColors.error
        }
    }

    private var painScoreLabel: String {
        switch Int(painScore) {
        case 0:     return "No pain — fully comfortable"
        case 1...2: return "Minimal pain — manageable at rest"
        case 3...4: return "Mild pain — noticeable but tolerable"
        case 5...6: return "Moderate pain — limiting daily activity"
        case 7...8: return "Severe pain — significant limitation"
        default:    return "Extreme pain — seek medical attention"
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
            notes: notes.isEmpty ? nil : notes,
            painScore: Int(painScore)
        )
        // onSave clears appState.injuryPanelBodyPart which removes this view.
        // Do NOT call dismiss() — the panel isn't in a sheet anymore, and
        // calling dismiss on macOS would try to close the parent window.
        onSave(injury)
    }
}

#Preview {
    InjuryDetailSheet(
        bodyPart: .hipLeft,
        existingInjury: nil,
        position: .constant(CGPoint(x: 240, y: 360)),
        onSave: { _ in },
        onRemove: {}
    )
}
