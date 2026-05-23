import SwiftUI

struct ExperienceLevelStepView: View {
    @Binding var selection: ExperienceLevel?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                Text("EXPERIENCE LEVEL?")
                    .font(.system(size: 24, weight: .black))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text("We'll match the right difficulty")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
            .padding(.bottom, MIQSpacing.xl)

            // Level cards
            VStack(spacing: MIQSpacing.md) {
                ForEach(ExperienceLevel.allCases) { level in
                    let isSelected = selection == level

                    Button {
                        withAnimation(DesignSystem.Animation.quick) {
                            selection = level
                        }
                    } label: {
                        HStack(spacing: MIQSpacing.lg) {
                            // Icon
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.surface)
                                    .frame(width: 40, height: 40)

                                Image(systemName: level.icon)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(isSelected ? .black : DesignSystem.Colors.textSecondary)
                            }

                            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                                Text(level.displayName.uppercased())
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                                    .tracking(0.5)

                                Text(level.description)
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                            }

                            Spacer()

                            // Selection indicator
                            ZStack {
                                Circle()
                                    .stroke(isSelected ? Color.clear : DesignSystem.Colors.textTertiary, lineWidth: 1.5)
                                    .frame(width: 22, height: 22)

                                if isSelected {
                                    Circle()
                                        .fill(DesignSystem.Colors.accent)
                                        .frame(width: 22, height: 22)

                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .black))
                                        .foregroundStyle(.black)
                                }
                            }
                        }
                        .padding(MIQSpacing.lg)
                        .background(
                            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                                .fill(isSelected ? DesignSystem.Colors.accent.opacity(0.08) : DesignSystem.Colors.card)
                        )
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
            }

            Spacer()
        }
        .padding(.horizontal, DesignSystem.Spacing.large)
        .padding(.top, MIQSpacing.xxl)
    }
}

#Preview {
    ExperienceLevelStepView(selection: .constant(.intermediate))
        .background(DesignSystem.Colors.background)
}
