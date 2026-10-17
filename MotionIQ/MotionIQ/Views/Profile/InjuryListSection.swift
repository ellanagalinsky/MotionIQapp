import SwiftUI

struct InjuryListSection: View {
    let injuries: [Injury]
    var onEdit: ((Injury) -> Void)? = nil
    var onRemove: ((Injury) -> Void)? = nil
    var onCheckIn: ((Injury) -> Void)? = nil

    @State private var checkInInjury: Injury?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MIQSectionHeader(title: "Injuries & Limitations")

            if injuries.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DesignSystem.Colors.success)
                    Text("No reported injuries")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .fill(DesignSystem.Colors.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(injuries.enumerated()), id: \.element.id) { index, injury in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(injury.severity.color)
                                .frame(width: 8, height: 8)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(injury.name.isEmpty ? injury.bodyPart.displayName : injury.name)
                                    .font(DesignSystem.Typography.headline)
                                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                                // Phase badge
                                let phase = RehabPhaseEngine.phase(
                                    for: injury,
                                    recentPain: injury.painScore.map { [Double($0)] } ?? []
                                )
                                Text(phase.displayName)
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundStyle(phaseColor(phase))

                                if let notes = injury.notes {
                                    Text(notes)
                                        .font(DesignSystem.Typography.caption2)
                                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                                }
                            }

                            Spacer()

                            // Check-in button
                            if onCheckIn != nil {
                                Button {
                                    checkInInjury = injury
                                } label: {
                                    Image(systemName: "chart.line.uptrend.xyaxis.circle")
                                        .font(.system(size: 18, weight: .medium))
                                        .foregroundStyle(DesignSystem.Colors.accent)
                                }
                                .buttonStyle(.plain)
                            }

                            if onEdit != nil {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onEdit?(injury)
                        }

                        if index < injuries.count - 1 {
                            Divider()
                                .overlay(DesignSystem.Colors.separator)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .fill(DesignSystem.Colors.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                )
            }
        }
        .sheet(item: $checkInInjury) { injury in
            RehabCheckInSheet(injury: injury) { updated in
                onCheckIn?(updated)
            }
        }
    }

    private func phaseColor(_ phase: RehabPhase) -> Color {
        switch phase {
        case .acute:            return DesignSystem.Colors.error
        case .subacute:         return DesignSystem.Colors.warning
        case .returnToFunction: return DesignSystem.Colors.accent
        case .returnToSport:    return DesignSystem.Colors.success
        }
    }
}

// MARK: - Rehab Check-In Sheet

private struct RehabCheckInSheet: View {
    let injury: Injury
    var onSave: (Injury) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var painScore: Double
    @State private var clearedMilestones: Set<String>
    @State private var phaseOverride: RehabPhase?

    init(injury: Injury, onSave: @escaping (Injury) -> Void) {
        self.injury = injury
        self.onSave = onSave
        _painScore = State(initialValue: Double(injury.painScore ?? 3))
        _clearedMilestones = State(initialValue: Set(injury.clearedMilestones))
        _phaseOverride = State(initialValue: injury.phaseOverride)
    }

    private var currentPhase: RehabPhase {
        phaseOverride ?? RehabPhaseEngine.phase(
            for: injury,
            recentPain: injury.painScore.map { [Double($0)] } ?? []
        )
    }

    private var milestones: [String] {
        RehabPhaseEngine.milestones(toAdvanceFrom: currentPhase, catalogId: injury.catalogId)
    }

    private var allMilestonesCleared: Bool {
        !milestones.isEmpty && milestones.allSatisfy { clearedMilestones.contains($0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    phaseHeader
                    painSection
                    if !milestones.isEmpty {
                        milestonesSection
                    }
                    if allMilestonesCleared, let next = RehabPhaseEngine.nextPhase(after: currentPhase) {
                        advanceButton(to: next)
                    } else if currentPhase == .returnToSport {
                        returnToSportBanner
                    }
                }
                .padding(20)
            }
            .background(DesignSystem.Colors.background.ignoresSafeArea())
            .navigationTitle("Rehab Check-In")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    // MARK: - Sections

    private var phaseHeader: some View {
        HStack(spacing: 14) {
            Image(systemName: currentPhase.icon)
                .font(.system(size: 30))
                .foregroundStyle(phaseColor(currentPhase))
            VStack(alignment: .leading, spacing: 4) {
                Text(injury.name.isEmpty ? injury.bodyPart.displayName : injury.name)
                    .font(DesignSystem.Typography.headline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                Text(currentPhase.displayName)
                    .font(DesignSystem.Typography.callout)
                    .fontWeight(.semibold)
                    .foregroundStyle(phaseColor(currentPhase))
                Text(currentPhase.description)
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }

    private var painSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today's Pain Level (0–10)")
                .font(DesignSystem.Typography.headline)
                .foregroundStyle(DesignSystem.Colors.textPrimary)
            HStack(spacing: 12) {
                Text("None")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                Slider(value: $painScore, in: 0...10, step: 1)
                    .tint(painColor(Int(painScore)))
                Text("\(Int(painScore))")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(painColor(Int(painScore)))
                    .frame(width: 34, alignment: .trailing)
            }
            Text(painLabel(Int(painScore)))
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }

    private var milestonesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let next = RehabPhaseEngine.nextPhase(after: currentPhase) {
                Text("Milestones — \(next.displayName)")
                    .font(DesignSystem.Typography.headline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                Text("Check off each criterion you've met consistently over the past week.")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }

            VStack(spacing: 0) {
                ForEach(Array(milestones.enumerated()), id: \.element) { index, milestone in
                    let isCleared = clearedMilestones.contains(milestone)
                    Button {
                        if isCleared {
                            clearedMilestones.remove(milestone)
                        } else {
                            clearedMilestones.insert(milestone)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: isCleared ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isCleared ? DesignSystem.Colors.success : DesignSystem.Colors.textTertiary)
                                .font(.system(size: 20))
                            Text(milestone)
                                .font(DesignSystem.Typography.callout)
                                .foregroundStyle(
                                    isCleared
                                    ? DesignSystem.Colors.textSecondary
                                    : DesignSystem.Colors.textPrimary
                                )
                                .strikethrough(isCleared, color: DesignSystem.Colors.textSecondary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    if index < milestones.count - 1 {
                        Divider().overlay(DesignSystem.Colors.separator)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(DesignSystem.Colors.card)
            )

            let cleared = milestones.filter { clearedMilestones.contains($0) }.count
            HStack(spacing: 10) {
                MIQProgressBar(
                    progress: Double(cleared) / Double(max(milestones.count, 1)),
                    height: 6,
                    foregroundColor: allMilestonesCleared ? DesignSystem.Colors.success : DesignSystem.Colors.accent
                )
                Text("\(cleared)/\(milestones.count)")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .frame(width: 32, alignment: .trailing)
            }
        }
    }

    private func advanceButton(to next: RehabPhase) -> some View {
        Button {
            withAnimation(DesignSystem.Animation.smooth) {
                phaseOverride = next
                // Reset milestones — new phase has a new checklist
                clearedMilestones = []
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 20))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ready to Advance")
                        .font(DesignSystem.Typography.headline)
                    Text("Tap to move to \(next.displayName)")
                        .font(DesignSystem.Typography.caption)
                        .opacity(0.85)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(DesignSystem.Colors.success)
            )
        }
        .buttonStyle(.plain)
    }

    private var returnToSportBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 24))
                .foregroundStyle(DesignSystem.Colors.success)
            VStack(alignment: .leading, spacing: 3) {
                Text("Return to Sport Cleared")
                    .font(DesignSystem.Typography.headline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                Text("Full training load permitted. Continue monitoring pain during exercise.")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(DesignSystem.Colors.success.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(DesignSystem.Colors.success.opacity(0.3), lineWidth: 1)
        )
    }

    // MARK: - Helpers

    private func save() {
        var updated = injury
        updated.painScore = Int(painScore)
        updated.clearedMilestones = Array(clearedMilestones)
        updated.phaseOverride = phaseOverride
        onSave(updated)
        dismiss()
    }

    private func phaseColor(_ phase: RehabPhase) -> Color {
        switch phase {
        case .acute:            return DesignSystem.Colors.error
        case .subacute:         return DesignSystem.Colors.warning
        case .returnToFunction: return DesignSystem.Colors.accent
        case .returnToSport:    return DesignSystem.Colors.success
        }
    }

    private func painColor(_ score: Int) -> Color {
        switch score {
        case 0...2: return DesignSystem.Colors.success
        case 3...5: return DesignSystem.Colors.warning
        case 6...7: return .orange
        default:    return DesignSystem.Colors.error
        }
    }

    private func painLabel(_ score: Int) -> String {
        switch score {
        case 0:     return "No pain — fully comfortable"
        case 1...2: return "Minimal — manageable, doesn't limit activity"
        case 3...4: return "Mild — noticeable but tolerable"
        case 5...6: return "Moderate — limiting daily activity"
        case 7...8: return "Severe — significant functional limitation"
        default:    return "Extreme pain — consider medical attention"
        }
    }
}
