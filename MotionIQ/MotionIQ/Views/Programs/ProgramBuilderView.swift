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
                if let goal = initialGoal, let duration = initialDuration,
                   viewModel.builderStep == .duration {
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
        viewModel.exercises = appState.allExercises
        viewModel.injuries = appState.selectedInjuries
        // Pain-paused exercises plus whatever the active flare-ups keep out
        viewModel.suppressedExerciseIDs = appState.excludedExerciseIDs
        // Rule-based final pass: catches rehab exercises built on the fly with fresh ids
        viewModel.exclusionRule = { appState.isExcludedFromNewWorkouts($0) }
        viewModel.startingLoad = { exercise, reps in
            appState.strengthProfile.recommendedStartingLoad(for: exercise, prescribedReps: reps)
        }
        viewModel.clinicalMapping = appState.clinicalContraindicationMap
        viewModel.contraindications = appState.contraindicationsByExercise
        viewModel.modifications = appState.exerciseModifications
        viewModel.prehabCatalog = appState.prehabCatalog
        viewModel.rehabCatalog = appState.rehabCatalog
        viewModel.progressionCatalog = appState.progressionCatalog
        viewModel.injuryCatalog = appState.injuryCatalog
        viewModel.rehabProtocols = appState.rehabProtocols
        viewModel.currentUser = appState.currentUser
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
