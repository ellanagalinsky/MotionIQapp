import SwiftUI

struct WelcomeStepView: View {
    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Hero icon
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundStyle(DesignSystem.Colors.accent)
                .padding(.bottom, MIQSpacing.xxxl)

            // Title
            Text("MOTIONIQ")
                .font(.system(size: 36, weight: .black))
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .tracking(4)
                .padding(.bottom, MIQSpacing.md)

            // Tagline
            Text("Train smarter. Move better.")
                .font(DesignSystem.Typography.body)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .padding(.bottom, MIQSpacing.xs)

            Text("Adaptive programs built around your body.")
                .font(DesignSystem.Typography.body)
                .foregroundStyle(DesignSystem.Colors.textTertiary)

            Spacer()

            // Feature row
            HStack(spacing: MIQSpacing.xl) {
                FeatureLabel(icon: "brain.head.profile", text: "ADAPTIVE")
                FeatureLabel(icon: "bandage", text: "INJURY-SAFE")
                FeatureLabel(icon: "chart.line.uptrend.xyaxis", text: "PROGRESSIVE")
            }
            .padding(.bottom, MIQSpacing.xxl)

            Spacer()
        }
        .padding(.horizontal, DesignSystem.Spacing.large)
    }
}

private struct FeatureLabel: View {
    let icon: String
    let text: String

    var body: some View {
        VStack(spacing: MIQSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(DesignSystem.Colors.accent)
            Text(text)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(1)
        }
    }
}

#Preview {
    WelcomeStepView()
        .background(DesignSystem.Colors.background)
}
