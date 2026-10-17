import SwiftUI

struct ExerciseRowView: View {
    @Environment(AppState.self) private var appState
    let workoutExercise: WorkoutExercise
    let index: Int
    var isActive: Bool = false

    private var exercise: Exercise { workoutExercise.exercise }

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            // Top row — number, name + muscle, safety badge
            HStack(alignment: .top, spacing: MIQSpacing.sm) {
                numberCircle

                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                        .font(.miqH4)
                        .foregroundStyle(Color.miqTextPrimary)
                        .lineLimit(2)

                    if let muscleLabel {
                        Text(muscleLabel)
                            .font(.miqCaption)
                            .foregroundStyle(Color.miqTextSecondary)
                    }
                }

                Spacer(minLength: MIQSpacing.xs)

                safetyBadge
            }

            // Prescription row — sets × reps, rest, iso/unilateral hints
            prescriptionRow

            // Save / chevron row — preserved from prior layout
            HStack(spacing: MIQSpacing.sm) {
                PainReportButton(exercise: exercise)

                Spacer()

                Button {
                    withAnimation { appState.toggleSavedExercise(exercise) }
                } label: {
                    Image(systemName: appState.isExerciseSaved(exercise) ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(
                            appState.isExerciseSaved(exercise)
                                ? Color.miqAccent
                                : Color.miqTextTertiary
                        )
                }
                .buttonStyle(.plain)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.miqTextTertiary)
            }
        }
        .padding(MIQSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                .fill(Color.miqSurfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                .stroke(
                    isActive ? Color.miqAccent : Color.miqBorder,
                    lineWidth: isActive ? 1.5 : 0.5
                )
        )
    }

    // MARK: - Number Circle

    /// Teal-outlined numbered circle. Solid fill while the exercise is
    /// active (the user is currently working through it).
    private var numberCircle: some View {
        Text("\(index)")
            .font(.miqMonoSm)
            .foregroundStyle(isActive ? .white : Color.miqAccent)
            .frame(width: 32, height: 32)
            .background(
                Circle().fill(isActive ? Color.miqAccent : Color.clear)
            )
            .overlay(
                Circle().stroke(Color.miqAccent, lineWidth: 1.5)
            )
    }

    // MARK: - Muscle Label

    private var muscleLabel: String? {
        let groups = exercise.primaryMuscleGroups.map(\.displayName)
        return groups.isEmpty ? nil : groups.prefix(2).joined(separator: " · ")
    }

    // MARK: - Prescription Row

    @ViewBuilder
    private var prescriptionRow: some View {
        HStack(spacing: MIQSpacing.sm) {
            // Type-specific icon + main prescription
            HStack(spacing: 6) {
                Image(systemName: prescriptionIcon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.miqAccent)

                Text(prescriptionText)
                    .font(.miqMono)
                    .foregroundStyle(Color.miqTextPrimary)
            }

            if exercise.unilateral && !exercise.isIsometric {
                Text("each side")
                    .font(.miqCaption)
                    .foregroundStyle(Color.miqTextSecondary)
            }

            Rectangle()
                .fill(Color.miqBorder)
                .frame(width: 1, height: 12)

            Text("\(workoutExercise.restSeconds)s rest")
                .font(.miqCaption)
                .foregroundStyle(Color.miqTextSecondary)

            Spacer()
        }
    }

    /// Stopwatch for isometric, ↔ for unilateral, dumbbell otherwise.
    private var prescriptionIcon: String {
        if exercise.isIsometric { return "stopwatch" }
        if exercise.unilateral  { return "arrow.left.and.right" }
        return "dumbbell.fill"
    }

    /// "3 × 45 sec" for isometric, "3 × 10" otherwise. If the stored reps
    /// already contain a unit (e.g. "30 sec", "AMRAP"), show as-is.
    private var prescriptionText: String {
        let reps = workoutExercise.reps.trimmingCharacters(in: .whitespaces)
        let sets = workoutExercise.sets
        let lowered = reps.lowercased()
        let alreadyHasUnit = lowered.contains("sec")
            || lowered.contains("min")
            || lowered.contains("amrap")

        if exercise.isIsometric && !alreadyHasUnit {
            return "\(sets) × \(reps) sec"
        }
        return "\(sets) × \(reps)"
    }

    // MARK: - Safety Badge

    /// Safe / Modify / Avoid pill based on the user's active injuries.
    /// Safe   — no contraindication detected
    /// Modify — contraindicated but a modification exists for this exercise
    /// Avoid  — contraindicated with no modification
    @ViewBuilder
    private var safetyBadge: some View {
        let status = safetyStatus
        Text(status.label.uppercased())
            .font(.miqCaption)
            .tracking(0.8)
            .foregroundStyle(status.color)
            .padding(.horizontal, MIQSpacing.sm)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(status.color.opacity(0.14))
            )
            .overlay(
                Capsule().stroke(status.color.opacity(0.35), lineWidth: 0.5)
            )
    }

    private enum SafetyStatus {
        case safe, modify, avoid

        var label: String {
            switch self {
            case .safe:   "Safe"
            case .modify: "Modify"
            case .avoid:  "Avoid"
            }
        }

        var color: Color {
            switch self {
            case .safe:   Color.miqSafe
            case .modify: Color.miqCaution
            case .avoid:  Color.miqDanger
            }
        }
    }

    private var safetyStatus: SafetyStatus {
        let actives = appState.selectedInjuries.filter(\.isActive)
        guard !actives.isEmpty else { return .safe }
        let contraindicated = actives.contains { !$0.isSafe(for: exercise) }
            || InjuryContraindicationGuard.isContraindicated(exercise, injuries: actives)
        guard contraindicated else { return .safe }
        let baseId = exercise.id.uuidString.lowercased()
        let hasMod = appState.exerciseModifications.contains {
            $0.baseExerciseId.lowercased() == baseId
        }
        return hasMod ? .modify : .avoid
    }
}
