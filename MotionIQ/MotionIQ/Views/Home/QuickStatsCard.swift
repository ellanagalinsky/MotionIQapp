import SwiftUI

struct QuickStatsCard: View {
    let workoutsCompleted: Int
    let currentStreak: Int
    let activeInjuries: Int

    var body: some View {
        HStack(spacing: MIQSpacing.md) {
            StatCell(value: "\(workoutsCompleted)", label: "Workouts", icon: "dumbbell")
            StatCell(value: "\(currentStreak)", label: "Streak", icon: "flame")
            StatCell(
                value: "\(activeInjuries)",
                label: "Injuries",
                icon: "bandage",
                color: activeInjuries > 0 ? DesignSystem.Colors.error : DesignSystem.Colors.success
            )
        }
    }
}

private struct StatCell: View {
    let value: String
    let label: String
    let icon: String
    var color: Color = DesignSystem.Colors.accent

    var body: some View {
        VStack(spacing: MIQSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .light))
                .foregroundStyle(color)

            Text(value)
                .font(DesignSystem.Typography.metric)
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .monospacedDigit()

            Text(label)
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MIQSpacing.lg)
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
