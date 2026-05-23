import SwiftUI

struct GoalSelectionView: View {
    @Binding var selection: Goal?
    
    private let columns = [
        GridItem(.flexible(), spacing: MIQSpacing.sm),
        GridItem(.flexible(), spacing: MIQSpacing.sm)
    ]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    Text("What's your main goal?")
                        .font(MIQTypography.title)
                    
                    Text("This determines your rep ranges, volume, and progression")
                        .font(MIQTypography.callout)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                .padding(.horizontal, MIQSpacing.md)
                
                LazyVGrid(columns: columns, spacing: MIQSpacing.sm) {
                    ForEach(Goal.allCases) { goal in
                        let isSelected = selection == goal
                        
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selection = goal
                            }
                        } label: {
                            VStack(spacing: MIQSpacing.xs) {
                                Image(systemName: goal.icon)
                                    .font(.title2)
                                    .foregroundStyle(isSelected ? .white : MIQColors.accent)
                                
                                Text(goal.displayName)
                                    .font(MIQTypography.headline)
                                    .foregroundStyle(isSelected ? .white : MIQColors.primaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(MIQSpacing.lg)
                            .background(isSelected ? MIQColors.accent : Color.white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                                    .stroke(isSelected ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
                            )
                        }
                    }
                }
                .padding(.horizontal, MIQSpacing.md)
            }
            .padding(.vertical, MIQSpacing.lg)
        }
    }
}
