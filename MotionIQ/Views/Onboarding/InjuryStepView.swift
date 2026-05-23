import SwiftUI

struct InjuryStepView: View {
    @Binding var injuries: [Injury]
    @State private var showingAddSheet = false
    
    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    Text("Any injuries or pain?")
                        .font(MIQTypography.largeTitle)
                    
                    Text("We'll design your program to work around them safely. You can skip this and add later.")
                        .font(MIQTypography.callout)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                
                // Add injury button
                Button {
                    showingAddSheet = true
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(MIQColors.accent)
                        Text("Add Injury or Pain Area")
                            .font(MIQTypography.headline)
                            .foregroundStyle(MIQColors.accent)
                        Spacer()
                    }
                    .padding(MIQSpacing.md)
                    .background(MIQColors.accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                            .stroke(MIQColors.accent.opacity(0.3), lineWidth: 1)
                    )
                }
                
                // Injury list
                if !injuries.isEmpty {
                    VStack(spacing: MIQSpacing.xs) {
                        ForEach(injuries) { injury in
                            InjuryRowView(injury: injury) {
                                withAnimation {
                                    injuries.removeAll { $0.id == injury.id }
                                }
                            }
                        }
                    }
                } else {
                    MIQEmptyState(
                        icon: "checkmark.shield",
                        title: "No Injuries",
                        message: "If you have any pain or injuries, add them here so we can build a safe program"
                    )
                }
                
                Spacer()
            }
            .padding(MIQSpacing.md)
            .padding(.top, MIQSpacing.lg)
        }
        .sheet(isPresented: $showingAddSheet) {
            AddInjurySheet { injury in
                withAnimation {
                    injuries.append(injury)
                }
            }
        }
    }
}

// MARK: - Add Injury Sheet

struct AddInjurySheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (Injury) -> Void
    
    @State private var selectedBodyPart: BodyPart?
    @State private var severity: Severity = .mild
    @State private var notes: String = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Body Region") {
                    Picker("Body Part", selection: $selectedBodyPart) {
                        Text("Select...").tag(nil as BodyPart?)
                        ForEach(BodyPart.allCases) { part in
                            Text(part.displayName).tag(part as BodyPart?)
                        }
                    }
                }
                
                Section("Severity") {
                    Picker("Severity", selection: $severity) {
                        ForEach(Severity.allCases) { sev in
                            HStack {
                                Circle()
                                    .fill(sev.color)
                                    .frame(width: 8, height: 8)
                                Text(sev.displayName)
                            }
                            .tag(sev)
                        }
                    }
                    .pickerStyle(.segmented)
                    
                    Text(severity.description)
                        .font(MIQTypography.caption)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                
                Section("Notes (optional)") {
                    TextField("e.g., Herniated disc L4-L5", text: $notes)
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("Add Injury")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .background(DesignSystem.Colors.background.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        guard let bodyPart = selectedBodyPart else { return }
                        let injury = Injury(
                            bodyPart: bodyPart,
                            severity: severity,
                            notes: notes.isEmpty ? nil : notes
                        )
                        onSave(injury)
                        dismiss()
                    }
                    .disabled(selectedBodyPart == nil)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Injury Row View

struct InjuryRowView: View {
    let injury: Injury
    let onDelete: () -> Void
    
    var body: some View {
        HStack {
            Circle()
                .fill(injury.severity.color)
                .frame(width: 12, height: 12)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(injury.bodyPart.displayName)
                    .font(MIQTypography.headline)
                
                HStack(spacing: MIQSpacing.xxs) {
                    Text(injury.severity.displayName)
                        .font(MIQTypography.caption)
                        .foregroundStyle(MIQColors.secondaryText)
                    
                    if let notes = injury.notes, !notes.isEmpty {
                        Text("— \(notes)")
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.tertiaryText)
                            .lineLimit(1)
                    }
                }
            }
            
            Spacer()
            
            Button(action: onDelete) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(MIQColors.tertiaryText)
            }
        }
        .padding(MIQSpacing.sm)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
        .overlay(
            RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

#Preview {
    InjuryStepView(injuries: .constant([
        Injury(name: "Lower Back Pain", bodyPart: .lowerBack, severity: .moderate, notes: "Herniated disc L4-L5")
    ]))
}
