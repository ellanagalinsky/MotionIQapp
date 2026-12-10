import SwiftUI

/// A single set's logged data during an active workout.
struct SetLog: Identifiable {
    let id = UUID()
    var weight: Double = 0
    var reps: Int = 0
    var isCompleted: Bool = false
}

/// Tracks user-editable data for one exercise in the active workout.
struct ExerciseLog: Identifiable {
    let id: UUID
    let workoutItem: WorkoutItem
    var targetSets: Int
    var targetReps: String
    var sets: [SetLog]
    var isExpanded: Bool = false

    init(from item: WorkoutItem) {
        self.id = item.id
        self.workoutItem = item
        self.targetSets = item.sets
        self.targetReps = item.reps
        // Prefill with the recommended load so the user only edits what
        // differs; without one, with what they lifted last time
        let seed = item.prescribedWeightLbs ?? item.lastLoggedWeightLbs ?? 0
        self.sets = (0..<item.sets).map { _ in SetLog(weight: seed) }
    }
}

/// Full-screen interactive workout session.
struct ActiveWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    let workout: Workout
    @State private var exercises: [ExerciseLog]
    @State private var elapsedSeconds: Int = 0
    @State private var timer: Timer?
    @State private var showFinishConfirmation = false
    @State private var showFlareCheck = false

    init(workout: Workout, items: [WorkoutItem]) {
        self.workout = workout
        _exercises = State(initialValue: items.map { ExerciseLog(from: $0) })
    }

    private var completedSets: Int {
        exercises.flatMap(\.sets).filter(\.isCompleted).count
    }

    private var totalSets: Int {
        exercises.flatMap(\.sets).count
    }

    private var allComplete: Bool {
        completedSets == totalSets && totalSets > 0
    }

    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()

            VStack(spacing: 0) {
                workoutHeader
                    .padding(.horizontal, MIQSpacing.lg)
                    .padding(.bottom, MIQSpacing.md)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: MIQSpacing.md) {
                        ForEach($exercises) { $exerciseLog in
                            exerciseCard(log: $exerciseLog)
                        }

                        Spacer().frame(height: 100)
                    }
                    .padding(.horizontal, MIQSpacing.lg)
                }
                .scrollDismissesKeyboard(.immediately)

                bottomBar
            }
        }
        .navigationBarBackButtonHidden()
        #if os(iOS)
        .toolbar(.hidden, for: .navigationBar)
        // The session owns the bottom edge — the tab bar would cover the Finish bar
        .toolbar(.hidden, for: .tabBar)
        #endif
        .onAppear {
            startTimer()
            withAnimation(DesignSystem.Animation.quick) { appState.isTabBarHidden = true }
        }
        .onDisappear {
            stopTimer()
            withAnimation(DesignSystem.Animation.quick) { appState.isTabBarHidden = false }
        }
        .confirmationDialog("Finish Workout?", isPresented: $showFinishConfirmation) {
            Button("Finish & Save") { showFlareCheck = true }
            Button("Discard", role: .destructive) { dismiss() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("\(completedSets)/\(totalSets) sets completed")
        }
        // Every finish goes through the flare-up question; answers shape the next two weeks
        .sheet(isPresented: $showFlareCheck) {
            FlareCheckSheet(
                exercises: exercises.map(\.workoutItem.exercise),
                injuries: appState.selectedInjuries.filter(\.isActive)
            ) { reports in
                showFlareCheck = false
                finishWorkout(flares: reports)
            }
        }
    }

    // MARK: - Header

    private var workoutHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(formatTime(elapsedSeconds))
                    .font(.system(size: 32, weight: .ultraLight, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                Text("\(completedSets)/\(totalSets) SETS")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(1.5)
            }

            Spacer()

            // Progress ring
            ZStack {
                Circle()
                    .stroke(DesignSystem.Colors.surface, lineWidth: 3)
                    .frame(width: 44, height: 44)

                Circle()
                    .trim(from: 0, to: totalSets > 0 ? CGFloat(completedSets) / CGFloat(totalSets) : 0)
                    .stroke(DesignSystem.Colors.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 44, height: 44)
                    .rotationEffect(.degrees(-90))
                    .animation(DesignSystem.Animation.smooth, value: completedSets)

                Text("\(Int(totalSets > 0 ? Double(completedSets) / Double(totalSets) * 100 : 0))%")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
        }
        .padding(.top, MIQSpacing.md)
    }

    // MARK: - Exercise Card

    private func exerciseCard(log: Binding<ExerciseLog>) -> some View {
        let exercise = log.wrappedValue.workoutItem.exercise
        let reason = log.wrappedValue.workoutItem.reason
        let setsCompleted = log.wrappedValue.sets.filter(\.isCompleted).count
        let totalExSets = log.wrappedValue.sets.count
        let isAllDone = setsCompleted == totalExSets

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(DesignSystem.Animation.quick) {
                    log.wrappedValue.isExpanded.toggle()
                }
            } label: {
                HStack(spacing: MIQSpacing.md) {
                    Circle()
                        .fill(isAllDone ? DesignSystem.Colors.success : DesignSystem.Colors.surface)
                        .frame(width: 28, height: 28)
                        .overlay(
                            isAllDone
                                ? AnyView(Image(systemName: "checkmark")
                                    .font(.system(size: 12, weight: .black))
                                    .foregroundStyle(.black))
                                : AnyView(Text("\(setsCompleted)/\(totalExSets)")
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .foregroundStyle(DesignSystem.Colors.textTertiary))
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name.uppercased())
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.textPrimary)
                            .tracking(0.3)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text("\(log.wrappedValue.targetSets) sets \u{00D7} \(log.wrappedValue.targetReps)")
                                .font(DesignSystem.Typography.caption)
                                .foregroundStyle(DesignSystem.Colors.textTertiary)
                            if let rec = log.wrappedValue.workoutItem.prescribedWeightLbs {
                                Text("REC \(appState.weightUnit.format(lbs: rec).uppercased())")
                                    .font(.system(size: 9, weight: .bold))
                                    .tracking(0.5)
                                    .foregroundStyle(DesignSystem.Colors.accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(DesignSystem.Colors.accentMuted)
                                    .clipShape(Capsule())
                            } else if appState.strengthProfile.exerciseAcceptsWeight(exercise) && !exercise.isRehab {
                                Text("LOG WEIGHT → REC NEXT TIME")
                                    .font(.system(size: 9, weight: .bold))
                                    .tracking(0.5)
                                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                            }
                        }
                    }

                    Spacer()

                    Image(systemName: log.wrappedValue.isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                }
            }
            .buttonStyle(.plain)
            .padding(MIQSpacing.lg)

            if log.wrappedValue.isExpanded {
                Rectangle()
                    .fill(DesignSystem.Colors.separator)
                    .frame(height: 0.5)

                VStack(spacing: 0) {
                    HStack {
                        setCountAdjuster(log: log)
                        Spacer()
                        PainReportButton(exercise: exercise)
                    }
                    .padding(.horizontal, MIQSpacing.lg)
                    .padding(.vertical, MIQSpacing.md)

                    HStack {
                        Text("SET")
                            .frame(width: 36)
                        Spacer()
                        Text("WEIGHT")
                            .frame(width: 80)
                        Text("REPS")
                            .frame(width: 60)
                        Text("")
                            .frame(width: 36)
                    }
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(1)
                    .padding(.horizontal, MIQSpacing.lg)
                    .padding(.bottom, MIQSpacing.sm)

                    ForEach(log.wrappedValue.sets.indices, id: \.self) { index in
                        setRow(
                            setIndex: index,
                            setLog: Binding(
                                get: { log.wrappedValue.sets[index] },
                                set: { log.wrappedValue.sets[index] = $0 }
                            )
                        )
                    }

                    if !reason.isEmpty {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "brain.head.profile")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(DesignSystem.Colors.accent.opacity(0.6))
                                .padding(.top, 2)

                            Text(reason)
                                .font(DesignSystem.Typography.caption2)
                                .foregroundStyle(DesignSystem.Colors.textTertiary)
                                .lineSpacing(2)
                        }
                        .padding(.horizontal, MIQSpacing.lg)
                        .padding(.vertical, MIQSpacing.md)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }

    // MARK: - Set Count Adjuster

    private func setCountAdjuster(log: Binding<ExerciseLog>) -> some View {
        HStack {
            Text("SETS")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .tracking(1)

            Spacer()

            HStack(spacing: MIQSpacing.md) {
                Button {
                    guard log.wrappedValue.targetSets > 1 else { return }
                    log.wrappedValue.targetSets -= 1
                    if log.wrappedValue.sets.count > log.wrappedValue.targetSets {
                        log.wrappedValue.sets.removeLast()
                    }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(DesignSystem.Colors.surface))
                }

                Text("\(log.wrappedValue.targetSets)")
                    .font(DesignSystem.Typography.subheadline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .monospacedDigit()
                    .frame(width: 24)

                Button {
                    guard log.wrappedValue.targetSets < 10 else { return }
                    log.wrappedValue.targetSets += 1
                    log.wrappedValue.sets.append(SetLog())
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(DesignSystem.Colors.surface))
                }
            }
        }
    }

    // MARK: - Set Row

    private func setRow(setIndex: Int, setLog: Binding<SetLog>) -> some View {
        HStack {
            Text("\(setIndex + 1)")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .frame(width: 36)

            Spacer()

            // Zero shows as an empty field so typing doesn't append to a "0".
            // Stored in pounds; shown and typed in the person's unit.
            let unit = appState.weightUnit
            let weightBinding = Binding<Double?>(
                get: {
                    guard setLog.wrappedValue.weight > 0 else { return nil }
                    return (unit.display(lbs: setLog.wrappedValue.weight) * 10).rounded() / 10
                },
                set: { setLog.wrappedValue.weight = unit.toLbs($0 ?? 0) }
            )
            let repsBinding = Binding<Int?>(
                get: { setLog.wrappedValue.reps > 0 ? setLog.wrappedValue.reps : nil },
                set: { setLog.wrappedValue.reps = $0 ?? 0 }
            )
            HStack(spacing: 4) {
                TextField("0", value: weightBinding, format: .number)
                    .font(DesignSystem.Typography.subheadline)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    .frame(width: 56)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(DesignSystem.Colors.surface)
                    )
                Text(unit.symbol)
                    .font(DesignSystem.Typography.caption2)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
            .frame(width: 80)

            TextField("0", value: repsBinding, format: .number)
                .font(DesignSystem.Typography.subheadline)
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .multilineTextAlignment(.center)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
                .frame(width: 40)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(DesignSystem.Colors.surface)
                )
                .frame(width: 60)

            Button {
                withAnimation(DesignSystem.Animation.quick) {
                    setLog.wrappedValue.isCompleted.toggle()
                }
            } label: {
                Image(systemName: setLog.wrappedValue.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(
                        setLog.wrappedValue.isCompleted
                            ? DesignSystem.Colors.accent
                            : DesignSystem.Colors.textTertiary
                    )
            }
            .frame(width: 36)
        }
        .padding(.horizontal, MIQSpacing.lg)
        .padding(.vertical, MIQSpacing.sm)
        .background(
            setLog.wrappedValue.isCompleted
                ? DesignSystem.Colors.accent.opacity(0.04)
                : Color.clear
        )
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(DesignSystem.Colors.separator)
                .frame(height: 0.5)

            HStack(spacing: MIQSpacing.md) {
                Button {
                    showFinishConfirmation = true
                } label: {
                    Text("END")
                        .font(.system(size: 14, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: MIQSpacing.buttonHeight)
                        .background(
                            RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                                .fill(DesignSystem.Colors.surface)
                        )
                }
                .buttonStyle(ScaleButtonStyle())

                Button {
                    showFlareCheck = true
                } label: {
                    HStack(spacing: 6) {
                        if allComplete {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .black))
                        }
                        Text(allComplete ? "COMPLETE" : "FINISH")
                            .font(.system(size: 15, weight: .bold))
                            .tracking(1)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: MIQSpacing.buttonHeight)
                    .foregroundStyle(.black)
                    .background(
                        RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                            .fill(allComplete ? DesignSystem.Colors.success : DesignSystem.Colors.accent)
                    )
                }
                .buttonStyle(ScaleButtonStyle())
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.vertical, MIQSpacing.md)
            .background(DesignSystem.Colors.background)
        }
    }

    // MARK: - Timer

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            elapsedSeconds += 1
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func formatTime(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%d:%02d", m, s)
    }

    // MARK: - Finish

    private func finishWorkout(flares: [FlareReport]) {
        stopTimer()
        let snapshot = exercises
        let duration = elapsedSeconds
        appState.completeWorkout(workout: workout, exercises: snapshot, durationSeconds: duration, flares: flares)
        // Let the sheet close before the screen underneath goes away
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            dismiss()
        }
    }
}

#Preview {
    let workout = Workout(name: "Push Day — Week 1")
    let items = [
        WorkoutItem(id: UUID(), exercise: Exercise(name: "Wall Sit Isometric Hold", movementPattern: "squat", movementTags: ["isometric"], primaryMuscles: ["quadriceps"], isRehab: true), sets: 3, reps: "30-45 sec", reason: "Isometric hold to reduce pain around your knee."),
        WorkoutItem(id: UUID(), exercise: Exercise(name: "Banded Terminal Knee Extension", movementPattern: "rehab", primaryMuscles: ["quadriceps"], isRehab: true), sets: 3, reps: "10-15", reason: "Controlled loading to promote tissue healing."),
        WorkoutItem(id: UUID(), exercise: Exercise(name: "Lat Pulldown", movementPattern: "pull", movementTags: ["compound"], primaryMuscles: ["lats"]), sets: 4, reps: "8-12", reason: "Pull movement away from injury site."),
    ]
    return NavigationStack {
        ActiveWorkoutView(workout: workout, items: items)
    }
    .environment(AppState())
}
