import SwiftUI

struct OnboardingContainerView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = OnboardingViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // Step indicator
            if viewModel.currentStep != .welcome {
                stepIndicator
                    .padding(.horizontal, DesignSystem.Spacing.large)
                    .padding(.top, MIQSpacing.md)
                    .padding(.bottom, MIQSpacing.xs)
            }

            // Step content
            TabView(selection: $viewModel.currentStep) {
                WelcomeStepView()
                    .tag(OnboardingViewModel.Step.welcome)

                NameStepView(name: $viewModel.name)
                    .tag(OnboardingViewModel.Step.name)

                ExperienceLevelStepView(selection: $viewModel.experienceLevel)
                    .tag(OnboardingViewModel.Step.experienceLevel)

                GoalsStepView(selectedGoals: viewModel.selectedGoals, toggle: viewModel.toggleGoal)
                    .tag(OnboardingViewModel.Step.goals)

                EquipmentStepView(selectedEquipment: viewModel.selectedEquipment, toggle: viewModel.toggleEquipment)
                    .tag(OnboardingViewModel.Step.equipment)

                InjuryStepView(injuries: $viewModel.injuries)
                    .tag(OnboardingViewModel.Step.injuries)

                OnboardingCompleteView(name: viewModel.name)
                    .tag(OnboardingViewModel.Step.complete)
            }
            #if !os(macOS)
            .tabViewStyle(.page(indexDisplayMode: .never))
            #endif
            .interactiveDismissDisabled()

            // Bottom navigation
            VStack(spacing: MIQSpacing.md) {
                HStack(spacing: MIQSpacing.md) {
                    if !viewModel.isFirstStep && !viewModel.isLastStep {
                        Button {
                            withAnimation(DesignSystem.Animation.smooth) {
                                viewModel.previousStep()
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(DesignSystem.Colors.textSecondary)
                                .frame(width: 50, height: 50)
                                .background(
                                    RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                                        .fill(DesignSystem.Colors.card)
                                )
                        }
                        .buttonStyle(ScaleButtonStyle())
                    }

                    if viewModel.isLastStep {
                        PrimaryButton(title: "Get Started") {
                            let user = viewModel.buildUser()
                            appState.completeOnboarding(user: user)
                        }
                    } else if viewModel.isFirstStep {
                        PrimaryButton(title: "Get Started") {
                            withAnimation(DesignSystem.Animation.smooth) {
                                viewModel.nextStep()
                            }
                        }
                    } else {
                        PrimaryButton(title: "Continue", isDisabled: !viewModel.canProceed) {
                            withAnimation(DesignSystem.Animation.smooth) {
                                viewModel.nextStep()
                            }
                        }
                    }
                }

                if !viewModel.isFirstStep {
                    Text("STEP \(viewModel.currentStepIndex) OF \(viewModel.totalSteps - 1)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .tracking(1.5)
                }
            }
            .padding(.horizontal, DesignSystem.Spacing.large)
            .padding(.bottom, DesignSystem.Spacing.large)
        }
        .background(DesignSystem.Colors.background.ignoresSafeArea())
    }

    // MARK: - Step Indicator

    private var stepIndicator: some View {
        HStack(spacing: MIQSpacing.sm) {
            ForEach(0..<viewModel.totalSteps, id: \.self) { index in
                if index == viewModel.currentStepIndex {
                    Capsule()
                        .fill(DesignSystem.Colors.accent)
                        .frame(width: 24, height: 3)
                } else if index < viewModel.currentStepIndex {
                    Capsule()
                        .fill(DesignSystem.Colors.accent.opacity(0.4))
                        .frame(width: 8, height: 3)
                } else {
                    Capsule()
                        .fill(DesignSystem.Colors.textTertiary)
                        .frame(width: 8, height: 3)
                }
            }
        }
        .animation(DesignSystem.Animation.smooth, value: viewModel.currentStepIndex)
    }
}

#Preview {
    OnboardingContainerView()
        .environment(AppState())
}
