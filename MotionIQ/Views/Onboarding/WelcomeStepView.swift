import SwiftUI

struct WelcomeStepView: View {
    var body: some View {
        VStack(spacing: MIQSpacing.xl) {
            Spacer()
            
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.system(size: 80))
                .foregroundStyle(MIQColors.accent)
            
            VStack(spacing: MIQSpacing.sm) {
                Text("Welcome to")
                    .font(MIQTypography.title)
                    .foregroundStyle(MIQColors.secondaryText)
                
                Text("MotionIQ")
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                    .foregroundStyle(MIQColors.primaryText)
            }
            
            Text("Science-backed training programs built around your body, your goals, and your limitations.")
                .font(MIQTypography.body)
                .foregroundStyle(MIQColors.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, MIQSpacing.xl)
            
            Spacer()
            Spacer()
        }
        .padding(MIQSpacing.md)
    }
}

#Preview {
    WelcomeStepView()
}
