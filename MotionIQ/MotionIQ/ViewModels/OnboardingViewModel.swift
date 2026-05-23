import SwiftUI

@Observable
class OnboardingViewModel {
    enum Step: Int, CaseIterable {
        case welcome = 0
        case name
        case experienceLevel
        case goals
        case equipment
        case injuries
        case complete
    }
    
    var currentStep: Step = .welcome
    var name: String = ""
    var experienceLevel: ExperienceLevel?
    var selectedGoals: Set<Goal> = []
    var selectedEquipment: Set<Equipment> = [.bodyweight]
    var injuries: [Injury] = []
    
    var canProceed: Bool {
        switch currentStep {
        case .welcome: true
        case .name: !name.trimmingCharacters(in: .whitespaces).isEmpty
        case .experienceLevel: experienceLevel != nil
        case .goals: !selectedGoals.isEmpty
        case .equipment: true
        case .injuries: true
        case .complete: true
        }
    }
    
    var progress: Double {
        Double(currentStep.rawValue) / Double(Step.allCases.count - 1)
    }

    var currentStepIndex: Int {
        currentStep.rawValue
    }

    var totalSteps: Int {
        Step.allCases.count
    }

    var isFirstStep: Bool {
        currentStep == .welcome
    }
    
    var isLastStep: Bool {
        currentStep == .complete
    }
    
    func nextStep() {
        guard let next = Step(rawValue: currentStep.rawValue + 1) else { return }
        withAnimation(.easeInOut(duration: 0.3)) {
            currentStep = next
        }
    }
    
    func previousStep() {
        guard let prev = Step(rawValue: currentStep.rawValue - 1) else { return }
        withAnimation(.easeInOut(duration: 0.3)) {
            currentStep = prev
        }
    }
    
    func toggleGoal(_ goal: Goal) {
        if selectedGoals.contains(goal) {
            selectedGoals.remove(goal)
        } else {
            selectedGoals.insert(goal)
        }
    }
    
    func toggleEquipment(_ equipment: Equipment) {
        if equipment == .bodyweight { return } // Always available
        if selectedEquipment.contains(equipment) {
            selectedEquipment.remove(equipment)
        } else {
            selectedEquipment.insert(equipment)
        }
    }
    
    func addInjury(_ injury: Injury) {
        injuries.append(injury)
    }
    
    func removeInjury(at index: Int) {
        guard injuries.indices.contains(index) else { return }
        injuries.remove(at: index)
    }
    
    func buildUser() -> User {
        User(
            name: name.trimmingCharacters(in: .whitespaces),
            experienceLevel: experienceLevel ?? .beginner,
            goals: Array(selectedGoals),
            injuries: injuries,
            equipment: Array(selectedEquipment)
        )
    }
}
