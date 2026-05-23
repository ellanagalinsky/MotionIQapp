import SwiftUI

struct WorkoutDetailView: View {
    @State private var viewModel: WorkoutDetailViewModel

    init(workout: Workout) {
        _viewModel = State(initialValue: WorkoutDetailViewModel(workout: workout))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.medium) {
                // Header card
                headerCard
                    .padding(.horizontal, DesignSystem.Spacing.medium)

                // Exercise list
                VStack(spacing: DesignSystem.Spacing.small) {
                    ForEach(Array(viewModel.workout.exercises.sorted(by: { $0.order < $1.order }).enumerated()), id: \.element.id) { index, workoutExercise in
                        ExerciseRowView(
                            workoutExercise: workoutExercise,
                            index: index + 1,
                            isActive: viewModel.activeExerciseId == workoutExercise.id
                        )
                        .padding(.horizontal, DesignSystem.Spacing.medium)
                    }
                }

                // Rest timer
                if viewModel.isRestTimerRunning {
                    RestTimerView(
                        seconds: viewModel.restTimerSeconds,
                        onComplete: { viewModel.isRestTimerRunning = false }
                    )
                    .padding(.horizontal, DesignSystem.Spacing.medium)
                }
            }
            .padding(.vertical, DesignSystem.Spacing.medium)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(viewModel.workout.name)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .background(DesignSystem.Colors.background.ignoresSafeArea())
    }

    // MARK: - Header Card

    private var headerCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                Text("Week \(viewModel.workout.weekNumber), Day \(viewModel.workout.dayNumber)")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.accent)

                Text("\(viewModel.workout.exercises.count) exercises  ·  ~\(viewModel.workout.estimatedDuration) min")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }

            Spacer()

            if viewModel.workout.isCompleted {
                Label("Complete", systemImage: "checkmark.circle.fill")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.success)
            } else if !viewModel.isWorkoutActive {
                MIQButton(title: "Start", style: .primary) {
                    viewModel.startWorkout()
                }
                .frame(width: 100)
            }
        }
        .padding(DesignSystem.Spacing.medium)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
        )
    }
}
