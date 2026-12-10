import SwiftUI

struct ProgramBuilderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @State private var viewModel = ProgramBuilderViewModel()
    let initialGoal: Goal?
    let initialDuration: ProgramLength?
    let onComplete: (Program) -> Void

    init(initialGoal: Goal? = nil, initialDuration: ProgramLength? = nil, onComplete: @escaping (Program) -> Void) {
        self.initialGoal = initialGoal
        self.initialDuration = initialDuration
        self.onComplete = onComplete
    }
    
    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.builderStep {
                case .duration:
                    DurationPickerView(selection: $viewModel.selectedDuration)
                case .goal:
                    GoalSelectionView(selection: $viewModel.selectedGoal)
                case .schedule:
                    SchedulePickerView(
                        daysPerWeek: $viewModel.selectedDaysPerWeek,
                        sessionMinutes: $viewModel.selectedSessionMinutes,
                        goal: viewModel.selectedGoal
                    )
                case .generating:
                    ProgramGeneratingView()
                case .review:
                    if let program = viewModel.generatedProgram {
                        WeeklySplitView(program: program)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(navigationTitle)
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .background(DesignSystem.Colors.background.ignoresSafeArea())
            .onAppear {
                syncViewModel()
                viewModel.suggestScheduleIfNeeded()
                // Straight to building when the request is complete and the
                // person can have it. A program type or length that needs
                // Pro falls through to the questions, where it is marked.
                if let goal = initialGoal, let duration = initialDuration,
                   viewModel.builderStep == .duration,
                   ProLimits.lock(goal: goal, length: duration, isPro: appState.isPro) == nil {
                    viewModel.selectedGoal = goal
                    viewModel.selectedDuration = duration
                    viewModel.builderStep = .generating
                    viewModel.generateProgram()
                }
            }
            // The Supabase catalog can finish loading after this sheet appears;
            // re-sync so generation never runs against an empty pool.
            .onChange(of: appState.allExercises.count) { _, _ in syncViewModel() }
            .onChange(of: appState.rehabCatalog.count) { _, _ in syncViewModel() }
            // Pro bought from inside the builder unlocks the choice at once
            .onChange(of: appState.isPro) { _, _ in syncViewModel() }
            .onChange(of: viewModel.builderStep) { _, step in
                if step == .generating { syncViewModel() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                
                if viewModel.builderStep != .generating {
                    ToolbarItem(placement: .primaryAction) {
                        if viewModel.builderStep == .review {
                            Button("Start") {
                                if let program = viewModel.generatedProgram {
                                    onComplete(program)
                                    dismiss()
                                }
                            }
                            .fontWeight(.semibold)
                        } else {
                            Button("Next") {
                                viewModel.advance()
                            }
                            .disabled(!viewModel.canAdvance)
                        }
                    }
                }
                
                if [.goal, .schedule, .review].contains(viewModel.builderStep) {
                    ToolbarItem(placement: .navigation) {
                        Button {
                            viewModel.goBack()
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                    }
                }
            }
        }
    }
    
    private func syncViewModel() {
        // One place copies the inputs, shared with the re-planner
        viewModel.configure(from: appState)
    }

    private var navigationTitle: String {
        switch viewModel.builderStep {
        case .duration: "Program Duration"
        case .goal: "Program Goal"
        case .schedule: "Your Week"
        case .generating: "Building Program"
        case .review: "Your Program"
        }
    }
}
