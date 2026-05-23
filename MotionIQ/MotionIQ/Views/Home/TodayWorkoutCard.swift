import SwiftUI

struct TodayWorkoutCard: View {
    let workout: Workout

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    Text(workout.name)
                        .font(DesignSystem.Typography.headline)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                    HStack(spacing: MIQSpacing.sm) {
                        Label("\(workout.exercises.count) exercises", systemImage: "list.bullet")
                        Text("·")
                        Label("~\(workout.estimatedDuration) min", systemImage: "clock")
                    }
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                }

                Spacer()

                Image(systemName: "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(DesignSystem.Colors.accent))
            }
            .padding(MIQSpacing.lg)

            // Exercise list
            if !workout.exercises.isEmpty {
                Rectangle()
                    .fill(DesignSystem.Colors.separator)
                    .frame(height: 0.5)

                VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                    ForEach(workout.exercises.prefix(3)) { exercise in
                        HStack {
                            Text(exercise.exercise.name)
                                .font(DesignSystem.Typography.body)
                                .foregroundStyle(DesignSystem.Colors.textSecondary)

                            Spacer()

                            Text("\(exercise.sets) × \(exercise.reps)")
                                .font(DesignSystem.Typography.caption)
                                .foregroundStyle(DesignSystem.Colors.textTertiary)
                                .monospacedDigit()
                        }
                    }

                    if workout.exercises.count > 3 {
                        Text("+\(workout.exercises.count - 3) more")
                            .font(DesignSystem.Typography.caption)
                            .foregroundStyle(DesignSystem.Colors.textTertiary)
                    }
                }
                .padding(MIQSpacing.lg)
            }
        }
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
