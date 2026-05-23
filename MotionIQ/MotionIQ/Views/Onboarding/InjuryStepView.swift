import SwiftUI

struct InjuryStepView: View {
    @Binding var injuries: [Injury]
    @State private var showingAddSheet = false
    
    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.large) {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    Text("Any injuries or pain?")
                        .font(DesignSystem.Typography.largeTitle)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                    
                    Text("We'll design your program to work around them safely. You can skip this and add later.")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                
                // Add injury button
                Button {
                    showingAddSheet = true
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(DesignSystem.Colors.accent)
                        Text("Add Injury or Pain Area")
                            .font(DesignSystem.Typography.headline)
                            .foregroundStyle(DesignSystem.Colors.accent)
                        Spacer()
                    }
                    .padding(DesignSystem.Spacing.medium)
                    .background(DesignSystem.Colors.accentMuted)
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.large, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignSystem.Radius.large, style: .continuous)
                            .stroke(DesignSystem.Colors.accent.opacity(0.3), lineWidth: 0.5)
                    )
                }
                .buttonStyle(ScaleButtonStyle())
                
                // Injury list
                if !injuries.isEmpty {
                    VStack(spacing: DesignSystem.Spacing.xs) {
                        ForEach(injuries) { injury in
                            InjuryRowView(injury: injury) {
                                withAnimation(DesignSystem.Animation.quick) {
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
            .padding(DesignSystem.Spacing.medium)
            .padding(.top, DesignSystem.Spacing.large)
        }
        .sheet(isPresented: $showingAddSheet) {
            AddInjurySheet { injury in
                withAnimation(DesignSystem.Animation.quick) {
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
                        .font(DesignSystem.Typography.caption)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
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
                    .font(DesignSystem.Typography.headline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                
                HStack(spacing: DesignSystem.Spacing.xxs) {
                    Text(injury.severity.displayName)
                        .font(DesignSystem.Typography.caption)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                    
                    if let notes = injury.notes, !notes.isEmpty {
                        Text("— \(notes)")
                            .font(DesignSystem.Typography.caption)
                            .foregroundStyle(DesignSystem.Colors.textTertiary)
                            .lineLimit(1)
                    }
                }
            }
            
            Spacer()
            
            Button(action: onDelete) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
        }
        .padding(DesignSystem.Spacing.small)
        .background(DesignSystem.Colors.card)
        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.medium)
                .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
        )
    }
}

#Preview {
    InjuryStepView(injuries: .constant([
        Injury(name: "Lower Back Pain", bodyPart: .lowerBack, severity: .moderate, notes: "Herniated disc L4-L5")
    ]))
}
