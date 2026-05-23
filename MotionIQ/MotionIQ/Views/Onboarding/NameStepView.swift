import SwiftUI

struct NameStepView: View {
    @Binding var name: String
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                Text("WHAT'S YOUR NAME?")
                    .font(.system(size: 24, weight: .black))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text("We'll personalize your experience")
                    .font(DesignSystem.Typography.callout)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
            .padding(.bottom, MIQSpacing.xxl)

            // Text field
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                TextField("Enter your name", text: $name)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .textContentType(.givenName)
                    .autocorrectionDisabled()
                    .padding(.horizontal, MIQSpacing.lg)
                    .padding(.vertical, MIQSpacing.lg)

                // Accent underline
                Rectangle()
                    .fill(isFocused ? DesignSystem.Colors.accent : DesignSystem.Colors.border)
                    .frame(height: isFocused ? 2 : 1)
                    .animation(DesignSystem.Animation.quick, value: isFocused)
            }
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                    .fill(DesignSystem.Colors.surface)
            )

            // Helper text
            if !name.isEmpty {
                HStack(spacing: MIQSpacing.sm) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(DesignSystem.Colors.accent)
                    Text("Looking good, \(name)!")
                        .font(DesignSystem.Typography.caption)
                        .foregroundStyle(DesignSystem.Colors.accent)
                }
                .padding(.top, MIQSpacing.md)
                .transition(.opacity.combined(with: .move(edge: .top)))
                .animation(DesignSystem.Animation.quick, value: name)
            }

            Spacer()
        }
        .padding(.horizontal, DesignSystem.Spacing.large)
        .padding(.top, MIQSpacing.xxxl)
        .onAppear {
            isFocused = true
        }
    }
}

#Preview {
    NameStepView(name: .constant("Ellana"))
        .background(DesignSystem.Colors.background)
}
