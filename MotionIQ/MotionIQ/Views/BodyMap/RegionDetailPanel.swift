import SwiftUI

/// Detail panel shown below the body diagram when a region is tapped.
/// Displays the muscle groups, matching exercises, active injuries,
/// and movement restrictions for the selected region.
struct RegionDetailPanel: View {
    let region: BodyRegion
    let onAddInjury: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.medium) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(region.displayName)
                        .font(DesignSystem.Typography.title)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                    
                    Text(region.muscleGroups.map(\.displayName).joined(separator: ", "))
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                
                Spacer()
                
                if region.isInjured, let severity = region.maxSeverity {
                    Label(severity.displayName, systemImage: severity.icon)
                        .font(DesignSystem.Typography.caption)
                        .foregroundStyle(severity.color)
                        .padding(.horizontal, MIQSpacing.sm)
                        .padding(.vertical, MIQSpacing.xs)
                        .background(severity.color.opacity(0.12))
                        .clipShape(Capsule())
                }
            }
            
            // Muscle group chips
            muscleGroupChips
            
            // Injuries section
            if !region.injuries.isEmpty {
                injuriesSection
            }
            
            // Restrictions section
            if !region.restrictions.isEmpty {
                restrictionsSection
            }
            
            // Removed exercises section (contraindicated)
            if region.hasRemovedExercises {
                removedExercisesSection
            }
            
            // Safe exercises section
            if !region.exercises.isEmpty {
                exercisesSection
            }
            
            // Actions
            actionButtons
        }
        .padding(DesignSystem.Spacing.medium)
        .background(DesignSystem.Colors.card)
        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.large))
        .overlay(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.large)
                .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
        )
    }
    
    // MARK: - Muscle Group Chips
    
    private var muscleGroupChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DesignSystem.Spacing.xs) {
                ForEach(region.muscleGroups) { muscle in
                    Text(muscle.displayName)
                        .font(DesignSystem.Typography.caption)
                        .padding(.horizontal, MIQSpacing.md)
                        .padding(.vertical, MIQSpacing.xs)
                        .background(DesignSystem.Colors.accent.opacity(0.12))
                        .foregroundStyle(DesignSystem.Colors.accent)
                        .clipShape(Capsule())
                }
            }
        }
    }
    
    // MARK: - Injuries
    
    private var injuriesSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            Label("Active Injuries", systemImage: "exclamationmark.triangle.fill")
                .font(DesignSystem.Typography.headline)
                .foregroundStyle(DesignSystem.Colors.warning)
            
            ForEach(region.injuries) { injury in
                HStack(spacing: DesignSystem.Spacing.small) {
                    Circle()
                        .fill(injury.severity.color)
                        .frame(width: 10, height: 10)
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text(injury.name.isEmpty ? injury.severity.displayName : injury.name)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(DesignSystem.Colors.textPrimary)
                        
                        HStack(spacing: 4) {
                            Text(injury.severity.displayName)
                                .font(.caption)
                                .foregroundStyle(injury.severity.color)
                            
                            if !injury.name.isEmpty {
                                Text("·")
                                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                                Text("\(region.removedExercises.count) exercises removed")
                                    .font(.caption)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                            }
                        }
                        
                        if let notes = injury.notes, !notes.isEmpty {
                            Text(notes)
                                .font(.caption)
                                .foregroundStyle(DesignSystem.Colors.textSecondary)
                        }
                    }
                    
                    Spacer()
                    
                    Text(injury.dateReported, style: .date)
                        .font(.caption2)
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                }
                .padding(DesignSystem.Spacing.small)
                .background(injury.severity.color.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.medium))
            }
        }
    }
    
    // MARK: - Restrictions
    
    private var restrictionsSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            Label("Movement Restrictions", systemImage: "nosign")
                .font(DesignSystem.Typography.headline)
                .foregroundStyle(DesignSystem.Colors.error)
            
            FlowLayout(spacing: MIQSpacing.sm) {
                ForEach(region.restrictions, id: \.self) { restriction in
                    Text(restriction.replacingOccurrences(of: "_", with: " "))
                        .font(DesignSystem.Typography.caption)
                        .padding(.horizontal, MIQSpacing.sm)
                        .padding(.vertical, MIQSpacing.xs)
                        .background(DesignSystem.Colors.error.opacity(0.08))
                        .foregroundStyle(DesignSystem.Colors.error)
                        .clipShape(Capsule())
                }
            }
        }
    }
    
    // MARK: - Removed Exercises (Contraindicated)
    
    private var removedExercisesSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            HStack {
                Label("Contraindicated", systemImage: "xmark.shield.fill")
                    .font(DesignSystem.Typography.headline)
                    .foregroundStyle(DesignSystem.Colors.error)
                
                Spacer()
                
                Text("\(region.removedPrimaryExercises.count) removed")
                    .font(.caption)
                    .foregroundStyle(DesignSystem.Colors.error.opacity(0.8))
            }
            
            ForEach(region.removedPrimaryExercises.prefix(4)) { exercise in
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    // Removed exercise row
                    HStack(spacing: DesignSystem.Spacing.xs) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(DesignSystem.Colors.error.opacity(0.7))
                        
                        VStack(alignment: .leading, spacing: 1) {
                            Text(exercise.name)
                                .font(.subheadline)
                                .strikethrough(color: DesignSystem.Colors.error.opacity(0.4))
                                .foregroundStyle(DesignSystem.Colors.textSecondary)
                            
                            Text(exercise.pattern.displayName + " · " + exercise.difficulty)
                                .font(.caption2)
                                .foregroundStyle(DesignSystem.Colors.textTertiary)
                        }
                        
                        Spacer()
                    }
                    
                    // Safe alternatives
                    let alts = region.alternatives[exercise.id] ?? []
                    if !alts.isEmpty {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
                            Text("Safe alternatives:")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(DesignSystem.Colors.accent)
                            
                            ForEach(alts) { alt in
                                HStack(spacing: DesignSystem.Spacing.xs) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption2)
                                        .foregroundStyle(DesignSystem.Colors.accent)
                                    
                                    Text(alt.name)
                                        .font(.caption)
                                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                                    
                                    Spacer()
                                    
                                    Text(alt.equipment.first ?? "")
                                        .font(.caption2)
                                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                                }
                            }
                        }
                        .padding(.leading, DesignSystem.Spacing.large)
                    }
                }
                .padding(DesignSystem.Spacing.small)
                .background(DesignSystem.Colors.error.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.medium))
            }
            
            if region.removedPrimaryExercises.count > 4 {
                Text("+\(region.removedPrimaryExercises.count - 4) more removed")
                    .font(.caption)
                    .foregroundStyle(DesignSystem.Colors.error.opacity(0.7))
            }
        }
    }
    
    // MARK: - Safe Exercises
    
    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            HStack {
                Label(
                    region.hasRemovedExercises ? "Safe Exercises" : "Exercises",
                    systemImage: region.hasRemovedExercises
                        ? "checkmark.shield.fill"
                        : "figure.strengthtraining.traditional"
                )
                .font(DesignSystem.Typography.headline)
                .foregroundStyle(
                    region.hasRemovedExercises ? DesignSystem.Colors.accent : DesignSystem.Colors.textPrimary
                )
                
                Spacer()
                
                Text("\(region.primaryExercises.count) primary")
                    .font(.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
            }
            
            ForEach(region.primaryExercises.prefix(5)) { exercise in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name)
                            .font(.subheadline)
                            .foregroundStyle(DesignSystem.Colors.textPrimary)
                        
                        HStack(spacing: 4) {
                            Text(exercise.difficulty)
                                .font(.caption2)
                                .foregroundStyle(DesignSystem.Colors.textSecondary)
                            
                            if !exercise.equipment.isEmpty {
                                Text("·")
                                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                                Text(exercise.equipment.first ?? "")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                            }
                            
                            if exercise.isRehab || exercise.isPrehab {
                                Text("·")
                                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                                Text(exercise.isRehab ? "Rehab" : "Prehab")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(DesignSystem.Colors.accent)
                            }
                        }
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                }
                .padding(DesignSystem.Spacing.small)
                .background(DesignSystem.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.medium))
            }
            
            if region.primaryExercises.count > 5 {
                Text("+\(region.primaryExercises.count - 5) more exercises")
                    .font(.caption)
                    .foregroundStyle(DesignSystem.Colors.accent)
            }
        }
    }
    
    // MARK: - Actions
    
    private var actionButtons: some View {
        HStack(spacing: DesignSystem.Spacing.small) {
            Button(action: onAddInjury) {
                Label(region.isInjured ? "Edit Injury" : "Report Injury",
                      systemImage: region.isInjured ? "pencil" : "plus.circle")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, MIQSpacing.md)
                    .background(DesignSystem.Colors.accentMuted)
                    .foregroundStyle(DesignSystem.Colors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.medium))
            }
        }
    }
}

#Preview {
    let removedEx = Exercise(name: "Wide-Grip Bench Press", movementPattern: "Push", primaryMuscles: ["Chest"], equipment: ["Barbell"], difficulty: "Intermediate")
    let sampleRegion = BodyRegion(
        bodyPart: .chest,
        muscleGroups: [.chest],
        exercises: [
            Exercise(name: "Dumbbell Fly", movementPattern: "Push", primaryMuscles: ["Chest"], equipment: ["Dumbbell"], difficulty: "Beginner"),
            Exercise(name: "Push-Up", movementPattern: "Push", primaryMuscles: ["Chest"], equipment: ["Bodyweight"], difficulty: "Beginner"),
        ],
        injuries: [
            Injury(bodyPart: .chest, severity: .mild, notes: "Strained pec minor")
        ],
        restrictions: ["deep_press", "wide_grip_press"],
        removedExercises: [removedEx],
        alternatives: [removedEx.id: [
            Exercise(name: "Cable Crossover", movementPattern: "Push", primaryMuscles: ["Chest"], equipment: ["Cable"], difficulty: "Beginner")
        ]]
    )
    
    RegionDetailPanel(region: sampleRegion, onAddInjury: {})
        .padding()
}
