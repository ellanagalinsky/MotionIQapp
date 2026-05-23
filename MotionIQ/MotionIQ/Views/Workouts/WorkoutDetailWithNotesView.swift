import SwiftUI

/// Full workout view with favorite toggle and per-exercise notes.
struct WorkoutDetailWithNotesView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let workout: Workout
    @State private var editingNoteId: UUID?
    @State private var noteText: String = ""
    @State private var showActiveWorkout = false

    private var isFavorite: Bool {
        appState.isFavorite(workoutId: workout.id)
    }

    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // Header
                    workoutHeader
                        .padding(.bottom, MIQSpacing.xl)

                    // Exercise list
                    VStack(spacing: MIQSpacing.md) {
                        ForEach(Array(workout.exercises.sorted(by: { $0.order < $1.order }).enumerated()), id: \.element.id) { index, exercise in
                            exerciseCard(exercise: exercise, index: index + 1)
                        }
                    }

                    // Start workout button
                    PrimaryButton(title: "Start Workout", icon: "play.fill") {
                        showActiveWorkout = true
                    }
                    .padding(.top, MIQSpacing.xl)

                    Spacer().frame(height: MIQSpacing.xxxl)
                }
                .padding(.horizontal, MIQSpacing.lg)
                .padding(.top, MIQSpacing.md)
            }
        }
        .navigationTitle(workout.name)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    appState.toggleFavorite(workout: workout)
                } label: {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(isFavorite ? DesignSystem.Colors.error : DesignSystem.Colors.textSecondary)
                }
            }
        }
        .navigationDestination(isPresented: $showActiveWorkout) {
            ActiveWorkoutView(items: workout.exercises.map { we in
                WorkoutItem(
                    id: we.id,
                    exercise: we.exercise,
                    sets: we.sets,
                    reps: we.reps,
                    reason: we.notes ?? ""
                )
            })
        }
    }

    // MARK: - Header

    private var workoutHeader: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            HStack {
                Text("DAY \(workout.dayNumber)")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(DesignSystem.Colors.accent)
                    .tracking(2)

                Spacer()

                if workout.isCompleted {
                    Text("COMPLETED")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.success)
                        .tracking(1)
                }
            }

            Text(workout.name.uppercased())
                .font(.system(size: 24, weight: .black))
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            HStack(spacing: MIQSpacing.md) {
                Label("\(workout.exercises.count)", systemImage: "figure.mixed.cardio")
                Label("~\(workout.estimatedDuration) min", systemImage: "clock")
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(DesignSystem.Colors.textTertiary)
        }
    }

    // MARK: - Exercise Card

    private func exerciseCard(exercise: WorkoutExercise, index: Int) -> some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            // Exercise info
            HStack(alignment: .top, spacing: MIQSpacing.md) {
                Text("\(index)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(DesignSystem.Colors.surface))

                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.exercise.name.uppercased())
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                        .tracking(0.3)

                    HStack(spacing: MIQSpacing.md) {
                        Text("\(exercise.sets) SETS")
                        Text("\u{00D7}")
                        Text(exercise.reps)
                        Text("\u{00B7}")
                        Text("\(exercise.restSeconds)s REST")
                    }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(0.5)

                    // Movement tags
                    HStack(spacing: MIQSpacing.xs) {
                        Text(exercise.exercise.movementPattern.uppercased())
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.accent)
                            .tracking(0.5)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(DesignSystem.Colors.accentMuted)
                            .clipShape(Capsule())

                        if exercise.exercise.isRehab {
                            Text("REHAB")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(DesignSystem.Colors.warning)
                                .tracking(0.5)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(DesignSystem.Colors.warning.opacity(0.12))
                                .clipShape(Capsule())
                        }
                    }
                }

                Spacer()
            }

            // Notes section
            if editingNoteId == exercise.id {
                noteEditor(exerciseId: exercise.id)
            } else if let notes = exercise.notes, !notes.isEmpty {
                existingNote(notes: notes, exerciseId: exercise.id)
            } else {
                addNoteButton(exerciseId: exercise.id)
            }
        }
        .padding(MIQSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }

    // MARK: - Note Components

    private func addNoteButton(exerciseId: UUID) -> some View {
        Button {
            noteText = ""
            editingNoteId = exerciseId
        } label: {
            HStack(spacing: MIQSpacing.sm) {
                Image(systemName: "note.text.badge.plus")
                    .font(.system(size: 11, weight: .medium))
                Text("ADD NOTE")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
            }
            .foregroundStyle(DesignSystem.Colors.textTertiary)
        }
    }

    private func existingNote(notes: String, exerciseId: UUID) -> some View {
        Button {
            noteText = notes
            editingNoteId = exerciseId
        } label: {
            HStack(alignment: .top, spacing: MIQSpacing.sm) {
                Image(systemName: "note.text")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(DesignSystem.Colors.accent.opacity(0.6))
                    .padding(.top, 2)

                Text(notes)
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)

                Spacer()

                Image(systemName: "pencil")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
            .padding(MIQSpacing.md)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.small, style: .continuous)
                    .fill(DesignSystem.Colors.surface)
            )
        }
        .buttonStyle(.plain)
    }

    private func noteEditor(exerciseId: UUID) -> some View {
        VStack(spacing: MIQSpacing.sm) {
            TextField("Add your notes...", text: $noteText, axis: .vertical)
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .lineLimit(1...5)
                .padding(MIQSpacing.md)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.small, style: .continuous)
                        .fill(DesignSystem.Colors.surface)
                )

            HStack {
                Button {
                    editingNoteId = nil
                } label: {
                    Text("CANCEL")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .tracking(0.8)
                }

                Spacer()

                Button {
                    appState.updateExerciseNotes(
                        workoutId: workout.id,
                        exerciseId: exerciseId,
                        notes: noteText
                    )
                    editingNoteId = nil
                } label: {
                    Text("SAVE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black)
                        .tracking(0.8)
                        .padding(.horizontal, MIQSpacing.lg)
                        .padding(.vertical, MIQSpacing.sm)
                        .background(DesignSystem.Colors.accent)
                        .clipShape(Capsule())
                }
            }
        }
    }
}
