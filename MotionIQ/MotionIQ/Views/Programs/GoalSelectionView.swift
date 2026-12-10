import SwiftUI

/// Program type. The options are `Goal.programOptions`; the ones the person
/// cannot use yet (rehab goals without an active injury, Hyrox before
/// intermediate experience) stay visible but cannot be picked, with the
/// reason under the description. The ones that are part of Pro carry the
/// Pro mark and open the purchase screen.
struct GoalSelectionView: View {
    @Environment(AppState.self) private var appState
    @Binding var selection: Goal?
    @State private var paywall: ProFeature?

    private var hasActiveInjury: Bool {
        appState.selectedInjuries.contains(where: \.isActive)
    }

    private func needsPro(_ goal: Goal) -> Bool {
        ProLimits.lock(goal: goal, length: nil, isPro: appState.isPro) != nil
    }

    private func isAvailable(_ goal: Goal) -> Bool {
        goal.isAvailable(forUser: appState.currentUser, hasActiveInjury: hasActiveInjury)
    }

    private func unavailableReason(_ goal: Goal) -> String? {
        if goal.requiresActiveInjury && !hasActiveInjury {
            return "Add an active injury on the Body tab to unlock this program."
        }
        if let minimum = goal.minimumExperience,
           (appState.currentUser?.experienceLevel.rank ?? 0) < minimum.rank {
            return "Needs \(minimum.displayName.lowercased()) experience or above."
        }
        return nil
    }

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
                        let available = isAvailable(goal)
                        MIQChoiceCard(
                            icon: goal.icon,
                            title: goal.displayName,
                            subtitle: unavailableReason(goal).map { "\(goal.description) \($0)" } ?? goal.description,
                            // A program the person could not use anyway shows
                            // its own reason; Pro would not change that
                            showsProTag: available && needsPro(goal),
                            isSelected: selection == goal
                        ) {
                            guard available else { return }
                            if let feature = ProLimits.lock(goal: goal, length: nil, isPro: appState.isPro) {
                                paywall = feature
                                return
                            }
                            withAnimation(DesignSystem.Animation.quick) { selection = goal }
                        }
                        .opacity(available ? 1 : 0.45)
                        .accessibilityHint(unavailableReason(goal) ?? (needsPro(goal) ? "Part of Pro. Opens the purchase screen." : ""))
                    }
                }
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.md)
            .padding(.bottom, MIQSpacing.xl)
        }
        .proPaywall($paywall)
        .onAppear {
            // A goal pre-filled from elsewhere must still be one the person can use
            if let goal = selection, !isAvailable(goal) || needsPro(goal) { selection = nil }
        }
    }
}

#Preview {
    GoalSelectionView(selection: .constant(.rehabStrength))
        .environment(AppState())
        .background(Color.miqBackground)
        .preferredColorScheme(.dark)
}
