import SwiftUI

/// Small pill next to an exercise that lets the user flag pain/discomfort
/// after performing it. A report pauses the exercise for two weeks.
struct PainReportButton: View {
    @Environment(AppState.self) private var appState
    let exercise: Exercise
    @State private var showSheet = false

    private var report: PainReport? { appState.activePainReport(for: exercise.id) }

    var body: some View {
        Button {
            showSheet = true
        } label: {
            HStack(spacing: 4) {
                Image(systemName: report == nil ? "exclamationmark.bubble" : "exclamationmark.triangle.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text(report == nil ? "FELT PAIN?" : "PAIN · PAUSED \(report!.daysRemaining)D")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.6)
            }
            .foregroundStyle(report == nil ? DesignSystem.Colors.textTertiary : DesignSystem.Colors.error)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(report == nil
                               ? DesignSystem.Colors.surface
                               : DesignSystem.Colors.error.opacity(0.12))
            )
            .overlay(
                Capsule().stroke(report == nil
                                 ? DesignSystem.Colors.border
                                 : DesignSystem.Colors.error.opacity(0.4), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showSheet) {
            PainReportSheet(exercise: exercise)
                .presentationDetents([.medium])
        }
    }
}

struct PainReportSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise

    @State private var level: Int = 5
    @State private var note: String = ""

    private var existing: PainReport? { appState.activePainReport(for: exercise.id) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(exercise.name)
                        .font(DesignSystem.Typography.headline)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                    Text("Reporting pain pauses this exercise for \(PainReport.suppressionDays) days. It returns automatically after that.")
                        .font(DesignSystem.Typography.caption)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }

                if let existing {
                    Section("Current report") {
                        LabeledContent("Pain level", value: "\(existing.painLevel)/10")
                        LabeledContent("Paused until", value: existing.suppressedUntil.formatted(date: .abbreviated, time: .omitted))
                        if let n = existing.note, !n.isEmpty {
                            Text(n).font(DesignSystem.Typography.callout)
                        }
                        Button("Clear report — show this exercise again", role: .destructive) {
                            appState.clearPainReport(for: exercise.id)
                            dismiss()
                        }
                    }
                }

                Section("How much pain or discomfort? (\(level)/10)") {
                    Slider(value: Binding(get: { Double(level) }, set: { level = Int($0.rounded()) }),
                           in: 1...10, step: 1)
                        .tint(level >= 6 ? DesignSystem.Colors.error : DesignSystem.Colors.warning)
                    HStack {
                        Text("Mild").font(DesignSystem.Typography.caption)
                        Spacer()
                        Text("Severe").font(DesignSystem.Typography.caption)
                    }
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                }

                Section("Notes (optional)") {
                    TextField("e.g. Sharp pain in neck on the last set", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }

                if level >= 6 {
                    Section {
                        Label("Pain above 5/10 that lingers or worsens the next day should be checked by a clinician.", systemImage: "stethoscope")
                            .font(DesignSystem.Typography.caption)
                            .foregroundStyle(DesignSystem.Colors.error)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(DesignSystem.Colors.background.ignoresSafeArea())
            .navigationTitle(existing == nil ? "Report Pain" : "Update Report")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        appState.reportPain(exercise: exercise, level: level, note: note)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                if let existing {
                    level = existing.painLevel
                    note = existing.note ?? ""
                }
            }
        }
    }
}
