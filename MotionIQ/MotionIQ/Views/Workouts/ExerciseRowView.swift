import SwiftUI

struct ExerciseRowView: View {
    @Environment(AppState.self) private var appState
    let workoutExercise: WorkoutExercise
    let index: Int
    var isActive: Bool = false

    var body: some View {
        HStack(spacing: DesignSystem.Spacing.small) {
            // Index
            Text("\(index)")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(isActive ? .black : DesignSystem.Colors.textTertiary)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(isActive ? DesignSystem.Colors.accent : DesignSystem.Colors.surface)
                )

            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                // Name
                Text(workoutExercise.exercise.name)
                    .font(DesignSystem.Typography.headline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                // Prescription
                HStack(spacing: DesignSystem.Spacing.small) {
                    Text("\(workoutExercise.sets) sets")
                    Text("x")
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                    Text(workoutExercise.reps)

                    Rectangle()
                        .fill(DesignSystem.Colors.separator)
                        .frame(width: 1, height: 12)

                    Text("\(workoutExercise.restSeconds)s rest")
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                }
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textSecondary)

                // Tags
                HStack(spacing: DesignSystem.Spacing.xs) {
                    ExerciseTag(text: workoutExercise.exercise.movementPattern)

                    if workoutExercise.exercise.isRehab {
                        ExerciseTag(text: "Rehab", color: DesignSystem.Colors.warning)
                    }
                    if workoutExercise.exercise.isPrehab {
                        ExerciseTag(text: "Prehab", color: DesignSystem.Colors.accent)
                    }
                }
            }

            Spacer()

            Button {
                withAnimation { appState.toggleSavedExercise(workoutExercise.exercise) }
            } label: {
                Image(systemName: appState.isExerciseSaved(workoutExercise.exercise) ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(appState.isExerciseSaved(workoutExercise.exercise) ? DesignSystem.Colors.accent : DesignSystem.Colors.textTertiary)
            }
            .buttonStyle(.plain)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
        }
        .padding(DesignSystem.Spacing.medium)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .stroke(isActive ? DesignSystem.Colors.accent : DesignSystem.Colors.border,
                        lineWidth: isActive ? 1.5 : 0.5)
        )
    }
}

private struct ExerciseTag: View {
    let text: String
    var color: Color = DesignSystem.Colors.textSecondary

    var body: some View {
        Text(text)
            .font(DesignSystem.Typography.caption)
            .foregroundStyle(color)
            .padding(.horizontal, MIQSpacing.sm)
            .padding(.vertical, MIQSpacing.xs)
            .background(
                Capsule()
                    .fill(color.opacity(0.10))
            )
    }
}
