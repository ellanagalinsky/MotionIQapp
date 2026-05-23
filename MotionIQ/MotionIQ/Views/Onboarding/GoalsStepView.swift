import SwiftUI

struct GoalsStepView: View {
    let selectedGoals: Set<Goal>
    let toggle: (Goal) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: MIQSpacing.md),
        GridItem(.flexible(), spacing: MIQSpacing.md)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                    Text("YOUR GOALS?")
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                    Text("Select one or more to tailor your program")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                .padding(.bottom, MIQSpacing.xl)

                // Goal cards grid
                LazyVGrid(columns: columns, spacing: MIQSpacing.md) {
                    ForEach(Goal.allCases) { goal in
                        let isSelected = selectedGoals.contains(goal)

                        Button {
                            withAnimation(DesignSystem.Animation.quick) {
                                toggle(goal)
                            }
                        } label: {
                            VStack(spacing: MIQSpacing.md) {
                                ZStack {
                                    Circle()
                                        .fill(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.surface)
                                        .frame(width: 44, height: 44)

                                    Image(systemName: goal.icon)
                                        .font(.system(size: 18, weight: .medium))
                                        .foregroundStyle(isSelected ? .black : DesignSystem.Colors.accent)
                                }

                                Text(goal.displayName.uppercased())
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                                    .tracking(0.5)

                                Text(goal.description)
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, MIQSpacing.lg)
                            .padding(.horizontal, MIQSpacing.sm)
                            .background(
                                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                                    .fill(isSelected ? DesignSystem.Colors.accent.opacity(0.08) : DesignSystem.Colors.card)
                            )
                        }
                        .buttonStyle(ScaleButtonStyle())
                    }
                }

                // Selection count
                if !selectedGoals.isEmpty {
                    HStack(spacing: MIQSpacing.sm) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(DesignSystem.Colors.accent)
                        Text("\(selectedGoals.count) GOAL\(selectedGoals.count == 1 ? "" : "S") SELECTED")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.accent)
                            .tracking(0.8)
                    }
                    .padding(.top, MIQSpacing.lg)
                    .transition(.opacity)
                    .animation(DesignSystem.Animation.quick, value: selectedGoals.count)
                }
            }
            .padding(.horizontal, DesignSystem.Spacing.large)
            .padding(.top, MIQSpacing.xxl)
        }
    }
}

#Preview {
    GoalsStepView(selectedGoals: [.strength, .hypertrophy], toggle: { _ in })
        .background(DesignSystem.Colors.background)
}
