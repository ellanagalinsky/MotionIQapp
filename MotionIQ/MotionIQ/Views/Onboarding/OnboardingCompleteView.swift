import SwiftUI

struct OnboardingCompleteView: View {
    let name: String

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Success badge
            ZStack {
                Circle()
                    .fill(DesignSystem.Colors.accent.opacity(0.08))
                    .frame(width: 140, height: 140)

                Circle()
                    .fill(DesignSystem.Colors.accent.opacity(0.04))
                    .frame(width: 200, height: 200)

                Image(systemName: "checkmark")
                    .font(.system(size: 48, weight: .black))
                    .foregroundStyle(DesignSystem.Colors.accent)
            }
            .padding(.bottom, MIQSpacing.xl)

            // Title
            Text("YOU'RE ALL SET,")
                .font(.system(size: 20, weight: .black))
                .foregroundStyle(DesignSystem.Colors.textPrimary)
            Text(name.uppercased())
                .font(.system(size: 28, weight: .black))
                .foregroundStyle(DesignSystem.Colors.accent)
                .padding(.bottom, MIQSpacing.md)

            Text("Your personalized training program\nis ready to build.")
                .font(DesignSystem.Typography.body)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.bottom, MIQSpacing.xxl)

            // Feature list
            VStack(spacing: 0) {
                CompletionFeatureRow(icon: "brain.head.profile", title: "ADAPTIVE AI", subtitle: "Workouts that learn from you")
                Rectangle().fill(DesignSystem.Colors.separator).frame(height: 0.5)
                CompletionFeatureRow(icon: "shield.checkered", title: "INJURY-SAFE", subtitle: "Smart exercise filtering")
                Rectangle().fill(DesignSystem.Colors.separator).frame(height: 0.5)
                CompletionFeatureRow(icon: "chart.line.uptrend.xyaxis", title: "PROGRESSIVE", subtitle: "Structured overload tracking")
                Rectangle().fill(DesignSystem.Colors.separator).frame(height: 0.5)
                CompletionFeatureRow(icon: "figure.strengthtraining.traditional", title: "REHAB READY", subtitle: "Prehab & recovery built in")
            }
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                    .fill(DesignSystem.Colors.card)
            )
            .padding(.horizontal, DesignSystem.Spacing.large)

            Spacer()
            Spacer()
        }
    }
}

private struct CompletionFeatureRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: MIQSpacing.lg) {
            ZStack {
                RoundedRectangle(cornerRadius: DesignSystem.Radius.small, style: .continuous)
                    .fill(DesignSystem.Colors.accent.opacity(0.10))
                    .frame(width: 34, height: 34)

                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(DesignSystem.Colors.accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .tracking(0.5)

                Text(subtitle)
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }

            Spacer()
        }
        .padding(.horizontal, MIQSpacing.lg)
        .padding(.vertical, MIQSpacing.md)
    }
}

#Preview {
    OnboardingCompleteView(name: "Ellana")
        .background(DesignSystem.Colors.background)
}
