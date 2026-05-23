import SwiftUI

struct ProgramDetailView: View {
    @Environment(AppState.self) private var appState
    let program: Program
    @State private var selectedWeek: Int
    @State private var showCustomBuilder = false

    init(program: Program) {
        self.program = program
        _selectedWeek = State(initialValue: program.currentWeek)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: MIQSpacing.xl) {
                // Program header
                programHeader

                // Week selector
                weekSelector

                // Weekly split overview
                splitOverview

                // Workouts for selected week
                weekWorkouts

                // Create custom workout button
                PrimaryButton(title: "Create Custom Workout", icon: "plus") {
                    showCustomBuilder = true
                }
                .padding(.horizontal, MIQSpacing.lg)

                Spacer().frame(height: MIQSpacing.xxl)
            }
            .padding(.top, MIQSpacing.md)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(program.name)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .background(DesignSystem.Colors.background.ignoresSafeArea())
        .navigationDestination(for: Workout.self) { workout in
            WorkoutDetailWithNotesView(workout: workout)
        }
        .sheet(isPresented: $showCustomBuilder) {
            CustomWorkoutBuilderView(
                exercises: programExercises,
                programId: program.id
            )
            .environment(appState)
        }
    }

    private var programExercises: [Exercise] {
        var seen = Set<UUID>()
        return program.workouts.flatMap(\.exercises).compactMap { we in
            guard !seen.contains(we.exercise.id) else { return nil }
            seen.insert(we.exercise.id)
            return we.exercise
        }
    }

    // MARK: - Program Header

    private var programHeader: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(program.goal.displayName.uppercased())
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(DesignSystem.Colors.accent)
                        .tracking(2)

                    Text(program.lengthWeeks.displayName.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .tracking(1)
                }

                Spacer()

                Text(program.experienceLevel.displayName.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .tracking(1)
            }

            MIQProgressBar(progress: program.completionPercentage)

            Text("\(Int(program.completionPercentage * 100))% COMPLETE")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(1)
        }
        .padding(MIQSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
        .padding(.horizontal, MIQSpacing.lg)
    }

    // MARK: - Week Selector

    private var weekSelector: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            Text("WEEK \(selectedWeek)")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(2)
                .padding(.horizontal, MIQSpacing.lg)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: MIQSpacing.sm) {
                    ForEach(1...program.lengthWeeks.rawValue, id: \.self) { week in
                        MIQChip(
                            title: "W\(week)",
                            isSelected: week == selectedWeek
                        ) {
                            selectedWeek = week
                        }
                    }
                }
                .padding(.horizontal, MIQSpacing.lg)
            }
        }
    }

    // MARK: - Split Overview

    private var splitOverview: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            Text("WEEKLY SPLIT")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(2)
                .padding(.horizontal, MIQSpacing.lg)

            VStack(spacing: 0) {
                ForEach(program.weeklySplit, id: \.dayOfWeek) { day in
                    HStack(spacing: MIQSpacing.md) {
                        Text(day.dayName.prefix(3).uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.textTertiary)
                            .tracking(1)
                            .frame(width: 36, alignment: .leading)

                        if day.isRestDay {
                            Text("REST")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(DesignSystem.Colors.textTertiary)
                                .tracking(0.5)
                        } else {
                            Text(day.workoutType.uppercased())
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(DesignSystem.Colors.textPrimary)
                                .tracking(0.3)
                        }

                        Spacer()

                        if !day.isRestDay {
                            Image(systemName: "dumbbell")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(DesignSystem.Colors.accent)
                        }
                    }
                    .padding(.vertical, MIQSpacing.sm)
                    .padding(.horizontal, MIQSpacing.lg)

                    if day.dayOfWeek < 7 {
                        Rectangle()
                            .fill(DesignSystem.Colors.separator)
                            .frame(height: 0.5)
                            .padding(.horizontal, MIQSpacing.lg)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                    .fill(DesignSystem.Colors.card)
            )
            .padding(.horizontal, MIQSpacing.lg)
        }
    }

    // MARK: - Week Workouts

    private var weekWorkouts: some View {
        let workouts = program.workouts(forWeek: selectedWeek)

        return VStack(alignment: .leading, spacing: MIQSpacing.md) {
            Text("WORKOUTS")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(2)
                .padding(.horizontal, MIQSpacing.lg)

            if workouts.isEmpty {
                VStack(spacing: MIQSpacing.md) {
                    Image(systemName: "calendar")
                        .font(.system(size: 28, weight: .ultraLight))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                    Text("NO WORKOUTS YET")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .tracking(1)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, MIQSpacing.xl)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .fill(DesignSystem.Colors.card)
                )
                .padding(.horizontal, MIQSpacing.lg)
            } else {
                ForEach(workouts) { workout in
                    NavigationLink(value: workout) {
                        workoutDayCard(workout: workout)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, MIQSpacing.lg)
                }
            }
        }
    }

    private func workoutDayCard(workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: MIQSpacing.sm) {
                        Text("DAY \(workout.dayNumber)")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(DesignSystem.Colors.accent)
                            .tracking(1.5)

                        if workout.isCompleted {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(DesignSystem.Colors.success)
                        }

                        if appState.isFavorite(workoutId: workout.id) {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(DesignSystem.Colors.error)
                        }
                    }

                    Text(workout.name.uppercased())
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                        .tracking(0.3)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }

            // Exercise preview
            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                ForEach(Array(workout.exercises.prefix(4).enumerated()), id: \.element.id) { idx, ex in
                    HStack(spacing: MIQSpacing.sm) {
                        Text("\(idx + 1)")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.textTertiary)
                            .frame(width: 14)

                        Text(ex.exercise.name)
                            .font(DesignSystem.Typography.caption)
                            .foregroundStyle(DesignSystem.Colors.textSecondary)
                            .lineLimit(1)

                        Spacer()

                        Text("\(ex.sets)\u{00D7}\(ex.reps)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(DesignSystem.Colors.textTertiary)
                            .monospacedDigit()
                    }
                }

                if workout.exercises.count > 4 {
                    Text("+\(workout.exercises.count - 4) MORE")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .tracking(0.8)
                }
            }

            // Footer
            HStack(spacing: MIQSpacing.md) {
                Text("\(workout.exercises.count) EXERCISES")
                Text("\u{00B7}")
                Text("~\(workout.estimatedDuration) MIN")
            }
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(DesignSystem.Colors.textTertiary)
            .tracking(1)
        }
        .padding(MIQSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }
}
