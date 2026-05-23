import SwiftUI

/// Lets users build a custom workout by selecting exercises from the available pool.
struct CustomWorkoutBuilderView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let exercises: [Exercise]
    let programId: UUID

    @State private var workoutName = ""
    @State private var selectedExercises: [Exercise] = []
    @State private var searchText = ""

    private var filteredExercises: [Exercise] {
        if searchText.isEmpty { return exercises }
        let term = searchText.lowercased()
        return exercises.filter {
            $0.name.lowercased().contains(term) ||
            $0.movementPattern.lowercased().contains(term) ||
            $0.primaryMuscles.contains { $0.lowercased().contains(term) }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Workout name
                    nameField
                        .padding(.horizontal, MIQSpacing.lg)
                        .padding(.vertical, MIQSpacing.md)

                    // Selected count
                    if !selectedExercises.isEmpty {
                        selectedSummary
                            .padding(.horizontal, MIQSpacing.lg)
                            .padding(.bottom, MIQSpacing.md)
                    }

                    // Search
                    searchField
                        .padding(.horizontal, MIQSpacing.lg)
                        .padding(.bottom, MIQSpacing.md)

                    // Exercise list
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: MIQSpacing.sm) {
                            ForEach(filteredExercises) { exercise in
                                exerciseRow(exercise)
                            }
                        }
                        .padding(.horizontal, MIQSpacing.lg)
                        .padding(.bottom, MIQSpacing.xxxl)
                    }
                }
            }
            .navigationTitle("Custom Workout")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveWorkout()
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(canSave ? DesignSystem.Colors.accent : DesignSystem.Colors.textTertiary)
                    .disabled(!canSave)
                }
            }
        }
    }

    private var canSave: Bool {
        !workoutName.isEmpty && !selectedExercises.isEmpty
    }

    // MARK: - Name Field

    private var nameField: some View {
        TextField("Workout name", text: $workoutName)
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(DesignSystem.Colors.textPrimary)
            .padding(MIQSpacing.lg)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                    .fill(DesignSystem.Colors.card)
            )
    }

    // MARK: - Selected Summary

    private var selectedSummary: some View {
        HStack(spacing: MIQSpacing.sm) {
            Text("\(selectedExercises.count) EXERCISES SELECTED")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.accent)
                .tracking(1)

            Spacer()

            Button {
                selectedExercises.removeAll()
            } label: {
                Text("CLEAR")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(0.8)
            }
        }
    }

    // MARK: - Search

    private var searchField: some View {
        HStack(spacing: MIQSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.textTertiary)

            TextField("Search exercises...", text: $searchText)
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textPrimary)
        }
        .padding(MIQSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.small, style: .continuous)
                .fill(DesignSystem.Colors.surface)
        )
    }

    // MARK: - Exercise Row

    private func exerciseRow(_ exercise: Exercise) -> some View {
        let isSelected = selectedExercises.contains(exercise)

        return Button {
            withAnimation(DesignSystem.Animation.quick) {
                if isSelected {
                    selectedExercises.removeAll { $0.id == exercise.id }
                } else {
                    selectedExercises.append(exercise)
                }
            }
        } label: {
            HStack(spacing: MIQSpacing.md) {
                ZStack {
                    Circle()
                        .fill(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.surface)
                        .frame(width: 24, height: 24)

                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .black))
                            .foregroundStyle(.black)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                        .lineLimit(1)

                    HStack(spacing: MIQSpacing.sm) {
                        Text(exercise.movementPattern.uppercased())
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.accent)
                            .tracking(0.5)

                        Text(exercise.primaryMuscleGroups.map(\.displayName).joined(separator: ", "))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(DesignSystem.Colors.textTertiary)
                            .lineLimit(1)
                    }
                }

                Spacer()
            }
            .padding(MIQSpacing.md)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                    .fill(isSelected ? DesignSystem.Colors.accent.opacity(0.06) : DesignSystem.Colors.card)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Save

    private func saveWorkout() {
        let workoutExercises = selectedExercises.enumerated().map { index, exercise in
            WorkoutExercise(
                exercise: exercise,
                sets: 3,
                reps: "8-12",
                restSeconds: 90,
                order: index
            )
        }

        let workout = Workout(
            programId: programId,
            weekNumber: 1,
            dayNumber: 1,
            name: workoutName,
            exercises: workoutExercises,
            estimatedDuration: selectedExercises.count * 6,
            isCustom: true
        )

        appState.saveCustomWorkout(workout)
        dismiss()
    }
}
