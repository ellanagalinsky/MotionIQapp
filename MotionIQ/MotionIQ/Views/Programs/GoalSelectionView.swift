import SwiftUI

struct GoalSelectionView: View {
    @Binding var selection: Goal?
    
    private let columns = [
        GridItem(.flexible(), spacing: DesignSystem.Spacing.small),
        GridItem(.flexible(), spacing: DesignSystem.Spacing.small)
    ]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.large) {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    Text("What's your main goal?")
                        .font(DesignSystem.Typography.title)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                    
                    Text("This determines your rep ranges, volume, and progression")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                .padding(.horizontal, DesignSystem.Spacing.medium)
                
                LazyVGrid(columns: columns, spacing: DesignSystem.Spacing.small) {
                    ForEach(Goal.allCases) { goal in
                        let isSelected = selection == goal
                        
                        Button {
                            withAnimation(DesignSystem.Animation.quick) {
                                selection = goal
                            }
                        } label: {
                            VStack(spacing: DesignSystem.Spacing.xs) {
                                Image(systemName: goal.icon)
                                    .font(.title2)
                                    .foregroundStyle(isSelected ? DesignSystem.Colors.textPrimary : DesignSystem.Colors.accent)
                                
                                Text(goal.displayName)
                                    .font(DesignSystem.Typography.headline)
                                    .foregroundStyle(isSelected ? DesignSystem.Colors.textPrimary : DesignSystem.Colors.textPrimary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(DesignSystem.Spacing.large)
                            .background(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.card)
                            .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.large, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignSystem.Radius.large, style: .continuous)
                                    .stroke(isSelected ? Color.clear : DesignSystem.Colors.border, lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(ScaleButtonStyle())
                    }
                }
                .padding(.horizontal, DesignSystem.Spacing.medium)
            }
            .padding(.vertical, DesignSystem.Spacing.large)
        }
    }
}
