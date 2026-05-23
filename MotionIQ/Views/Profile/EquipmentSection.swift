import SwiftUI

struct EquipmentSection: View {
    let equipment: [Equipment]
    
    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            MIQSectionHeader(title: "Equipment")
            
            MIQCard {
                FlowLayout(spacing: MIQSpacing.xs) {
                    ForEach(equipment) { item in
                        Label(item.displayName, systemImage: item.icon)
                            .font(MIQTypography.caption)
                            .padding(.horizontal, MIQSpacing.sm)
                            .padding(.vertical, MIQSpacing.xxs)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }
}
