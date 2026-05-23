import SwiftUI

struct MIQChip: View {
    let title: String
    let isSelected: Bool
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MIQSpacing.xs) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.5)
            }
            .padding(.horizontal, MIQSpacing.md)
            .padding(.vertical, MIQSpacing.sm)
            .background(
                Capsule()
                    .fill(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.surface)
            )
            .foregroundStyle(isSelected ? .black : DesignSystem.Colors.textSecondary)
            .animation(DesignSystem.Animation.quick, value: isSelected)
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

#Preview {
    HStack {
        MIQChip(title: "Strength", isSelected: true) {}
        MIQChip(title: "Cardio", isSelected: false) {}
        MIQChip(title: "Yoga", isSelected: false, icon: "figure.yoga") {}
    }
    .padding()
    .background(DesignSystem.Colors.background)
}
