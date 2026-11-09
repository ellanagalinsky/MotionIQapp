import SwiftUI
import AVKit

struct ExerciseDetailView: View {
    @Environment(AppState.self) private var appState
    let exercise: Exercise

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.large) {
                // Header
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                    // One therapeutic badge (Rehab outranks Prehab). The
                    // category and tags repeat the same word for these rows
                    // ("Prehab · Rehab · Prehab · prehab"), so they are
                    // dropped when they would only echo it.
                    let therapeutic: String? = exercise.isRehab ? "Rehab" : (exercise.isPrehab ? "Prehab" : nil)
                    let echoes: (String) -> Bool = { ["rehab", "prehab"].contains($0.lowercased()) }
                    let tags = exercise.movementTags.filter { !echoes($0) }

                    HStack(spacing: DesignSystem.Spacing.xs) {
                        if !exercise.category.isEmpty, !echoes(exercise.category) {
                            ExerciseBadge(text: exercise.category, color: DesignSystem.Colors.accent)
                        }
                        ExerciseBadge(text: exercise.difficulty, color: DesignSystem.Colors.accent)
                        if let therapeutic {
                            ExerciseBadge(
                                text: therapeutic,
                                color: exercise.isRehab ? DesignSystem.Colors.warning : DesignSystem.Colors.accent
                            )
                        }
                    }

                    if !tags.isEmpty {
                        FlowLayout(spacing: DesignSystem.Spacing.xxs) {
                            ForEach(tags, id: \.self) { tag in
                                Text(tag)
                                    .font(DesignSystem.Typography.caption)
                                    .padding(.horizontal, MIQSpacing.sm)
                                    .padding(.vertical, MIQSpacing.xs)
                                    .background(DesignSystem.Colors.surface)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                // Video. Shown only when the catalog row has an approved clip;
                // rows without one show nothing here rather than a placeholder
                // (App Review guideline 2.1 rejects visible "coming soon" blocks).
                if let url = URL(string: exercise.videoURL), !exercise.videoURL.isEmpty {
                    LoopingVideoView(url: url)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.large, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignSystem.Radius.large, style: .continuous)
                                .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                        )
                }

                // Muscles
                MIQCard {
                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                        Text("Target Muscles")
                            .font(DesignSystem.Typography.headline)
                            .foregroundStyle(DesignSystem.Colors.textPrimary)

                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
                            Text("Primary")
                                .font(DesignSystem.Typography.caption)
                                .foregroundStyle(DesignSystem.Colors.accent)

                            FlowLayout(spacing: DesignSystem.Spacing.xxs) {
                                ForEach(exercise.primaryMuscles, id: \.self) { muscle in
                                    Text(muscle)
                                        .font(DesignSystem.Typography.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(DesignSystem.Colors.accentMuted)
                                        .clipShape(Capsule())
                                }
                            }
                        }

                        if !exercise.secondaryMuscles.isEmpty {
                            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
                                Text("Secondary")
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)

                                FlowLayout(spacing: DesignSystem.Spacing.xxs) {
                                    ForEach(exercise.secondaryMuscles, id: \.self) { muscle in
                                        Text(muscle)
                                            .font(DesignSystem.Typography.caption)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(DesignSystem.Colors.surface)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                        }
                    }
                }

                // Equipment
                if !exercise.equipment.isEmpty {
                    MIQCard {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                            Text("Equipment")
                                .font(DesignSystem.Typography.headline)
                                .foregroundStyle(DesignSystem.Colors.textPrimary)

                            FlowLayout(spacing: DesignSystem.Spacing.xxs) {
                                ForEach(exercise.equipment, id: \.self) { item in
                                    Label(Exercise.displayEquipment(item), systemImage: "dumbbell")
                                        .font(DesignSystem.Typography.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(DesignSystem.Colors.surface)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }

                // Details
                MIQCard {
                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                        Text("Details")
                            .font(DesignSystem.Typography.headline)
                            .foregroundStyle(DesignSystem.Colors.textPrimary)

                        LabeledContent("Movement", value: exercise.movementPattern)
                        LabeledContent("Impact Level", value: exercise.impactLevel)
                        LabeledContent("Spinal Load", value: exercise.spinalLoad)
                        LabeledContent("Unilateral", value: exercise.unilateral ? "Yes" : "No")
                    }
                }

                // Contraindications
                if !exercise.contraindications.isEmpty {
                    MIQCard {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                            Label("Contraindications", systemImage: "exclamationmark.triangle")
                                .font(DesignSystem.Typography.headline)
                                .foregroundStyle(DesignSystem.Colors.warning)

                            Text("Avoid this exercise if you have:")
                                .font(DesignSystem.Typography.caption)
                                .foregroundStyle(DesignSystem.Colors.textSecondary)

                            FlowLayout(spacing: DesignSystem.Spacing.xxs) {
                                ForEach(exercise.contraindications, id: \.self) { contra in
                                    Text(contra)
                                        .font(DesignSystem.Typography.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(DesignSystem.Colors.warning.opacity(0.15))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }

                // Not medical advice, and a clear stop rule for every exercise
                ClinicalNotice(text: ClinicalNotice.exerciseStopRule)
            }
            .padding(DesignSystem.Spacing.medium)
            .padding(.bottom, 96)  // clears the floating tab bar so the last card can be read
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(exercise.name)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    withAnimation {
                        appState.toggleSavedExercise(exercise)
                    }
                } label: {
                    Image(systemName: appState.isExerciseSaved(exercise) ? "bookmark.fill" : "bookmark")
                        .foregroundStyle(appState.isExerciseSaved(exercise) ? DesignSystem.Colors.accent : DesignSystem.Colors.textSecondary)
                }
            }
        }
        .background(DesignSystem.Colors.background.ignoresSafeArea())
    }
}

private struct ExerciseBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(DesignSystem.Typography.caption)
            .foregroundStyle(color)
            .padding(.horizontal, MIQSpacing.sm)
            .padding(.vertical, MIQSpacing.xs)
            .background(color.opacity(0.1))
            .clipShape(Capsule())
    }
}

/// Simple flow layout for wrapping tags
struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: ProposedViewSize(width: bounds.width, height: bounds.height), subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (positions: [CGPoint], size: CGSize) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > maxWidth && currentX > 0 {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            positions.append(CGPoint(x: currentX, y: currentY))
            lineHeight = max(lineHeight, size.height)
            currentX += size.width + spacing
        }

        return (positions, CGSize(width: maxWidth, height: currentY + lineHeight))
    }
}
