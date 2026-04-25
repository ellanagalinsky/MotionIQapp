import SwiftUI

struct GoalsStepView: View {
    let selectedGoals: Set<Goal>
    let toggle: (Goal) -> Void
    
    private let columns = [
        GridItem(.flexible(), spacing: MIQSpacing.sm),
        GridItem(.flexible(), spacing: MIQSpacing.sm)
    ]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    Text("What are your goals?")
                        .font(MIQTypography.largeTitle)
                    
                    Text("Select one or more — we'll tailor your program")
                        .font(MIQTypography.callout)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                
                LazyVGrid(columns: columns, spacing: MIQSpacing.sm) {
                    ForEach(Goal.allCases) { goal in
                        let isSelected = selectedGoals.contains(goal)
                        
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                toggle(goal)
                            }
                        } label: {
                            VStack(spacing: MIQSpacing.xs) {
                                Image(systemName: goal.icon)
                                    .font(.title2)
                                    .foregroundStyle(isSelected ? .white : MIQColors.accent)
                                
                                Text(goal.displayName)
                                    .font(MIQTypography.headline)
                                    .foregroundStyle(isSelected ? .white : MIQColors.primaryText)
                                
                                Text(goal.description)
                                    .font(MIQTypography.caption2)
                                    .foregroundStyle(isSelected ? .white.opacity(0.8) : MIQColors.secondaryText)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(MIQSpacing.md)
                            .background(isSelected ? MIQColors.accent : Color.white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                                    .stroke(isSelected ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
                            )
                        }
                    }
                }
            }
            .padding(MIQSpacing.md)
            .padding(.top, MIQSpacing.lg)
        }
    }
}

#Preview {
    GoalsStepView(selectedGoals: [.strength, .hypertrophy], toggle: { _ in })
}
