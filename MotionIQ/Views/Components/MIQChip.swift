import SwiftUI

struct MIQChip: View {
    let title: String
    let isSelected: Bool
    var icon: String? = nil
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: MIQSpacing.xxs) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption)
                }
                Text(title)
                    .font(MIQTypography.caption)
            }
            .padding(.horizontal, MIQSpacing.sm)
            .padding(.vertical, MIQSpacing.xs)
            .background(isSelected ? MIQColors.accent : Color.white.opacity(0.06))
            .foregroundStyle(isSelected ? .white : MIQColors.primaryText)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isSelected ? Color.clear : Color.white.opacity(0.1), lineWidth: 1)
            )
        }
    }
}

#Preview {
    HStack {
        MIQChip(title: "Strength", isSelected: true) {}
        MIQChip(title: "Cardio", isSelected: false) {}
        MIQChip(title: "Yoga", isSelected: false, icon: "figure.yoga") {}
    }
    .padding()
}
