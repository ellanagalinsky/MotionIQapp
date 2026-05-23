import SwiftUI

struct MIQEmptyState: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: MIQSpacing.md) {
            Image(systemName: icon)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(DesignSystem.Colors.textTertiary)

            Text(title)
                .font(DesignSystem.Typography.headline)
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            Text(message)
                .font(DesignSystem.Typography.body)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(MIQSpacing.xl)
    }
}

#Preview {
    MIQEmptyState(
        icon: "calendar.badge.plus",
        title: "No Active Program",
        message: "Create a personalized workout program to get started"
    )
    .background(DesignSystem.Colors.background)
}
