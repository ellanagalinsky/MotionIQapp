import SwiftUI

@Observable
class ProgramBuilderViewModel {
    enum BuilderStep: Int, CaseIterable {
        case duration
        case goal
        case generating
        case review
    }
    
    var builderStep: BuilderStep = .duration
    var selectedDuration: ProgramLength?
    var selectedGoal: Goal?
    var generatedProgram: Program?
    var isGenerating = false
    
    var canAdvance: Bool {
        switch builderStep {
        case .duration: selectedDuration != nil
        case .goal: selectedGoal != nil
        case .generating: false
        case .review: generatedProgram != nil
        }
    }
    
    func advance() {
        switch builderStep {
        case .duration:
            withAnimation { builderStep = .goal }
        case .goal:
            withAnimation { builderStep = .generating }
            generateProgram()
        case .generating:
            break
        case .review:
            break
        }
    }
    
    func goBack() {
        switch builderStep {
        case .duration: break
        case .goal: withAnimation { builderStep = .duration }
        case .generating: withAnimation { builderStep = .goal }
        case .review: withAnimation { builderStep = .goal }
        }
    }
    
    private func generateProgram() {
        isGenerating = true
        
        // Simulate AI generation delay
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            
            guard let duration = selectedDuration, let goal = selectedGoal else { return }
            
            // Generate a mock program
            generatedProgram = ExerciseRepository.generateProgram(
                duration: duration,
                goal: goal
            )
            isGenerating = false
            withAnimation { builderStep = .review }
        }
    }
}
