import SwiftUI

/// Lets the user customize an existing workout in a program:
///   - Rename the workout
///   - Reorder exercises
///   - Remove individual exercises
///   - Adjust sets/reps/rest per exercise
///   - Save changes back to the parent program
struct WorkoutEditSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let programID: UUID

    @State private var draft: Workout
    @State private var programVM = ProgramViewModel()

    init(workout: Workout, programID: UUID) {
        self.programID = programID
        _draft = State(initialValue: workout)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Workout name", text: $draft.name)
                }

                Section("Exercises") {
                    if draft.exercises.isEmpty {
                        Text("No exercises — remove the workout or add one below.")
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.tertiaryText)
                    } else {
                        ForEach($draft.exercises) { $exercise in
                            ExerciseEditRow(item: $exercise)
                        }
                        .onMove { from, to in
                            draft.exercises.move(fromOffsets: from, toOffset: to)
                            // Re-sequence order field to match
                            for i in draft.exercises.indices {
                                draft.exercises[i].order = i
                            }
                        }
                        .onDelete { offsets in
                            draft.exercises.remove(atOffsets: offsets)
                        }
                    }
                }

                Section("Estimated duration") {
                    Stepper(
                        "\(draft.estimatedDuration) min",
                        value: $draft.estimatedDuration,
                        in: 10...180,
                        step: 5
                    )
                }
            }
            .navigationTitle("Edit Workout")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        programVM.replaceWorkout(draft, in: programID)
                        dismiss()
                    }
                    .bold()
                }
                #if !os(macOS)
                ToolbarItem(placement: .navigation) {
                    EditButton()
                }
                #endif
            }
            .onAppear { programVM.bind(to: appState) }
        }
    }
}

/// Single-row editor for sets / reps / rest of one exercise.
private struct ExerciseEditRow: View {
    @Binding var item: WorkoutExercise

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.exercise.name)
                .font(MIQTypography.body)
                .foregroundStyle(MIQColors.primaryText)

            HStack(spacing: MIQSpacing.md) {
                Stepper("Sets: \(item.sets)", value: $item.sets, in: 1...8)
                    .font(.caption)
            }

            HStack(spacing: MIQSpacing.sm) {
                Text("Reps")
                    .font(.caption)
                    .foregroundStyle(MIQColors.tertiaryText)
                TextField("8-12", text: $item.reps)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 100)
            }

            Stepper("Rest: \(item.restSeconds)s",
                    value: $item.restSeconds,
                    in: 15...300,
                    step: 15)
                .font(.caption)
        }
        .padding(.vertical, 4)
    }
}
