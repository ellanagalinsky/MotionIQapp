import SwiftUI

/// The first thing a returning person sees each day: how they feel, and how
/// each injury is doing compared with last time.
struct CheckInSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var feeling: DailyCheckIn.Feeling?
    @State private var trends: [UUID: DailyCheckIn.Trend] = [:]
    @State private var pain: [UUID: Int?] = [:]
    @State private var rom: [UUID: Bool] = [:]
    @State private var note = ""

    private var injuries: [Injury] { appState.selectedInjuries.filter(\.isActive) }

    private var canSave: Bool {
        feeling != nil && injuries.allSatisfy { trends[$0.id] != nil }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let part = hour < 12 ? "Morning" : hour < 17 ? "Afternoon" : "Evening"
        let name = appState.currentUser?.name ?? ""
        return name.isEmpty || name == "Guest" ? "\(part)." : "\(part), \(name)."
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: MIQSpacing.xl) {
                    MIQFlowHeader(eyebrow: "Daily check-in", title: greeting, subtitle: "How are you feeling today?")
                        .padding(.top, MIQSpacing.lg)

                    HStack(spacing: MIQSpacing.xs) {
                        ForEach(DailyCheckIn.Feeling.allCases) { option in
                            let selected = feeling == option
                            Button {
                                withAnimation(DesignSystem.Animation.quick) { feeling = option }
                            } label: {
                                VStack(spacing: 8) {
                                    Image(systemName: option.symbol)
                                        .font(.system(size: 22, weight: .semibold))
                                    Text(option.label)
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                }
                                .foregroundStyle(selected ? Color(hex: "06110E") : Color.miqTextPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 76)
                                .background(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(selected ? Color.miqAccent : Color.miqSurfaceElevated)
                                )
                            }
                            .buttonStyle(ScaleButtonStyle(pressScale: 0.95))
                        }
                    }

                    ForEach(injuries) { injury in
                        injuryCard(injury)
                    }

                    MIQField(label: "Anything to note (optional)", text: $note,
                             placeholder: "Slept badly, long day on my feet…", autocapitalization: .sentences)
                }
                .padding(.horizontal, MIQSpacing.lg)
                .padding(.bottom, MIQSpacing.xl)
            }

            VStack(spacing: MIQSpacing.sm) {
                MIQPillButton(title: "Save check-in", isDisabled: !canSave, action: save)
                Button("Skip today") {
                    appState.skipCheckInToday()
                    dismiss()
                }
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
        .interactiveDismissDisabled()
    }

    private func injuryCard(_ injury: Injury) -> some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            HStack(spacing: MIQSpacing.sm) {
                Circle().fill(injury.severity.color).frame(width: 10, height: 10)
                Text(injury.spokenName)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.miqTextPrimary)
            }

            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                Text("Compared with last time".uppercased())
                    .font(.miqEyebrow).tracking(1.2)
                    .foregroundStyle(Color.miqTextTertiary)
                HStack(spacing: MIQSpacing.xs) {
                    ForEach(DailyCheckIn.Trend.allCases) { trend in
                        MIQToggleChip(
                            title: trend.label,
                            isSelected: trends[injury.id] == trend,
                            tint: tint(for: trend)
                        ) { trends[injury.id] = trend }
                    }
                }
            }

            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                Text("Pain right now".uppercased())
                    .font(.miqEyebrow).tracking(1.2)
                    .foregroundStyle(Color.miqTextTertiary)
                MIQScaleRow(value: Binding(
                    get: { pain[injury.id] ?? injury.painScore },
                    set: { pain[injury.id] = $0 }
                ))
            }

            // The rehab rules won't leave a phase until full range is confirmed
            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                Text("Full range of motion, pain-free?".uppercased())
                    .font(.miqEyebrow).tracking(1.2)
                    .foregroundStyle(Color.miqTextTertiary)
                HStack(spacing: MIQSpacing.xs) {
                    MIQToggleChip(title: "Yes", isSelected: rom[injury.id] == true, tint: .miqSafe) {
                        rom[injury.id] = true
                    }
                    MIQToggleChip(title: "Not yet", isSelected: rom[injury.id] == false, tint: .miqAccent) {
                        rom[injury.id] = false
                    }
                }
            }
        }
        .padding(MIQSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.miqSurfaceElevated)
        )
    }

    private func tint(for trend: DailyCheckIn.Trend) -> Color {
        switch trend {
        case .better: .miqSafe
        case .same:   .miqAccent
        case .worse:  .miqDanger
        }
    }

    private func save() {
        guard let feeling else { return }
        let updates = injuries.compactMap { injury -> DailyCheckIn.InjuryUpdate? in
            guard let trend = trends[injury.id] else { return nil }
            return DailyCheckIn.InjuryUpdate(injuryId: injury.id, trend: trend,
                                             pain: pain[injury.id] ?? injury.painScore,
                                             romFull: rom[injury.id])
        }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        appState.recordCheckIn(DailyCheckIn(feeling: feeling, injuryUpdates: updates, note: trimmed.isEmpty ? nil : trimmed))
        dismiss()
    }
}

#Preview {
    CheckInSheet()
        .environment({
            let state = AppState()
            state.currentUser = User(name: "Ellana")
            state.selectedInjuries = [
                Injury(name: "Cervical radiculopathy", bodyPart: .cervicalSpineRight, side: .right, severity: .moderate, painScore: 4),
                Injury(name: "Patellar tendinitis", bodyPart: .kneeLeft, side: .left, severity: .mild),
            ]
            return state
        }())
}
