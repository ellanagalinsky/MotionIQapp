import SwiftUI

/// Detail panel shown below the body diagram when a region is tapped.
/// Displays the muscle groups, matching exercises, active injuries,
/// and movement restrictions for the selected region.
struct RegionDetailPanel: View {
    let region: BodyRegion
    let onAddInjury: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(region.displayName)
                        .font(MIQTypography.title)
                    
                    Text(region.muscleGroups.map(\.displayName).joined(separator: ", "))
                        .font(MIQTypography.callout)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                
                Spacer()
                
                if region.isInjured, let severity = region.maxSeverity {
                    Label(severity.displayName, systemImage: severity.icon)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(severity.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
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
        .padding(MIQSpacing.md)
        .background(Color.white.opacity(0.05))
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge))
        .overlay(
            RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
    
    // MARK: - Muscle Group Chips
    
    private var muscleGroupChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: MIQSpacing.xs) {
                ForEach(region.muscleGroups) { muscle in
                    Text(muscle.displayName)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(MIQColors.accentBlue.opacity(0.12))
                        .foregroundStyle(MIQColors.accentBlue)
                        .clipShape(Capsule())
                }
            }
        }
    }
    
    // MARK: - Injuries
    
    private var injuriesSection: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
            Label("Active Injuries", systemImage: "exclamationmark.triangle.fill")
                .font(MIQTypography.headline)
                .foregroundStyle(MIQColors.warning)
            
            ForEach(region.injuries) { injury in
                HStack(spacing: MIQSpacing.sm) {
                    Circle()
                        .fill(injury.severity.color)
                        .frame(width: 10, height: 10)
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text(injury.name.isEmpty ? injury.severity.displayName : injury.name)
                            .font(.subheadline.weight(.medium))
                        
                        HStack(spacing: 4) {
                            Text(injury.severity.displayName)
                                .font(.caption)
                                .foregroundStyle(injury.severity.color)
                            
                            if !injury.name.isEmpty {
                                Text("·")
                                    .foregroundStyle(MIQColors.tertiaryText)
                                Text("\(region.removedExercises.count) exercises removed")
                                    .font(.caption)
                                    .foregroundStyle(MIQColors.secondaryText)
                            }
                        }
                        
                        if let notes = injury.notes, !notes.isEmpty {
                            Text(notes)
                                .font(.caption)
                                .foregroundStyle(MIQColors.secondaryText)
                        }
                    }
                    
                    Spacer()
                    
                    Text(injury.dateReported, style: .date)
                        .font(.caption2)
                        .foregroundStyle(MIQColors.tertiaryText)
                }
                .padding(MIQSpacing.sm)
                .background(injury.severity.color.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
            }
        }
    }
    
    // MARK: - Restrictions
    
    private var restrictionsSection: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
            Label("Movement Restrictions", systemImage: "nosign")
                .font(MIQTypography.headline)
                .foregroundStyle(MIQColors.error)
            
            FlowLayout(spacing: 6) {
                ForEach(region.restrictions, id: \.self) { restriction in
                    Text(restriction.replacingOccurrences(of: "_", with: " "))
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(MIQColors.error.opacity(0.08))
                        .foregroundStyle(MIQColors.error)
                        .clipShape(Capsule())
                }
            }
        }
    }
    
    // MARK: - Removed Exercises (Contraindicated)
    
    private var removedExercisesSection: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
            HStack {
                Label("Contraindicated", systemImage: "xmark.shield.fill")
                    .font(MIQTypography.headline)
                    .foregroundStyle(MIQColors.error)
                
                Spacer()
                
                Text("\(region.removedPrimaryExercises.count) removed")
                    .font(.caption)
                    .foregroundStyle(MIQColors.error.opacity(0.8))
            }
            
            ForEach(region.removedPrimaryExercises.prefix(4)) { exercise in
                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    // Removed exercise row
                    HStack(spacing: MIQSpacing.xs) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(MIQColors.error.opacity(0.7))
                        
                        VStack(alignment: .leading, spacing: 1) {
                            Text(exercise.name)
                                .font(.subheadline)
                                .strikethrough(color: MIQColors.error.opacity(0.4))
                                .foregroundStyle(MIQColors.secondaryText)
                            
                            Text(exercise.pattern.displayName + " · " + exercise.difficulty)
                                .font(.caption2)
                                .foregroundStyle(MIQColors.tertiaryText)
                        }
                        
                        Spacer()
                    }
                    
                    // Safe alternatives
                    let alts = region.alternatives[exercise.id] ?? []
                    if !alts.isEmpty {
                        VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                            Text("Safe alternatives:")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(MIQColors.accent)
                            
                            ForEach(alts) { alt in
                                HStack(spacing: MIQSpacing.xs) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption2)
                                        .foregroundStyle(MIQColors.accent)
                                    
                                    Text(alt.name)
                                        .font(.caption)
                                    
                                    Spacer()
                                    
                                    Text(alt.equipment.first ?? "")
                                        .font(.caption2)
                                        .foregroundStyle(MIQColors.tertiaryText)
                                }
                            }
                        }
                        .padding(.leading, MIQSpacing.lg)
                    }
                }
                .padding(MIQSpacing.sm)
                .background(MIQColors.error.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
            }
            
            if region.removedPrimaryExercises.count > 4 {
                Text("+\(region.removedPrimaryExercises.count - 4) more removed")
                    .font(.caption)
                    .foregroundStyle(MIQColors.error.opacity(0.7))
            }
        }
    }
    
    // MARK: - Safe Exercises
    
    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
            HStack {
                Label(
                    region.hasRemovedExercises ? "Safe Exercises" : "Exercises",
                    systemImage: region.hasRemovedExercises
                        ? "checkmark.shield.fill"
                        : "figure.strengthtraining.traditional"
                )
                .font(MIQTypography.headline)
                .foregroundStyle(
                    region.hasRemovedExercises ? MIQColors.accent : MIQColors.primaryText
                )
                
                Spacer()
                
                Text("\(region.primaryExercises.count) primary")
                    .font(.caption)
                    .foregroundStyle(MIQColors.secondaryText)
            }
            
            ForEach(region.primaryExercises.prefix(5)) { exercise in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name)
                            .font(.subheadline)
                        
                        HStack(spacing: 4) {
                            Text(exercise.difficulty)
                                .font(.caption2)
                                .foregroundStyle(MIQColors.secondaryText)
                            
                            if !exercise.equipment.isEmpty {
                                Text("·")
                                    .foregroundStyle(MIQColors.tertiaryText)
                                Text(exercise.equipment.first ?? "")
                                    .font(.caption2)
                                    .foregroundStyle(MIQColors.secondaryText)
                            }
                            
                            if exercise.isRehab || exercise.isPrehab {
                                Text("·")
                                    .foregroundStyle(MIQColors.tertiaryText)
                                Text(exercise.isRehab ? "Rehab" : "Prehab")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(MIQColors.accent)
                            }
                        }
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(MIQColors.tertiaryText)
                }
                .padding(MIQSpacing.sm)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
            }
            
            if region.primaryExercises.count > 5 {
                Text("+\(region.primaryExercises.count - 5) more exercises")
                    .font(.caption)
                    .foregroundStyle(MIQColors.accentBlue)
            }
        }
    }
    
    // MARK: - Actions
    
    private var actionButtons: some View {
        HStack(spacing: MIQSpacing.sm) {
            Button(action: onAddInjury) {
                Label(region.isInjured ? "Edit Injury" : "Report Injury",
                      systemImage: region.isInjured ? "pencil" : "plus.circle")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(MIQColors.accent.opacity(0.12))
                    .foregroundStyle(MIQColors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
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
