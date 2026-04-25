import SwiftUI

struct ExerciseDetailView: View {
    let exercise: Exercise

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                // Header
                VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                    HStack(spacing: MIQSpacing.xs) {
                        ExerciseBadge(text: exercise.category, color: MIQColors.accent)
                        ExerciseBadge(text: exercise.difficulty, color: MIQColors.accentBlue)
                        if exercise.isRehab { ExerciseBadge(text: "Rehab", color: MIQColors.warning) }
                        if exercise.isPrehab { ExerciseBadge(text: "Prehab", color: MIQColors.accentBlue) }
                    }

                    if !exercise.movementTags.isEmpty {
                        FlowLayout(spacing: MIQSpacing.xxs) {
                            ForEach(exercise.movementTags, id: \.self) { tag in
                                Text(tag)
                                    .font(MIQTypography.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.white.opacity(0.08))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                // Video placeholder
                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge)
                    .fill(Color.white.opacity(0.05))
                    .frame(height: 200)
                    .overlay {
                        VStack(spacing: MIQSpacing.xs) {
                            Image(systemName: "play.circle")
                                .font(.system(size: 48))
                                .foregroundStyle(MIQColors.tertiaryText)
                            Text("Video Coming Soon")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.tertiaryText)
                        }
                    }

                // Muscles
                MIQCard {
                    VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                        Text("Target Muscles")
                            .font(MIQTypography.headline)

                        VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                            Text("Primary")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.accent)

                            FlowLayout(spacing: MIQSpacing.xxs) {
                                ForEach(exercise.primaryMuscles, id: \.self) { muscle in
                                    Text(muscle)
                                        .font(MIQTypography.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(MIQColors.accent.opacity(0.15))
                                        .clipShape(Capsule())
                                }
                            }
                        }

                        if !exercise.secondaryMuscles.isEmpty {
                            VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                                Text("Secondary")
                                    .font(MIQTypography.caption)
                                    .foregroundStyle(MIQColors.secondaryText)

                                FlowLayout(spacing: MIQSpacing.xxs) {
                                    ForEach(exercise.secondaryMuscles, id: \.self) { muscle in
                                        Text(muscle)
                                            .font(MIQTypography.caption)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.white.opacity(0.08))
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
                        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                            Text("Equipment")
                                .font(MIQTypography.headline)

                            FlowLayout(spacing: MIQSpacing.xxs) {
                                ForEach(exercise.equipment, id: \.self) { item in
                                    Label(item, systemImage: "dumbbell")
                                        .font(MIQTypography.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.white.opacity(0.08))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }

                // Details
                MIQCard {
                    VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                        Text("Details")
                            .font(MIQTypography.headline)

                        LabeledContent("Movement", value: exercise.movementPattern)
                        LabeledContent("Impact Level", value: exercise.impactLevel)
                        LabeledContent("Spinal Load", value: exercise.spinalLoad)
                        LabeledContent("Unilateral", value: exercise.unilateral ? "Yes" : "No")
                    }
                }

                // Contraindications
                if !exercise.contraindications.isEmpty {
                    MIQCard {
                        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                            Label("Contraindications", systemImage: "exclamationmark.triangle")
                                .font(MIQTypography.headline)
                                .foregroundStyle(MIQColors.warning)

                            Text("Avoid this exercise if you have:")
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.secondaryText)

                            FlowLayout(spacing: MIQSpacing.xxs) {
                                ForEach(exercise.contraindications, id: \.self) { contra in
                                    Text(contra)
                                        .font(MIQTypography.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(MIQColors.warning.opacity(0.15))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }
            }
            .padding(MIQSpacing.md)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(exercise.name)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .background(DesignSystem.Colors.background.ignoresSafeArea())
    }
}

private struct ExerciseBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(MIQTypography.caption)
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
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
