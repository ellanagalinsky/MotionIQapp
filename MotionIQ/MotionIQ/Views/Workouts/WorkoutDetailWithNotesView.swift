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

                    // Exercise list — render-time split-focus filter so
                    // stale workouts (built before split-aware filter) don't
                    // show wrong exercises here even if the AppState heal
                    // hasn't run yet. Belt-and-suspenders correctness.
                    VStack(spacing: MIQSpacing.md) {
                        ForEach(Array(displayedExercises.enumerated()), id: \.element.id) { index, exercise in
                            exerciseCard(exercise: exercise, index: index + 1)
                        }
                    }

                    // Clinical coaching card — three-tab cue set generated
                    // from injury × phase × experience by ClinicalCoachingEngine.
                    coachingCard
                        .padding(.top, MIQSpacing.lg)

                    // Start workout button
                    MIQButton(title: "Start Workout", style: .primary) {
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
            ActiveWorkoutView(
                workout: workout,
                items: displayedExercises.map { we in
                    WorkoutItem(
                        id: we.id,
                        exercise: we.exercise,
                        sets: we.sets,
                        reps: we.reps,
                        reason: we.notes ?? "",
                        prescribedWeightLbs: we.prescribedWeightLbs
                    )
                }
            )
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

    /// Exercises filtered by the workout's split focus, sorted by order.
    /// Strips out any exercises that leaked into the wrong split (e.g.
    /// upper-body push exercises in a Lower Body session). This is the
    /// render-time safety net — `AppState.repairStaleSplitWorkouts()`
    /// also runs to mutate the underlying data, but this filter ensures
    /// the user never sees a mismatched exercise even if the heal hasn't
    /// run yet.
    private var displayedExercises: [WorkoutExercise] {
        let sorted = appState.visibleExercises(in: workout).sorted { $0.order < $1.order }
        // Planned programs place every exercise on purpose (core on a lower
        // day, carries on a run day); only name-era programs need the filter.
        if let program = appState.programs.first(where: { $0.id == workout.programId }), program.isPlanned {
            return sorted
        }
        let focus = SplitFocus.fromWorkoutName(workout.name)
        guard focus != .general else { return sorted }
        return sorted.filter {
            WorkoutGenerator.matchesSplitFocus($0.exercise, focus: focus)
        }
    }

    /// Aggregated clinical coaching card for this session. Walks all
    /// exercises in the workout, runs them through ClinicalCoachingEngine
    /// with the user's injuries and current rehab phase, and dedupes the
    /// resulting medical / rehab / performance cue arrays.
    private var coachingCard: some View {
        let injuries = appState.selectedInjuries
        let phase = RehabPhaseEngine.worstPhase(across: injuries)
        let level = appState.currentUser?.experienceLevel ?? .intermediate

        var combined = CoachingCueSet(medical: [], rehab: [], performance: [])
        for entry in workout.exercises {
            let set = ClinicalCoachingEngine.cues(
                for: entry.exercise,
                injuries: injuries,
                rehabPhase: phase,
                experienceLevel: level
            )
            combined.medical.append(contentsOf: set.medical)
            combined.rehab.append(contentsOf: set.rehab)
            combined.performance.append(contentsOf: set.performance)
        }
        // Deduplicate while preserving order
        combined.medical = uniqued(combined.medical)
        combined.rehab = uniqued(combined.rehab)
        combined.performance = uniqued(combined.performance)

        return MIQCoachingCard(cues: combined)
    }

    /// Order-preserving deduplication helper.
    private func uniqued(_ items: [String]) -> [String] {
        var seen = Set<String>()
        return items.filter { seen.insert($0).inserted }
    }

    /// Small arrow + label badge showing the user's recent progression
    /// direction on this exercise. Drawn from `AppState.strengthProfile`.
    /// Hidden for exercises with no history (avoids "→" on every new lift).
    @ViewBuilder
    private func trendIndicator(for exercise: Exercise) -> some View {
        let trend = appState.strengthProfile.trend(for: exercise.id)
        if trend != .unknown {
            let color: Color = {
                switch trend {
                case .up:      DesignSystem.Colors.success
                case .down:    DesignSystem.Colors.error
                case .stable:  DesignSystem.Colors.textTertiary
                case .unknown: DesignSystem.Colors.textTertiary
                }
            }()
            Image(systemName: trend.icon)
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(color)
                .accessibilityLabel("Progression trend \(trend)")
        }
    }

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
                    HStack(spacing: MIQSpacing.xs) {
                        Text(exercise.exercise.name.uppercased())
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.textPrimary)
                            .tracking(0.3)

                        // Progression trend (↑ → ↓) sourced from the
                        // user's strength profile across all programs.
                        trendIndicator(for: exercise.exercise)
                    }

                    HStack(spacing: MIQSpacing.md) {
                        Text("\(exercise.sets) SETS")
                        Text("\u{00D7}")
                        Text(exercise.reps)
                        if let rpe = exercise.targetRPE {
                            Text("\u{00B7}")
                            Text("RPE \(rpe)")
                                .foregroundStyle(rpeColor(rpe))
                        }
                        Text("\u{00B7}")
                        Text("\(exercise.restSeconds)s REST")
                    }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(0.5)

                    if let tempo = exercise.tempo {
                        HStack(spacing: MIQSpacing.xs) {
                            Image(systemName: "metronome")
                                .font(.system(size: 8, weight: .medium))
                            Text(tempo.uppercased())
                                .font(.system(size: 9, weight: .semibold))
                                .tracking(0.3)
                        }
                        .foregroundStyle(DesignSystem.Colors.textTertiary.opacity(0.8))
                    }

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

            // Recommended load lives on its own line — inside the meta row it
            // forced every token to wrap character-by-character.
            if let weight = exercise.prescribedWeightLbs {
                Label("Recommended load: \(appState.weightUnit.format(lbs: weight))", systemImage: "scalemass.fill")
                    .font(DesignSystem.Typography.caption.weight(.semibold))
                    .foregroundStyle(DesignSystem.Colors.accent)
            } else if appState.strengthProfile.exerciseAcceptsWeight(exercise.exercise),
               !exercise.exercise.isRehab {
                Label("Log the weight you use — the next session gets a recommended load", systemImage: "scalemass")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }

            PainReportButton(exercise: exercise.exercise)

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

    // RPE 1–4 easy (green), 5–7 moderate (yellow), 8–10 hard (red)
    private func rpeColor(_ rpe: Int) -> Color {
        switch rpe {
        case ...4: return DesignSystem.Colors.success
        case 5...7: return DesignSystem.Colors.warning
        default:   return DesignSystem.Colors.error
        }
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
