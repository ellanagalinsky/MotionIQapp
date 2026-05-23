import SwiftUI

struct SettingsSection: View {
    let onSignOut: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MIQSectionHeader(title: "Settings")

            VStack(spacing: 0) {
                SettingsRow(icon: "bell", title: "Notifications", trailing: "On")
                Divider().overlay(DesignSystem.Colors.separator)
                SettingsRow(icon: "ruler", title: "Units", trailing: "Imperial")
                Divider().overlay(DesignSystem.Colors.separator)
                SettingsRow(icon: "questionmark.circle", title: "Help & Support")
                Divider().overlay(DesignSystem.Colors.separator)
                SettingsRow(icon: "doc.text", title: "Privacy Policy")
                Divider().overlay(DesignSystem.Colors.separator)

                Button(action: onSignOut) {
                    HStack(spacing: 10) {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(DesignSystem.Colors.error)
                            .frame(width: 24)
                        Text("Sign Out")
                            .font(DesignSystem.Typography.body)
                            .foregroundStyle(DesignSystem.Colors.error)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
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

            Text("MotionIQ v1.0.0")
                .font(DesignSystem.Typography.caption2)
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
        }
    }
}

private struct SettingsRow: View {
    let icon: String
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .frame(width: 24)

            Text(title)
                .font(DesignSystem.Typography.body)
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            Spacer()

            if let trailing {
                Text(trailing)
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
