import SwiftUI

struct OnboardingContainerView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = OnboardingViewModel()
    @State private var isLoadingAccount = false
    @State private var startInLogin = false

    var body: some View {
        VStack(spacing: 0) {
            if !viewModel.isFirstStep {
                HStack(spacing: MIQSpacing.md) {
                    MIQRoundButton(systemImage: "chevron.left") { viewModel.previousStep() }
                        .opacity(isLoadingAccount ? 0.3 : 1)
                        .disabled(isLoadingAccount)
                    MIQStepBar(progress: viewModel.progress)
                }
                .padding(.horizontal, MIQSpacing.lg)
                .padding(.top, MIQSpacing.sm)
            }

            Group {
                switch viewModel.currentStep {
                case .welcome:
                    WelcomeStepView()
                case .account:
                    AccountStepView(
                        mode: startInLogin ? .login : .create,
                        onAuthenticated: { user, isNew in
                            viewModel.useAccount(user)
                            if isNew {
                                viewModel.nextStep()
                            } else {
                                resume(as: user)
                            }
                        },
                        onGuest: { name in
                            viewModel.useGuest(name: name)
                            viewModel.nextStep()
                        }
                    )
                case .injuries:
                    InjuriesStepView(injuries: $viewModel.injuries)
                case .programType:
                    GoalSelectionView(selection: $viewModel.selectedGoal)
                case .programLength:
                    DurationPickerView(selection: $viewModel.selectedLength)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity))
            .id(viewModel.currentStep)

            if viewModel.currentStep != .account {
                VStack(spacing: MIQSpacing.sm) {
                    MIQPillButton(title: viewModel.primaryTitle, isDisabled: !viewModel.canProceed) {
                        if viewModel.isLastStep { finish() } else { viewModel.nextStep() }
                    }
                    if viewModel.isFirstStep {
                        MIQPillButton(title: "I already have an account", style: .ghost) {
                            startInLogin = true
                            viewModel.nextStep()
                        }
                    }
                }
                .padding(.horizontal, MIQSpacing.lg)
                .padding(.bottom, MIQSpacing.md)
            }
        }
        .background(Color.miqBackground.ignoresSafeArea())
        .overlay {
            if isLoadingAccount {
                ZStack {
                    Color.miqBackground.opacity(0.85).ignoresSafeArea()
                    VStack(spacing: MIQSpacing.md) {
                        ProgressView().tint(Color.miqAccent)
                        Text("Loading your programs…")
                            .font(.miqBodyMed)
                            .foregroundStyle(Color.miqTextSecondary)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        // A confirmation link opened the app: carry on as that account.
        .onChange(of: appState.linkSignIn) { _, auth in
            if let auth { consumeLinkSignIn(auth) }
        }
        // A link opened the app but couldn't log anyone in: show why, next to the log-in form.
        .onChange(of: appState.authLinkNotice) { _, notice in
            guard notice != nil, viewModel.currentStep != .account else { return }
            startInLogin = true
            withAnimation(DesignSystem.Animation.smooth) { viewModel.currentStep = .account }
        }
        .onAppear {
            if let auth = appState.linkSignIn { consumeLinkSignIn(auth) }
        }
    }

    private func consumeLinkSignIn(_ auth: AuthenticatedUser) {
        appState.linkSignIn = nil
        viewModel.useAccount(auth)
        resume(as: auth)
    }

    /// Finishes setup: the person exists, their injuries are saved, and the
    /// first program is built from the type and length they chose.
    private func finish() {
        guard let goal = viewModel.selectedGoal, let length = viewModel.selectedLength else { return }
        appState.completeOnboarding(user: viewModel.buildUser(), isGuest: viewModel.isGuest)
        appState.pendingProgramRequest = ProgramRequest(goal: goal, length: length)
    }

    /// A returning person: pull their injuries and programs, then skip
    /// straight in. Someone who signed up but never finished setup keeps going
    /// through the flow with whatever they had saved.
    private func resume(as user: AuthenticatedUser) {
        isLoadingAccount = true
        Task {
            let hasPrograms = await appState.signIn(user)
            await MainActor.run {
                isLoadingAccount = false
                if hasPrograms {
                    appState.hasCompletedOnboarding = true
                } else {
                    viewModel.injuries = appState.selectedInjuries
                    // Straight to the body map, whichever step the link or log-in came from
                    withAnimation(DesignSystem.Animation.smooth) { viewModel.currentStep = .injuries }
                }
            }
        }
    }
}

#Preview {
    OnboardingContainerView()
        .environment(AppState())
}
