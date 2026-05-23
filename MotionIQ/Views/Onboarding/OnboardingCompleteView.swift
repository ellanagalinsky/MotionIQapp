import SwiftUI

struct OnboardingCompleteView: View {
    let name: String
    
    var body: some View {
        VStack(spacing: MIQSpacing.xl) {
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(MIQColors.accent)
            
            VStack(spacing: MIQSpacing.sm) {
                Text("You're all set, \(name)!")
                    .font(MIQTypography.largeTitle)
                    .multilineTextAlignment(.center)
                
                Text("We have everything we need to build your personalized training program.")
                    .font(MIQTypography.body)
                    .foregroundStyle(MIQColors.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, MIQSpacing.lg)
            }
            
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                FeatureRow(icon: "brain.head.profile", text: "AI-powered workout generation")
                FeatureRow(icon: "shield.checkered", text: "Injury-safe exercise selection")
                FeatureRow(icon: "chart.line.uptrend.xyaxis", text: "Progressive overload tracking")
                FeatureRow(icon: "figure.strengthtraining.traditional", text: "Rehab & prehab integration")
            }
            .padding(MIQSpacing.lg)
            .background(Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge))
            .overlay(
                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .padding(.horizontal, MIQSpacing.md)
            
            Spacer()
            Spacer()
        }
        .padding(MIQSpacing.md)
    }
}

private struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: MIQSpacing.sm) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(MIQColors.accent)
                .frame(width: 24)
            
            Text(text)
                .font(MIQTypography.callout)
                .foregroundStyle(MIQColors.primaryText)
        }
    }
}

#Preview {
    OnboardingCompleteView(name: "Ellana")
}
