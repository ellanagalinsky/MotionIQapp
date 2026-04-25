import SwiftUI

struct WeeklySplitView: View {
    let program: Program
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                // Summary
                MIQCard {
                    VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                        Text(program.name)
                            .font(MIQTypography.title)
                        
                        HStack(spacing: MIQSpacing.md) {
                            Label(program.goal.displayName, systemImage: program.goal.icon)
                            Label(program.lengthWeeks.displayName, systemImage: "calendar")
                            Label(program.progressionScheme.type.displayName, systemImage: "chart.line.uptrend.xyaxis")
                        }
                        .font(MIQTypography.caption)
                        .foregroundStyle(MIQColors.secondaryText)
                    }
                }
                .padding(.horizontal, MIQSpacing.md)
                
                // Weekly split
                MIQSectionHeader(title: "Weekly Split")
                    .padding(.horizontal, MIQSpacing.md)
                
                ForEach(program.weeklySplit, id: \.dayOfWeek) { day in
                    HStack(spacing: MIQSpacing.sm) {
                        Text(day.dayName.prefix(3).uppercased())
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.secondaryText)
                            .frame(width: 40)
                        
                        if day.isRestDay {
                            Text("Rest Day")
                                .font(MIQTypography.callout)
                                .foregroundStyle(MIQColors.tertiaryText)
                                .italic()
                        } else {
                            Text(day.workoutType)
                                .font(MIQTypography.headline)
                                .foregroundStyle(MIQColors.primaryText)
                        }
                        
                        Spacer()
                        
                        if !day.isRestDay {
                            Image(systemName: "dumbbell")
                                .foregroundStyle(MIQColors.accent)
                                .font(.caption)
                        }
                    }
                    .padding(.vertical, MIQSpacing.xs)
                    .padding(.horizontal, MIQSpacing.md)
                }
                
                // First week preview
                let week1 = program.workouts(forWeek: 1)
                if !week1.isEmpty {
                    VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                        MIQSectionHeader(title: "Week 1 Preview")
                            .padding(.horizontal, MIQSpacing.md)
                        
                        ForEach(week1) { workout in
                            MIQCard {
                                VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                                    Text(workout.name)
                                        .font(MIQTypography.headline)
                                    
                                    Text("\(workout.exercises.count) exercises -- ~\(workout.estimatedDuration) min")
                                        .font(MIQTypography.caption)
                                        .foregroundStyle(MIQColors.secondaryText)
                                }
                            }
                            .padding(.horizontal, MIQSpacing.md)
                        }
                    }
                }
            }
            .padding(.vertical, MIQSpacing.md)
        }
    }
}
