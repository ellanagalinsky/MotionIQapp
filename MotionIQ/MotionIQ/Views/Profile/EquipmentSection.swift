import SwiftUI

struct EquipmentSection: View {
    let equipment: [Equipment]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MIQSectionHeader(title: "Equipment")

            FlowLayout(spacing: 8) {
                ForEach(equipment) { item in
                    HStack(spacing: 5) {
                        Image(systemName: item.icon)
                            .font(.system(size: 11, weight: .medium))
                        Text(item.displayName)
                            .font(DesignSystem.Typography.caption)
                    }
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(DesignSystem.Colors.surface)
                    )
                    .overlay(
                        Capsule().stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                    )
                }
            }
        }
    }
}
