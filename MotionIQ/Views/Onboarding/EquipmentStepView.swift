import SwiftUI

struct EquipmentStepView: View {
    let selectedEquipment: Set<Equipment>
    let toggle: (Equipment) -> Void
    
    private let columns = [
        GridItem(.flexible(), spacing: MIQSpacing.sm),
        GridItem(.flexible(), spacing: MIQSpacing.sm),
        GridItem(.flexible(), spacing: MIQSpacing.sm)
    ]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    Text("Available equipment?")
                        .font(MIQTypography.largeTitle)
                    
                    Text("Select everything you have access to")
                        .font(MIQTypography.callout)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                
                LazyVGrid(columns: columns, spacing: MIQSpacing.sm) {
                    ForEach(Equipment.allCases) { item in
                        let isSelected = selectedEquipment.contains(item)
                        let isBodyweight = item == .bodyweight
                        
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                toggle(item)
                            }
                        } label: {
                            VStack(spacing: MIQSpacing.xxs) {
                                Image(systemName: item.icon)
                                    .font(.title3)
                                    .foregroundStyle(isSelected ? .white : MIQColors.accent)
                                
                                Text(item.displayName)
                                    .font(MIQTypography.caption)
                                    .foregroundStyle(isSelected ? .white : MIQColors.primaryText)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, MIQSpacing.sm)
                            .padding(.horizontal, MIQSpacing.xxs)
                            .background(isSelected ? MIQColors.accent : Color.white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium, style: .continuous)
                                    .stroke(isSelected ? Color.clear : (isBodyweight ? MIQColors.accent.opacity(0.3) : Color.white.opacity(0.08)), lineWidth: 1)
                            )
                        }
                        .disabled(isBodyweight)
                    }
                }
            }
            .padding(MIQSpacing.md)
            .padding(.top, MIQSpacing.lg)
        }
    }
}

#Preview {
    EquipmentStepView(selectedEquipment: [.bodyweight, .dumbbell], toggle: { _ in })
}
