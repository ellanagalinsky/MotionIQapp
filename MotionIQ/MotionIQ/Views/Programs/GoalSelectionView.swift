import SwiftUI

/// Program type. The options are `Goal.programOptions`, unchanged.
struct GoalSelectionView: View {
    @Binding var selection: Goal?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                MIQFlowHeader(
                    eyebrow: "Your program",
                    title: "What are you training for?",
                    subtitle: "This sets your rep ranges, volume and how fast the program progresses."
                )

                VStack(spacing: MIQSpacing.xs) {
                    ForEach(Goal.programOptions) { goal in
                        MIQChoiceCard(
                            icon: goal.icon,
                            title: goal.displayName,
                            subtitle: goal.description,
                            isSelected: selection == goal
                        ) {
                            withAnimation(DesignSystem.Animation.quick) { selection = goal }
                        }
                    }
                }
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.md)
            .padding(.bottom, MIQSpacing.xl)
        }
    }
}

#Preview {
    GoalSelectionView(selection: .constant(.rehabStrength))
        .background(Color.miqBackground)
        .preferredColorScheme(.dark)
}
