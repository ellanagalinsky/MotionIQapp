import SwiftUI

struct TodayWorkoutCard: View {
    let workout: Workout
    
    var body: some View {
        MIQCard {
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                HStack {
                    VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                        Text(workout.name)
                            .font(MIQTypography.title3)
                        
                        Text("\(workout.exercises.count) exercises -- ~\(workout.estimatedDuration) min")
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.secondaryText)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(MIQColors.accent)
                }
                
                // Exercise preview
                if !workout.exercises.isEmpty {
                    Divider()
                    
                    VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                        ForEach(workout.exercises.prefix(3)) { exercise in
                            HStack(spacing: MIQSpacing.xs) {
                                Circle()
                                    .fill(MIQColors.accent.opacity(0.3))
                                    .frame(width: 6, height: 6)
                                
                                Text(exercise.exercise.name)
                                    .font(MIQTypography.subheadline)
                                    .foregroundStyle(MIQColors.secondaryText)
                                
                                Spacer()
                                
                                Text("\(exercise.sets) x \(exercise.reps)")
                                    .font(MIQTypography.caption)
                                    .foregroundStyle(MIQColors.tertiaryText)
                            }
                        }
                        
                        if workout.exercises.count > 3 {
                            Text("+\(workout.exercises.count - 3) more")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.tertiaryText)
                                .padding(.leading, MIQSpacing.sm)
                        }
                    }
                }
            }
        }
    }
}
