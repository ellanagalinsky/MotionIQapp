import SwiftUI

/// "Left knee is now in the Return to Function phase. The sessions you have
/// not done yet were re-planned to match." Shown once after a re-plan, so a
/// changed session is never a surprise.
struct ProgramUpdateBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: MIQSpacing.sm) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.miqAccent)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("Program updated")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.miqTextPrimary)
                Text(message)
                    .font(.miqCaption)
                    .foregroundStyle(Color.miqTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Button(action: onDismiss) {
                Text("OK")
                    .font(.miqBodySmMed)
                    .foregroundStyle(Color.miqAccent)
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel("Dismiss program update")
        }
        .padding(MIQSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.miqAccent.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.miqAccent.opacity(0.35), lineWidth: 1)
        )
    }
}

#Preview {
    ProgramUpdateBanner(
        message: "Left knee is now in the Return to Function phase. The sessions you have not done yet were re-planned to match.",
        onDismiss: {}
    )
    .padding()
    .background(Color.miqBackground)
    .preferredColorScheme(.dark)
}
