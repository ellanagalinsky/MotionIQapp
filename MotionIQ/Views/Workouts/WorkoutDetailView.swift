import SwiftUI

struct WorkoutDetailView: View {
    @State private var viewModel: WorkoutDetailViewModel
    
    init(workout: Workout) {
        _viewModel = State(initialValue: WorkoutDetailViewModel(workout: workout))
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.md) {
                // Header
                MIQCard {
                    HStack {
                        VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                            Text("Week \(viewModel.workout.weekNumber), Day \(viewModel.workout.dayNumber)")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.accent)
                            
                            Text("\(viewModel.workout.exercises.count) exercises -- ~\(viewModel.workout.estimatedDuration) min")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.secondaryText)
                        }
                        
                        Spacer()
                        
                        if viewModel.workout.isCompleted {
                            Label("Complete", systemImage: "checkmark.circle.fill")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.success)
                        } else if !viewModel.isWorkoutActive {
                            MIQButton(title: "Start", style: .primary) {
                                viewModel.startWorkout()
                            }
                            .frame(width: 100)
                        }
                    }
                }
                .padding(.horizontal, MIQSpacing.md)
                
                // Exercise list
                VStack(spacing: MIQSpacing.xs) {
                    ForEach(Array(viewModel.workout.exercises.sorted(by: { $0.order < $1.order }).enumerated()), id: \.element.id) { index, workoutExercise in
                        ExerciseRowView(
                            workoutExercise: workoutExercise,
                            index: index + 1,
                            isActive: viewModel.activeExerciseId == workoutExercise.id
                        )
                        .padding(.horizontal, MIQSpacing.md)
                    }
                }
                
                // Rest timer
                if viewModel.isRestTimerRunning {
                    RestTimerView(
                        seconds: viewModel.restTimerSeconds,
                        onComplete: { viewModel.isRestTimerRunning = false }
                    )
                    .padding(.horizontal, MIQSpacing.md)
                }
            }
            .padding(.vertical, MIQSpacing.md)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(viewModel.workout.name)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .background(DesignSystem.Colors.background.ignoresSafeArea())
    }
}
