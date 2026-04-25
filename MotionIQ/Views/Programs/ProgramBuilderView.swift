import SwiftUI

struct ProgramBuilderView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = ProgramBuilderViewModel()
    let onComplete: (Program) -> Void
    
    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.builderStep {
                case .duration:
                    DurationPickerView(selection: $viewModel.selectedDuration)
                case .goal:
                    GoalSelectionView(selection: $viewModel.selectedGoal)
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
                
                if viewModel.builderStep == .goal || viewModel.builderStep == .review {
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
    
    private var navigationTitle: String {
        switch viewModel.builderStep {
        case .duration: "Program Duration"
        case .goal: "Program Goal"
        case .generating: "Building Program"
        case .review: "Your Program"
        }
    }
}
