import SwiftUI

struct BodySideToggle: View {
    @Binding var showFront: Bool

    var body: some View {
        HStack(spacing: 0) {
            toggleButton(title: "FRONT", isSelected: showFront) {
                withAnimation(DesignSystem.Animation.smooth) {
                    showFront = true
                }
            }

            toggleButton(title: "BACK", isSelected: !showFront) {
                withAnimation(DesignSystem.Animation.smooth) {
                    showFront = false
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.small, style: .continuous)
                .fill(DesignSystem.Colors.surface)
        )
    }

    private func toggleButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .tracking(1)
                .foregroundStyle(isSelected ? .black : DesignSystem.Colors.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.small, style: .continuous)
                        .fill(isSelected ? DesignSystem.Colors.accent : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    BodySideToggle(showFront: .constant(true))
        .padding()
        .background(DesignSystem.Colors.background)
}
