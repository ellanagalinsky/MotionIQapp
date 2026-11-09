import SwiftUI

struct SavedExercisesSection: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MIQSectionHeader(title: "Saved Exercises")

            if appState.savedExercises.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "bookmark")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                    Text("No saved exercises yet")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .fill(DesignSystem.Colors.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(appState.savedExercises.enumerated()), id: \.element.id) { index, exercise in
                        NavigationLink(value: exercise) {
                            HStack(spacing: 12) {
                                Image(systemName: "bookmark.fill")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(DesignSystem.Colors.accent)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(exercise.name)
                                        .font(DesignSystem.Typography.headline)
                                        .foregroundStyle(DesignSystem.Colors.textPrimary)

                                    HStack(spacing: 4) {
                                        Text(exercise.primaryMuscles.prefix(2).joined(separator: ", "))
                                        if !exercise.equipment.isEmpty {
                                            Text("·")
                                            Text(exercise.equipment.first.map(Exercise.displayEquipment) ?? "")
                                        }
                                    }
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                                }

                                Spacer()

                                Button {
                                    withAnimation {
                                        appState.toggleSavedExercise(exercise)
                                    }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                                        .padding(6)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)

                        if index < appState.savedExercises.count - 1 {
                            Divider()
                                .overlay(DesignSystem.Colors.separator)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .fill(DesignSystem.Colors.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                )
            }
        }
    }
}
