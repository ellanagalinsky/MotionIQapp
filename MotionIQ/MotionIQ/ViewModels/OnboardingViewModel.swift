import SwiftUI

/// The first-run flow: account → injuries → program type → program length.
/// Experience level and equipment are no longer asked up front; new accounts
/// start as beginners with a full gym and can change both in Profile.
@Observable
class OnboardingViewModel {
    enum Step: Int, CaseIterable {
        case welcome = 0
        case account
        case injuries
        case programType
        case programLength
    }

    var currentStep: Step = .welcome

    // Account
    var name: String = ""
    var email: String = ""
    var authUserID: UUID?
    var isGuest = false
    /// A returning person who already has programs skips the rest of the flow.
    var returningWithPrograms = false

    // Body
    var injuries: [Injury] = []

    // Program
    var selectedGoal: Goal?
    var selectedLength: ProgramLength?

    var canProceed: Bool {
        switch currentStep {
        case .welcome, .injuries: true
        case .account:            false   // the account screen has its own buttons
        case .programType:        selectedGoal != nil
        case .programLength:      selectedLength != nil
        }
    }

    /// Progress through the steps after the welcome screen.
    var progress: Double {
        Double(currentStep.rawValue) / Double(Step.allCases.count - 1)
    }

    var isFirstStep: Bool { currentStep == .welcome }
    var isLastStep: Bool { currentStep == .programLength }

    var primaryTitle: String {
        switch currentStep {
        case .welcome:       "Get started"
        case .account:       ""
        case .injuries:      injuries.isEmpty ? "No injuries, continue" : "Continue"
        case .programType:   "Continue"
        case .programLength: "Build my program"
        }
    }

    func nextStep() {
        guard let next = Step(rawValue: currentStep.rawValue + 1) else { return }
        withAnimation(DesignSystem.Animation.smooth) { currentStep = next }
    }

    func previousStep() {
        guard let prev = Step(rawValue: currentStep.rawValue - 1) else { return }
        withAnimation(DesignSystem.Animation.smooth) { currentStep = prev }
    }

    func useAccount(_ user: AuthenticatedUser) {
        authUserID = user.id
        email = user.email
        if !user.name.isEmpty { name = user.name }
        isGuest = false
    }

    func useGuest(name: String) {
        authUserID = nil
        email = ""
        self.name = name
        isGuest = true
    }

    func buildUser() -> User {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return User(
            id: authUserID ?? UUID(),
            name: trimmed.isEmpty ? "Guest" : trimmed,
            email: email,
            experienceLevel: .beginner,
            goals: selectedGoal.map { [$0] } ?? [],
            injuries: injuries,
            equipment: Equipment.allCases
        )
    }
}
