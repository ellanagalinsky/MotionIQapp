import SwiftUI

struct EquipmentStepView: View {
    let selectedEquipment: Set<Equipment>
    let toggle: (Equipment) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: MIQSpacing.md),
        GridItem(.flexible(), spacing: MIQSpacing.md),
        GridItem(.flexible(), spacing: MIQSpacing.md)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                    Text("YOUR EQUIPMENT?")
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                    Text("Select what you have access to")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                .padding(.bottom, MIQSpacing.xl)

                // Equipment grid
                LazyVGrid(columns: columns, spacing: MIQSpacing.md) {
                    ForEach(Equipment.allCases) { item in
                        let isSelected = selectedEquipment.contains(item)
                        let isBodyweight = item == .bodyweight

                        Button {
                            withAnimation(DesignSystem.Animation.quick) {
                                toggle(item)
                            }
                        } label: {
                            VStack(spacing: MIQSpacing.sm) {
                                ZStack {
                                    Circle()
                                        .fill(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.surface)
                                        .frame(width: 36, height: 36)

                                    Image(systemName: item.icon)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(isSelected ? .black : DesignSystem.Colors.textSecondary)
                                }

                                Text(item.displayName.uppercased())
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                                    .tracking(0.3)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, MIQSpacing.lg)
                            .padding(.horizontal, MIQSpacing.xs)
                            .background(
                                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                                    .fill(isSelected ? DesignSystem.Colors.accent.opacity(0.08) : DesignSystem.Colors.card)
                            )
                        }
                        .buttonStyle(ScaleButtonStyle())
                        .disabled(isBodyweight)
                    }
                }

                // Count badge
                HStack(spacing: MIQSpacing.sm) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(DesignSystem.Colors.accent)
                    Text("\(selectedEquipment.count) SELECTED")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.accent)
                        .tracking(0.8)
                }
                .padding(.top, MIQSpacing.lg)
            }
            .padding(.horizontal, DesignSystem.Spacing.large)
            .padding(.top, MIQSpacing.xxl)
        }
    }
}

#Preview {
    EquipmentStepView(selectedEquipment: [.bodyweight, .dumbbell], toggle: { _ in })
        .background(DesignSystem.Colors.background)
}
