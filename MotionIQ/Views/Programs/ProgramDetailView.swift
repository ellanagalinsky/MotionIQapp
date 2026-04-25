import SwiftUI

struct ProgramDetailView: View {
    let program: Program
    @State private var selectedWeek: Int
    
    init(program: Program) {
        self.program = program
        _selectedWeek = State(initialValue: program.currentWeek)
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                // Program info header
                MIQCard {
                    VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                        HStack {
                            Label(program.goal.displayName, systemImage: program.goal.icon)
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.accent)
                            
                            Spacer()
                            
                            Text(program.experienceLevel.displayName)
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.secondaryText)
                        }
                        
                        Text("Progression: \(program.progressionScheme.type.displayName)")
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.secondaryText)
                        
                        MIQProgressBar(progress: program.completionPercentage)
                    }
                }
                .padding(.horizontal, MIQSpacing.md)
                
                // Week selector
                VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                    MIQSectionHeader(title: "Week \(selectedWeek)")
                        .padding(.horizontal, MIQSpacing.md)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: MIQSpacing.xs) {
                            ForEach(1...program.lengthWeeks.rawValue, id: \.self) { week in
                                MIQChip(
                                    title: "W\(week)",
                                    isSelected: week == selectedWeek
                                ) {
                                    selectedWeek = week
                                }
                            }
                        }
                        .padding(.horizontal, MIQSpacing.md)
                    }
                }
                
                // Weekly split
                VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                    MIQSectionHeader(title: "Workouts")
                        .padding(.horizontal, MIQSpacing.md)
                    
                    let weekWorkouts = program.workouts(forWeek: selectedWeek)
                    
                    if weekWorkouts.isEmpty {
                        MIQCard {
                            MIQEmptyState(
                                icon: "calendar",
                                title: "No Workouts",
                                message: "Workouts for this week haven't been generated yet"
                            )
                        }
                        .padding(.horizontal, MIQSpacing.md)
                    } else {
                        ForEach(weekWorkouts) { workout in
                            NavigationLink(value: workout) {
                                WorkoutRowCard(workout: workout)
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, MIQSpacing.md)
                        }
                    }
                }
            }
            .padding(.vertical, MIQSpacing.md)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(program.name)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .background(DesignSystem.Colors.background.ignoresSafeArea())
        .navigationDestination(for: Workout.self) { workout in
            WorkoutDetailView(workout: workout)
        }
    }
}

private struct WorkoutRowCard: View {
    let workout: Workout
    
    var body: some View {
        MIQCard {
            HStack {
                VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                    HStack {
                        Text("Day \(workout.dayNumber)")
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.accent)
                        
                        if workout.isCompleted {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(MIQColors.success)
                                .font(.caption)
                        }
                    }
                    
                    Text(workout.name)
                        .font(MIQTypography.headline)
                        .foregroundStyle(MIQColors.primaryText)
                    
                    Text("\(workout.exercises.count) exercises -- ~\(workout.estimatedDuration) min")
                        .font(MIQTypography.caption)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .foregroundStyle(MIQColors.tertiaryText)
            }
        }
    }
}
