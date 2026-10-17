import Foundation

/// Final safety gate applied to every exercise that reaches a workout,
/// regardless of which generator produced it (AI, algorithmic, augmenter).
///
/// Earlier filters only look at `movementPattern` and DB biomechanical
/// scores, so AI-named or synthetic exercises with unscored loads and a
/// generic pattern (e.g. "push" for an overhead press) slip through. This
/// guard matches restriction tokens against the exercise's name, tags,
/// equipment and pattern so "any overhead movement" really is blocked for
/// a cervical injury.
enum InjuryContraindicationGuard {

    /// Returns a human-readable reason if the exercise is contraindicated
    /// for any of the injuries, otherwise nil.
    static func violation(_ exercise: Exercise, injuries: [Injury]) -> String? {
        let active = injuries.filter(\.isActive)
        guard !active.isEmpty else { return nil }

        // Therapeutic work is prescribed for the injury itself. Check the RAW
        // pattern string, not the mapped enum: `MovementPattern.from` defaults
        // unknown strings to `.rehab`, which would exempt loaded lifts whose
        // DB pattern has no enum case (e.g. "overhead_press" → Push Press).
        let rawPattern = exercise.movementPattern.lowercased()
        let isTherapeutic = exercise.isRehab || exercise.isPrehab
            || rawPattern == "rehab" || rawPattern == "mobility"

        for injury in active {
            // Cervical injuries block ANY overhead reach or shrug, even when the
            // row is flagged therapeutic (Dumbbell Shrug is prehab for trapezius
            // myalgia, but a radiculopathy is provoked by overhead positioning
            // and by loaded upper-trap elevation).
            let isCervical = WorkoutEngine.injuryKey(for: injury.bodyPart) == "neck"
            let cervicalOverride = isCervical
                && (exercise.isOverhead || exercise.matchesRestriction("shrug"))
            if isTherapeutic && !cervicalOverride { continue }
            for token in restrictionTokens(for: injury) where exercise.matchesRestriction(token) {
                let label = injury.name.isEmpty ? injury.bodyPart.displayName : injury.name
                return "\(token.replacingOccurrences(of: "_", with: " ")) movements are contraindicated for \(label)"
            }
        }
        return nil
    }

    static func isContraindicated(_ exercise: Exercise, injuries: [Injury]) -> Bool {
        violation(exercise, injuries: injuries) != nil
    }

    static func filter(_ items: [WorkoutExercise], injuries: [Injury]) -> [WorkoutExercise] {
        items.filter { violation($0.exercise, injuries: injuries) == nil }
    }

    static func filter(_ exercises: [Exercise], injuries: [Injury]) -> [Exercise] {
        exercises.filter { violation($0, injuries: injuries) == nil }
    }

    /// Severity-based region restrictions plus diagnosis-specific restrictions
    /// from the injury catalog (which apply at every severity).
    static func restrictionTokens(for injury: Injury) -> Set<String> {
        var tokens = BodyRegionImpactMap.blockedPatterns(for: injury.bodyPart, severity: injury.severity)
        if let id = injury.catalogId, let entry = InjuryCatalog.entry(for: id) {
            tokens.formUnion(entry.contraindicatedMovements)
        }
        return tokens
    }
}

extension Exercise {

    /// True for any movement that loads or reaches overhead — pressing, jerks,
    /// snatches, handstands, overhead carries/squats, and vertical pulling.
    var isOverhead: Bool {
        let n = name.lowercased()
        let tags = Set(movementTags.map { $0.lowercased() })
        if tags.contains("overhead") { return true }
        let keywords = [
            "overhead", "military press", "shoulder press", "push press", "jerk",
            "snatch", "handstand", "pike push", "arnold press", "thruster",
            "wall ball", "turkish get", "windmill", "upright row",
            "pull-up", "pull up", "pullup", "chin-up", "chin up", "chinup",
            "pulldown", "pull-down", "pull down", "y-raise", "y raise",
            "behind the neck", "behind-the-neck", "landmine press"
        ]
        return keywords.contains { n.contains($0) }
    }

    /// Matches a restriction token from `BodyRegionImpactMap` /
    /// `InjuryCatalogEntry.contraindicatedMovements` against this exercise.
    func matchesRestriction(_ token: String) -> Bool {
        let n = name.lowercased()
        let pattern = movementPattern.lowercased()
        let tags = Set(movementTags.map { $0.lowercased() })
        let equip = equipment.map { $0.lowercased() }
        let hasBarbell = equip.contains { $0.contains("barbell") || $0.contains("trap bar") }

        switch token.lowercased() {
        case "overhead":
            return isOverhead
        case "shrug":
            return n.contains("shrug") || n.contains("upright row")
        case "heavy_pull":
            return pattern == "pull" && (hasBarbell || n.contains("deadlift") || n.contains("rack pull")
                || n.contains("pendlay") || n.contains("bent") || n.contains("shrug"))
        case "heavy_hinge":
            return pattern == "hinge" && hasBarbell
        case "axial_compression", "axial_load":
            if axialCompression >= 6 { return true }
            let loadedSpine = ["back squat", "front squat", "overhead squat", "good morning",
                               "zercher", "yoke", "barbell lunge", "barbell step"]
            if loadedSpine.contains(where: { n.contains($0) }) { return true }
            return hasBarbell && (pattern == "squat" || pattern == "hinge" || pattern == "lunge")
        case "neck_load", "cervical_load":
            let neck = ["neck bridge", "wrestler", "headstand", "inversion", "neck curl",
                        "neck extension", "neck harness", "behind the neck", "sit-up", "situp", "crunch"]
            return cervicalLoad >= 6 || neck.contains(where: { n.contains($0) })
        case "plyometric", "impact":
            if impactLoad >= 6 { return true }
            let jumpTags = ["plyometric", "explosive", "ballistic", "jumping"]
            if jumpTags.contains(where: tags.contains) { return true }
            return ["jump", "hop", "bound", "sprint", "box", "depth", "burpee", "skip"]
                .contains(where: { n.contains($0) })
        case "deep_squat":
            return pattern == "squat" && ["deep", "atg", "pistol", "full", "sissy"].contains(where: { n.contains($0) })
        case "wide_grip_push":
            return pattern == "push" && n.contains("wide")
        case "deep_press":
            return pattern == "push" && (n.contains("dip") || n.contains("fly") || n.contains("flye"))
        case "anti-rotation", "anti_rotation":
            return tags.contains("anti_rotation") || tags.contains("anti-rotation") || n.contains("pallof")
        case "carry":
            return pattern == "carry" || tags.contains("carry") || n.contains("carry") || n.contains("farmer")
        default:
            return pattern == token.lowercased() || tags.contains(token.lowercased())
        }
    }
}
