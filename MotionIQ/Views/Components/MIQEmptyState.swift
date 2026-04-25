import SwiftUI

struct MIQEmptyState: View {
    let icon: String
    let title: String
    let message: String
    
    var body: some View {
        VStack(spacing: MIQSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: MIQSpacing.iconSizeLarge))
                .foregroundStyle(MIQColors.secondaryText)
            
            Text(title)
                .font(MIQTypography.headline)
                .foregroundStyle(MIQColors.primaryText)
            
            Text(message)
                .font(MIQTypography.callout)
                .foregroundStyle(MIQColors.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(MIQSpacing.lg)
    }
}

#Preview {
    MIQEmptyState(
        icon: "calendar.badge.plus",
        title: "No Active Program",
        message: "Create a personalized workout program to get started"
    )
}
