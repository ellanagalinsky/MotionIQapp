import SwiftUI

struct OnboardingContainerView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = OnboardingViewModel()
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress bar
            if viewModel.currentStep != .welcome {
                MIQProgressBar(progress: viewModel.progress)
                    .padding(.horizontal, MIQSpacing.md)
                    .padding(.top, MIQSpacing.sm)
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
            
            // Navigation buttons
            HStack(spacing: MIQSpacing.sm) {
                if !viewModel.isFirstStep && !viewModel.isLastStep {
                    Button {
                        viewModel.previousStep()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(MIQTypography.headline)
                            .foregroundStyle(MIQColors.secondaryText)
                            .frame(width: MIQSpacing.buttonHeight, height: MIQSpacing.buttonHeight)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
                    }
                }
                
                if viewModel.isLastStep {
                    MIQButton(title: "Get Started", style: .primary) {
                        let user = viewModel.buildUser()
                        appState.completeOnboarding(user: user)
                    }
                } else if viewModel.isFirstStep {
                    MIQButton(title: "Let's Go", style: .primary) {
                        viewModel.nextStep()
                    }
                } else {
                    MIQButton(title: "Continue", style: .primary, isDisabled: !viewModel.canProceed) {
                        viewModel.nextStep()
                    }
                }
            }
            .padding(.horizontal, MIQSpacing.md)
            .padding(.bottom, MIQSpacing.lg)
        }
        .background(DesignSystem.Colors.background.ignoresSafeArea())
    }
}

#Preview {
    OnboardingContainerView()
        .environment(AppState())
}
