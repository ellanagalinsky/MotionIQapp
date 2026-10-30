import Foundation

/// MotionIQ's user-facing program options, plus legacy cases kept so
/// existing persisted user data still decodes cleanly.
///
/// The 6 active programs (in display order):
/// 1. Strength & Rehab      — Bridging phase: safe training around an injury
/// 2. Return to Working Out — Gradual ramp after time off / injury
/// 3. Strength              — Traditional lifting, progressive overload
/// 4. Rehab                 — Pure PT recovery for an active injury
/// 5. Calisthenics          — Bodyweight skill-based progression
/// 6. Hyrox & Conditioning  — Hyrox-style: running + functional stations
enum Goal: String, Codable, CaseIterable, Identifiable, Hashable {

    // MARK: - Active Programs

    case rehabStrength       = "rehab_strength"
    case returnToWorkout     = "return_to_workout"
    case strength
    case rehabilitation
    case calisthenics
    case hyroxConditioning   = "hyrox_conditioning"

    // MARK: - Legacy (decode-only, hidden from program picker)

    case hypertrophy
    case conditioning
    case mobility
    case athleticPerformance = "athletic_performance"
    case endurance
    case weightLoss          = "weight_loss"
    case sport
    case generalFitness      = "general_fitness"
    /// Removed program — kept as decode-only so previously-saved data still
    /// loads. Programs with this goal should be migrated to `.rehabStrength`.
    case returnToSport       = "return_to_sport"

    var id: String { rawValue }

    /// The 6 user-facing program options in display order. Use this in
    /// the program picker instead of `allCases`.
    static let programOptions: [Goal] = [
        .rehabStrength,
        .returnToWorkout,
        .strength,
        .rehabilitation,
        .calisthenics,
        .hyroxConditioning
    ]

    // MARK: - Display

    var displayName: String {
        switch self {
        case .rehabStrength:       "Strength & Rehab"
        case .returnToWorkout:     "Return to Working Out"
        case .strength:            "Strength"
        case .rehabilitation:      "Rehab"
        case .calisthenics:        "Calisthenics"
        case .hyroxConditioning:   "Hyrox & Conditioning"
        // Legacy
        case .hypertrophy:         "Hypertrophy"
        case .conditioning:        "Conditioning"
        case .mobility:            "Mobility & Prehab"
        case .athleticPerformance: "Athletic Performance"
        case .endurance:           "Endurance"
        case .weightLoss:          "Weight Loss"
        case .sport:               "Sport"
        case .generalFitness:      "General Fitness"
        case .returnToSport:       "Return to Sport (legacy)"
        }
    }

    var description: String {
        switch self {
        case .rehabStrength:
            "Bridging phase. Rehab work alongside safe strength training in uninjured patterns."
        case .returnToWorkout:
            "Gradual return after injury, illness, or time off. 3-phase ramp: re-establish → foundation → progression."
        case .strength:
            "Traditional lifting. 3–5 days/week of progressive overload on compound movements."
        case .rehabilitation:
            "Pure PT recovery for an active injury. Isometrics, eccentric loading, and mobility — no strength progression yet."
        case .calisthenics:
            "Bodyweight-only progressive skill training. Push, pull, lower, and core skill ladders."
        case .hyroxConditioning:
            "Hyrox-style training. 8 × 1 km running blocks paired with functional stations: sled push/pull, burpee broad jumps, rowing, farmer carry, sandbag lunges, wall balls."
        // Legacy
        case .hypertrophy:         "Muscle building with higher volume."
        case .conditioning:        "Cardio-forward training: HIIT, circuits, metabolic finishers."
        case .mobility:            "Injury prevention through flexibility and activation."
        case .athleticPerformance: "Sport-specific power, speed, and agility."
        case .endurance:           "Improve stamina and cardiovascular fitness."
        case .weightLoss:          "Optimize body composition and fat loss."
        case .sport:               "Train for athletic performance."
        case .generalFitness:      "Well-rounded health and fitness."
        case .returnToSport:       "Post-rehab → athletic bridge (legacy)."
        }
    }

    var icon: String {
        switch self {
        case .rehabStrength:       "figure.strengthtraining.functional"
        case .returnToWorkout:     "arrow.up.heart"
        case .strength:            "dumbbell"
        case .rehabilitation:      "cross.circle"
        case .calisthenics:        "figure.gymnastics"
        case .hyroxConditioning:   "figure.run.treadmill"
        // Legacy
        case .hypertrophy:         "figure.strengthtraining.traditional"
        case .conditioning:        "bolt.heart.fill"
        case .mobility:            "figure.flexibility"
        case .athleticPerformance: "figure.run"
        case .endurance:           "heart.circle"
        case .weightLoss:          "flame"
        case .sport:               "sportscourt"
        case .generalFitness:      "figure.mixed.cardio"
        case .returnToSport:       "arrow.up.forward.circle"
        }
    }

    // MARK: - Gating

    /// Programs that require the user to have at least one active injury
    /// before they can be selected.
    var requiresActiveInjury: Bool {
        switch self {
        case .rehabilitation, .rehabStrength: true
        default: false
        }
    }

    /// Minimum experience level. Hyrox involves sustained high-intensity
    /// running plus loaded functional work — not safe for untrained users.
    var minimumExperience: ExperienceLevel? {
        switch self {
        case .hyroxConditioning, .athleticPerformance: .intermediate
        default: nil
        }
    }

    /// True if this program should be available for the given user.
    func isAvailable(forUser user: User?, hasActiveInjury: Bool) -> Bool {
        if requiresActiveInjury && !hasActiveInjury { return false }
        if let minExperience = minimumExperience {
            guard let level = user?.experienceLevel else { return false }
            return level.rank >= minExperience.rank
        }
        return true
    }

    /// Maps to the `TrainingGoal` used by `WorkoutGenerator`.
    var trainingGoal: TrainingGoal {
        switch self {
        case .rehabStrength:       .rehabStrength
        case .returnToWorkout:     .rehabStrength   // gradual ramp
        case .strength:            .strength
        case .rehabilitation:      .rehab
        case .calisthenics:        .hypertrophy     // bodyweight skills live in the 6–15 rep range, progressed by reps and rung
        case .hyroxConditioning:   .conditioning    // metabolic + functional
        // Legacy
        case .hypertrophy:         .hypertrophy
        case .conditioning:        .conditioning
        case .mobility:            .rehab
        case .athleticPerformance: .strength
        case .endurance:           .conditioning
        case .weightLoss:          .conditioning
        case .sport:               .strength
        case .generalFitness:      .hypertrophy
        case .returnToSport:       .rehabStrength
        }
    }
}
