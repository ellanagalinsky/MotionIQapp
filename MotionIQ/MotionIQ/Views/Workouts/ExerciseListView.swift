import SwiftUI

struct ExerciseListView: View {
    @Environment(AppState.self) private var appState
    @State private var appeared = false

    var body: some View {
        AppLayout {
            if appState.filteredExercises.isEmpty {
                ContentUnavailableView(
                    "No Safe Exercises Available",
                    systemImage: "figure.cooldown",
                    description: Text("Adjust your muscle or injury selections to see exercises.")
                )
            } else {
                ScrollView {
                        LazyVStack(spacing: DesignSystem.Spacing.medium) {
                            // Header
                            VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                                Text("Recommended Exercises")
                                    .font(DesignSystem.Typography.title)

                                Text("\(appState.filteredExercises.count) exercises matched")
                                    .font(DesignSystem.Typography.subheadline)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, DesignSystem.Spacing.small)

                            ForEach(Array(appState.filteredExercises.enumerated()), id: \.element.id) { index, exercise in
                                GlassCardView {
                                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                                        Text(exercise.name)
                                            .font(DesignSystem.Typography.headline)
                                            .foregroundStyle(DesignSystem.Colors.textPrimary)

                                        Text(exercise.primaryMuscleGroups.map(\.displayName).joined(separator: ", "))
                                            .font(DesignSystem.Typography.subheadline)
                                            .foregroundStyle(DesignSystem.Colors.textSecondary)

                                        FlowLayout(spacing: MIQSpacing.sm) {
                                            TagView(
                                                text: exercise.pattern.displayName,
                                                color: colorForPattern(exercise.pattern)
                                            )

                                            ForEach(exercise.primaryMuscleGroups) { muscle in
                                                TagView(
                                                    text: muscle.displayName,
                                                    color: MIQColors.accentBlue
                                                )
                                            }
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .opacity(appeared ? 1 : 0)
                                .offset(y: appeared ? 0 : 12)
                                .animation(
                                    .easeOut(duration: 0.35).delay(Double(index) * 0.04),
                                    value: appeared
                                )
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                            }
                        }
                        .padding(.vertical, DesignSystem.Spacing.small)
                    }
                    .onAppear { appeared = true }
                    .onDisappear { appeared = false }
            }
        }
        .scrollContentBackground(.hidden)
        .navigationTitle("Exercises")
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
    }

    // MARK: - Pattern Colors

    private func colorForPattern(_ pattern: MovementPattern) -> Color {
        switch pattern {
        case .push:     MIQColors.accent
        case .pull:     MIQColors.accentBlue
        case .squat:    MIQColors.success
        case .hinge:    MIQColors.warning
        case .lunge:    MIQColors.severityModerate
        case .core:     .purple
        case .rotation: .indigo
        case .mobility: .teal
        case .rehab:    MIQColors.severityMild
        }
    }
}

// MARK: - Tag View

private struct TagView: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(DesignSystem.Typography.caption)
            .foregroundStyle(color)
            .padding(.horizontal, MIQSpacing.sm)
            .padding(.vertical, MIQSpacing.xs)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ExerciseListView()
    }
    .environment(AppState())
}
