import SwiftUI

/// Displays the AI-generated workout from AppState.generatedWorkout.
/// Shows each exercise with sets, reps, coaching insights, and
/// injury-aware adaptation notes in a premium, coach-like layout.
struct GeneratedWorkoutView: View {
    @Environment(AppState.self) private var appState
    @State private var appeared: Bool
    @State private var showActiveWorkout = false

    init(previewSkipAnimation: Bool = false) {
        _appeared = State(initialValue: previewSkipAnimation)
    }

    private var items: [WorkoutItem] { appState.generatedWorkout }
    private var hasInjuries: Bool { !appState.selectedInjuries.isEmpty }
    private var isRehabWorkout: Bool {
        hasInjuries && items.contains { $0.exercise.isRehab || $0.exercise.isPrehab || $0.exercise.isIsometric }
    }

    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()

            Group {
                if items.isEmpty {
                    emptyState
                } else {
                    workoutContent
                }
            }
        }
        .navigationTitle("Workout")
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: DesignSystem.Spacing.medium) {
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.system(size: 44, weight: .ultraLight))
                .foregroundStyle(DesignSystem.Colors.textTertiary)

            Text("NO WORKOUT GENERATED")
                .font(.system(size: 16, weight: .black))
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .tracking(1)

            Text("Select muscles and tap Generate to create a workout.")
                .font(DesignSystem.Typography.callout)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(DesignSystem.Spacing.xl)
    }

    // MARK: - Workout Content

    private var workoutContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                summaryHeader
                    .padding(.bottom, DesignSystem.Spacing.large)

                if hasInjuries {
                    adaptationBanner
                        .padding(.bottom, DesignSystem.Spacing.medium)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 6)
                        .animation(.easeOut(duration: 0.35).delay(0.05), value: appeared)
                }

                VStack(spacing: DesignSystem.Spacing.compact) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        exerciseCard(item: item, index: index)
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 10)
                            .animation(
                                .easeOut(duration: 0.35).delay(0.08 + Double(index) * 0.06),
                                value: appeared
                            )
                    }
                }

                MIQButton(title: "Start Workout", style: .primary) {
                    showActiveWorkout = true
                }
                .padding(.top, DesignSystem.Spacing.large)
                .opacity(appeared ? 1 : 0)
                .animation(.easeOut(duration: 0.4).delay(0.3), value: appeared)

                Spacer().frame(height: DesignSystem.Spacing.xl)
            }
            .padding(.horizontal, DesignSystem.Spacing.medium)
            .padding(.top, DesignSystem.Spacing.medium)
        }
        .onAppear { appeared = true }
        .onDisappear { appeared = false }
        .navigationDestination(isPresented: $showActiveWorkout) {
            // Quick generated workouts are not tied to a program; use a
            // transient Workout so completion still saves the set logs.
            ActiveWorkoutView(
                workout: Workout(name: workoutTitle, exercises: items.map { item in
                    WorkoutExercise(id: item.id, exercise: item.exercise,
                                    sets: item.sets, reps: item.reps,
                                    restSeconds: 90, notes: item.reason.isEmpty ? nil : item.reason)
                }),
                items: items
            )
        }
    }

    // MARK: - Summary Header

    private var summaryHeader: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
            Text(workoutTitle.uppercased())
                .font(.system(size: 28, weight: .black))
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .tracking(1)

            HStack(spacing: DesignSystem.Spacing.medium) {
                headerStat(icon: "figure.mixed.cardio", value: "\(items.count)", label: "exercises")
                headerStat(icon: "clock", value: estimatedDuration, label: "min")
                if isRehabWorkout {
                    headerStat(icon: "cross.circle", value: "Rehab", label: "focus")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func headerStat(icon: String, value: String, label: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
            Text(value)
                .font(DesignSystem.Typography.subheadline)
                .foregroundStyle(DesignSystem.Colors.textPrimary)
            Text(label)
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textTertiary)
        }
    }

    private var workoutTitle: String {
        if isRehabWorkout { return "Recovery Session" }
        switch appState.activeTrainingGoal {
        case .strength: return "Strength Session"
        case .hypertrophy: return "Hypertrophy Session"
        case .conditioning: return "Conditioning Session"
        case .rehab: return "Recovery Session"
        case .rehabStrength: return "Rehab + Strength Session"
        }
    }

    private var estimatedDuration: String {
        let avgMinPerExercise = isRehabWorkout ? 5 : 6
        return "\(items.count * avgMinPerExercise)"
    }

    // MARK: - Adaptation Banner

    private var adaptationBanner: some View {
        let injuryNames = appState.selectedInjuries.prefix(2).map { $0.bodyPart.displayName }
        let areaText = injuryNames.joined(separator: " & ")
        let severity = appState.selectedInjuries
            .map(\.severity)
            .max(by: { $0.sortOrder < $1.sortOrder })

        return HStack(spacing: DesignSystem.Spacing.small) {
            Image(systemName: "shield.checkered")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(adaptationAccent(for: severity))

            VStack(alignment: .leading, spacing: 2) {
                Text("ADAPTED FOR \(areaText.uppercased())")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .tracking(0.5)

                Text(adaptationSubtitle(for: severity))
                    .font(DesignSystem.Typography.caption2)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }

            Spacer()
        }
        .padding(DesignSystem.Spacing.compact)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.small, style: .continuous)
                .fill(adaptationAccent(for: severity).opacity(0.08))
        )
    }

    private func adaptationAccent(for severity: Severity?) -> Color {
        switch severity {
        case .severe: DesignSystem.Colors.error
        case .moderate: DesignSystem.Colors.warning
        default: DesignSystem.Colors.success
        }
    }

    private func adaptationSubtitle(for severity: Severity?) -> String {
        switch severity {
        case .severe: "Conservative loading with rehab focus"
        case .moderate: "Reduced intensity, injury-safe movements"
        default: "Adjusted exercise selection for recovery"
        }
    }

    // MARK: - Exercise Card

    private func exerciseCard(item: WorkoutItem, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: DesignSystem.Spacing.small) {
                Text("\(index + 1)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(DesignSystem.Colors.surface))

                Text(item.exercise.name.uppercased())
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .tracking(0.3)
                    .lineLimit(2)

                Spacer(minLength: 4)

                Button {
                    withAnimation { appState.toggleSavedExercise(item.exercise) }
                } label: {
                    Image(systemName: appState.isExerciseSaved(item.exercise) ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(appState.isExerciseSaved(item.exercise) ? DesignSystem.Colors.accent : DesignSystem.Colors.textTertiary)
                }
                .buttonStyle(.plain)

                if item.isSubstitution {
                    modifiedBadge
                }
            }
            .padding(.bottom, DesignSystem.Spacing.small)

            HStack(spacing: DesignSystem.Spacing.compact) {
                prescriptionPill(value: "\(item.sets)", label: item.sets == 1 ? "set" : "sets")
                Text("\u{00D7}")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                prescriptionPill(value: item.reps, label: item.reps.contains("sec") ? "" : "reps")
            }
            .padding(.bottom, DesignSystem.Spacing.small)

            let muscles = item.exercise.primaryMuscleGroups.map(\.displayName).joined(separator: " \u{00B7} ")
            if !muscles.isEmpty {
                Text(muscles.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(0.5)
                    .padding(.bottom, DesignSystem.Spacing.small)
            }

            if !item.reason.isEmpty {
                coachingReason(item.reason)
            }

            if let modReason = item.modificationReason, !modReason.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.triangle.swap")
                        .font(.system(size: 9, weight: .medium))
                    Text(modReason)
                        .font(DesignSystem.Typography.caption2)
                }
                .foregroundStyle(DesignSystem.Colors.warning.opacity(0.8))
                .padding(.top, DesignSystem.Spacing.xxs)
            }
        }
        .padding(DesignSystem.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }

    private func prescriptionPill(value: String, label: String) -> some View {
        HStack(spacing: 3) {
            Text(value)
                .font(DesignSystem.Typography.subheadline)
                .foregroundStyle(DesignSystem.Colors.textPrimary)
            if !label.isEmpty {
                Text(label)
                    .font(DesignSystem.Typography.caption2)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
        }
    }

    private func coachingReason(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.accent.opacity(0.7))
                .padding(.top, 2)

            Text(text)
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var modifiedBadge: some View {
        Text("MODIFIED")
            .font(.system(size: 9, weight: .black))
            .foregroundStyle(DesignSystem.Colors.warning)
            .tracking(0.8)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(DesignSystem.Colors.warning.opacity(0.12))
            )
    }
}

#Preview("Empty") {
    NavigationStack {
        GeneratedWorkoutView()
    }
    .environment(AppState())
}

#Preview("With Workout") {
    NavigationStack {
        GeneratedWorkoutView(previewSkipAnimation: true)
    }
    .environment(AppState.previewWithWorkout())
}
