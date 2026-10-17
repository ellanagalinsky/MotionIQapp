import SwiftUI

struct WelcomeStepView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()

            // Wordmark
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.miqAccent)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Image(systemName: "figure.strengthtraining.traditional")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color(hex: "06110E"))
                    )
                Text("MotionIQ")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.miqTextPrimary)
            }
            .padding(.bottom, MIQSpacing.xl)

            Text("Train hard.\nAround what hurts.")
                .font(.system(size: 46, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.miqTextPrimary)
                .lineSpacing(-2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, MIQSpacing.md)

            Text("Tell us where you're injured. Every workout is built to protect it, and checks in on it as you go.")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(Color.miqTextSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            HStack(spacing: MIQSpacing.lg) {
                Highlight(value: "500+", label: "exercises")
                Highlight(value: "255", label: "injury profiles")
                Highlight(value: "Daily", label: "check-ins")
            }
            .padding(.bottom, MIQSpacing.lg)
        }
        .padding(.horizontal, MIQSpacing.lg)
    }
}

private struct Highlight: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.miqAccent)
            Text(label.uppercased())
                .font(.miqEyebrow)
                .tracking(1)
                .foregroundStyle(Color.miqTextTertiary)
        }
    }
}

#Preview {
    WelcomeStepView()
        .background(Color.miqBackground)
        .preferredColorScheme(.dark)
}
