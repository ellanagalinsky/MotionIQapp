import SwiftUI

struct ActiveProgramCard: View {
    let program: Program

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            // Top row
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    Text(program.name)
                        .font(DesignSystem.Typography.headline)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                    HStack(spacing: MIQSpacing.sm) {
                        Text(program.goal.displayName)
                        Text("·")
                        Text(program.lengthWeeks.displayName)
                    }
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                }

                Spacer()

                Text("WK \(program.currentWeek)")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.accent)
                    .padding(.horizontal, MIQSpacing.md)
                    .padding(.vertical, MIQSpacing.xs)
                    .background(
                        Capsule().fill(DesignSystem.Colors.accentMuted)
                    )
            }

            // Progress bar
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(DesignSystem.Colors.surface)
                            .frame(height: 4)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(DesignSystem.Colors.accent)
                            .frame(width: geo.size.width * program.completionPercentage, height: 4)
                    }
                }
                .frame(height: 4)

                Text("\(Int(program.completionPercentage * 100))% complete")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
        }
        .padding(MIQSpacing.lg)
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
