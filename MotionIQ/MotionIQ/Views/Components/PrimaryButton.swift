import SwiftUI

struct PrimaryButton: View {
    let title: String
    var icon: String? = nil
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MIQSpacing.sm) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .bold))
                }
                Text(title.uppercased())
                    .font(.system(size: 15, weight: .bold))
                    .tracking(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: MIQSpacing.buttonHeight)
            .foregroundStyle(Color.black)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                    .fill(DesignSystem.Colors.accent)
            )
        }
        .buttonStyle(ScaleButtonStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.4 : 1.0)
    }
}

struct SecondaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MIQSpacing.sm) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(title.uppercased())
                    .font(.system(size: 15, weight: .bold))
                    .tracking(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: MIQSpacing.buttonHeight)
            .foregroundStyle(DesignSystem.Colors.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                    .fill(DesignSystem.Colors.surface)
            )
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

#Preview {
    VStack(spacing: MIQSpacing.lg) {
        PrimaryButton(title: "Generate Workout", icon: "bolt.fill") {}
        SecondaryButton(title: "Reset Selection", icon: "arrow.counterclockwise") {}
        PrimaryButton(title: "Disabled", isDisabled: true) {}
    }
    .padding()
    .background(DesignSystem.Colors.background)
}
