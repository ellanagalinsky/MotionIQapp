import SwiftUI

struct UserInfoSection: View {
    let user: User
    let onEdit: () -> Void

    var body: some View {
        VStack(spacing: MIQSpacing.lg) {
            HStack(spacing: MIQSpacing.lg) {
                // Avatar
                Text(user.name.prefix(1).uppercased())
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(.black)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(DesignSystem.Colors.accent))

                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    Text(user.name.uppercased())
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                        .tracking(0.5)

                    Text(user.experienceLevel.displayName.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .tracking(1)
                }

                Spacer()

                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                        .frame(width: 32, height: 32)
                        .background(
                            Circle().fill(DesignSystem.Colors.surface)
                        )
                }
                .buttonStyle(ScaleButtonStyle())
            }

            // Goal pills
            if !user.goals.isEmpty {
                HStack(spacing: MIQSpacing.sm) {
                    ForEach(user.goals) { goal in
                        Text(goal.displayName.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.textSecondary)
                            .tracking(0.5)
                            .padding(.horizontal, MIQSpacing.sm)
                            .padding(.vertical, MIQSpacing.xs)
                            .background(
                                Capsule().fill(DesignSystem.Colors.surface)
                            )
                    }
                    Spacer()
                }
            }
        }
        .padding(MIQSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }
}
