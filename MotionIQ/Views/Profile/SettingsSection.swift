import SwiftUI

struct SettingsSection: View {
    let onSignOut: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            MIQSectionHeader(title: "Settings")
            
            MIQCard {
                VStack(spacing: 0) {
                    SettingsRow(icon: "bell", title: "Notifications", trailing: "On")
                    Divider()
                    SettingsRow(icon: "ruler", title: "Units", trailing: "Imperial")
                    Divider()
                    SettingsRow(icon: "questionmark.circle", title: "Help & Support")
                    Divider()
                    SettingsRow(icon: "doc.text", title: "Privacy Policy")
                    Divider()
                    
                    Button(action: onSignOut) {
                        HStack {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .foregroundStyle(MIQColors.error)
                            Text("Sign Out")
                                .font(MIQTypography.body)
                                .foregroundStyle(MIQColors.error)
                            Spacer()
                        }
                        .padding(.vertical, MIQSpacing.sm)
                    }
                }
            }
            Text("MotionIQ v1.0.0")
                .font(MIQTypography.caption2)
                .foregroundStyle(MIQColors.tertiaryText)
                .frame(maxWidth: .infinity)
                .padding(.top, MIQSpacing.sm)
        }
    }
}

private struct SettingsRow: View {
    let icon: String
    let title: String
    var trailing: String? = nil
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(MIQColors.secondaryText)
                .frame(width: 24)
            
            Text(title)
                .font(MIQTypography.body)
            
            Spacer()
            
            if let trailing {
                Text(trailing)
                    .font(MIQTypography.callout)
                    .foregroundStyle(MIQColors.tertiaryText)
            }
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(MIQColors.tertiaryText)
        }
        .padding(.vertical, MIQSpacing.sm)
    }
}
