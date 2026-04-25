import SwiftUI

struct ExerciseRowView: View {
    let workoutExercise: WorkoutExercise
    let index: Int
    var isActive: Bool = false
    
    var body: some View {
        MIQCard {
            HStack(spacing: MIQSpacing.sm) {
                // Index circle
                Text("\(index)")
                    .font(MIQTypography.caption)
                    .foregroundStyle(isActive ? .white : MIQColors.secondaryText)
                    .frame(width: 28, height: 28)
                    .background(isActive ? MIQColors.accent : Color.white.opacity(0.08))
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                    Text(workoutExercise.exercise.name)
                        .font(MIQTypography.headline)
                        .foregroundStyle(MIQColors.primaryText)
                    
                    HStack(spacing: MIQSpacing.xs) {
                        Text("\(workoutExercise.sets) sets")
                            .font(MIQTypography.caption)
                        
                        Text("x")
                            .font(MIQTypography.caption2)
                            .foregroundStyle(MIQColors.tertiaryText)
                        
                        Text(workoutExercise.reps)
                            .font(MIQTypography.caption)
                        
                        Divider()
                            .frame(height: 12)
                        
                        Text("\(workoutExercise.restSeconds)s rest")
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.tertiaryText)
                    }
                    .foregroundStyle(MIQColors.secondaryText)
                    
                    // Tags
                    HStack(spacing: MIQSpacing.xxs) {
                        ExerciseTag(text: workoutExercise.exercise.movementPattern)
                        
                        if workoutExercise.exercise.isRehab {
                            ExerciseTag(text: "Rehab", color: MIQColors.warning)
                        }
                        if workoutExercise.exercise.isPrehab {
                            ExerciseTag(text: "Prehab", color: MIQColors.accentBlue)
                        }
                    }
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(MIQColors.tertiaryText)
            }
        }
        .overlay {
            if isActive {
                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                    .stroke(MIQColors.accent, lineWidth: 2)
            }
        }
    }
}

private struct ExerciseTag: View {
    let text: String
    var color: Color = MIQColors.secondaryText
    
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.1))
            .clipShape(Capsule())
    }
}
