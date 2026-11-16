import Foundation

/// Chooses the range-of-motion work for a mobility day.
///
/// A mobility day used to be filled from every prehab row in the catalog, so
/// "Mobility & Recovery" came out as wall sits, split squats and hamstring
/// curls with at most one stretch in it. The catalog files 68 rows as
/// mobility. This picks from those: the injured area's own range-of-motion
/// work first, then one row per body area, so a day covers the hips, the
/// upper back, the ankles and the shoulders instead of five drills for one
/// joint.
enum MobilityPlanner {

    /// The parts of the body a mobility row loosens. The order is the order a
    /// day is filled in when nothing is injured: the areas that limit most
    /// lifts come first.
    enum Area: Int, CaseIterable {
        case hips, thoracic, ankles, shoulders, lowerBack, neck, arms, legs
    }

    /// True for the rows the catalog files as range-of-motion work, by
    /// movement pattern or by type (hip flexor and calf stretches carry the
    /// type under another pattern).
    static func isMobility(_ exercise: Exercise) -> Bool {
        exercise.rawPattern == "mobility" || exercise.exerciseType == "mobility"
    }

    /// True for rows that are rehab for one condition and nothing else:
    /// nerve flossing, tendon gliding, a pendulum for a stiff shoulder. They
    /// belong to the person who has that injury, not on everyone's mobility
    /// day. The catalog marks general-purpose rows as prehab.
    static func isClinicalOnly(_ exercise: Exercise) -> Bool {
        exercise.isRehab && !exercise.isPrehab
    }

    /// Words in a row's name, then in its primary muscle, that place it.
    /// The name is read first: "Half Kneeling Thoracic Rotation" is filed
    /// under the obliques and is thoracic work.
    private static let nameWords: [(String, Area)] = [
        ("thoracic", .thoracic), ("open book", .thoracic), ("thread the needle", .thoracic),
        ("wall angel", .thoracic), ("cat camel", .thoracic),
        // Sciatic and femoral flossing treat the lower back; the arm nerves, the neck
        ("sciatic", .lowerBack), ("femoral", .lowerBack),
        ("cervical", .neck), ("nerve flossing", .neck), ("suboccipital", .neck),
        ("knee to chest", .lowerBack), ("press-up", .lowerBack), ("press up", .lowerBack), ("cat-cow", .lowerBack),
        ("hip", .hips), ("groin", .hips), ("piriformis", .hips),
        ("ankle", .ankles), ("calf", .ankles), ("toe", .ankles), ("plantar", .ankles), ("dorsiflexion", .ankles),
        ("soleus", .ankles),
        ("shoulder", .shoulders), ("pec ", .shoulders), ("sleeper", .shoulders), ("pendulum", .shoulders),
        ("wall slide", .shoulders), ("capsule", .shoulders),
        ("wrist", .arms), ("elbow", .arms), ("finger", .arms), ("triceps", .arms),
        ("knee", .legs), ("leg march", .legs), ("hamstring", .legs),
    ]

    private static let muscleWords: [(String, Area)] = [
        ("sciatic", .lowerBack), ("femoral", .lowerBack), ("lumbar", .lowerBack), ("lower_back", .lowerBack),
        ("erector", .lowerBack), ("multifidus", .lowerBack),
        ("thoracic", .thoracic), ("lower_trapezius", .thoracic), ("rhomboid", .thoracic),
        ("scalene", .neck), ("levator", .neck), ("upper_trapezius", .neck), ("sternocleido", .neck),
        ("cervical", .neck), ("longus", .neck), ("suboccipital", .neck), ("nerve", .neck),
        ("hip", .hips), ("adductor", .hips), ("abductor", .hips), ("glute", .hips), ("piriformis", .hips), ("psoas", .hips),
        ("ankle", .ankles), ("calves", .ankles), ("calf", .ankles), ("soleus", .ankles), ("gastrocnemius", .ankles),
        ("tibialis", .ankles), ("plantar", .ankles), ("foot", .ankles), ("peroneal", .ankles),
        ("shoulder", .shoulders), ("deltoid", .shoulders), ("rotator", .shoulders), ("pectoral", .shoulders),
        ("serratus", .shoulders), ("capsule", .shoulders),
        ("wrist", .arms), ("forearm", .arms), ("triceps", .arms), ("biceps", .arms), ("digitorum", .arms),
        ("hamstring", .legs), ("quadricep", .legs),
    ]

    /// The area a mobility row works, or nil when the catalog does not say.
    static func area(of exercise: Exercise) -> Area? {
        let name = exercise.name.lowercased()
        if let match = nameWords.first(where: { name.contains($0.0) }) { return match.1 }
        for muscle in exercise.primaryMuscles.map({ $0.lowercased() }) {
            if let match = muscleWords.first(where: { muscle.contains($0.0) }) { return match.1 }
        }
        return nil
    }

    /// The area an injury sits in.
    static func area(of injury: Injury) -> Area {
        switch WorkoutEngine.injuryKey(for: injury.bodyPart) {
        case "neck":                                 .neck
        case "shoulder", "chest":                    .shoulders
        case "upper_back":                           .thoracic
        case "lower_back", "core":                   .lowerBack
        case "upper_arm", "elbow", "forearm", "wrist": .arms
        case "hip":                                  .hips
        case "upper_leg", "knee":                    .legs
        default:                                     .ankles
        }
    }

    /// Up to `count` mobility rows for one day.
    ///
    /// - Parameters:
    ///   - general: range-of-motion rows anyone can do, already filtered for
    ///     safety and equipment and in the programme's own order.
    ///   - forInjury: rows from the rehab catalog for the injured regions,
    ///     filtered and ordered the same way. Clinical-only rows are taken
    ///     from here and nowhere else.
    ///   - injuries: the active injuries. Their areas are served first, with
    ///     up to two rows each.
    ///   - rotation: which mobility day of the week this is, so two days do
    ///     not open on the same areas.
    static func pick(
        count: Int, general: [Exercise], forInjury: [Exercise], injuries: [Injury], rotation: Int
    ) -> [Exercise] {
        guard count > 0 else { return [] }
        var picked: [Exercise] = []
        var names: Set<String> = []
        func take(_ exercise: Exercise) {
            guard picked.count < count, names.insert(exercise.name.lowercased()).inserted else { return }
            picked.append(exercise)
        }

        // 1. The injured areas' own work, up to two rows each and at most
        //    half the day, so the rest of the body is not crowded out
        let injured = injuries.filter(\.isActive).map { area(of: $0) }
        let injuredAreas = injured.enumerated().filter { injured.firstIndex(of: $0.element) == $0.offset }.map(\.element)
        let reserved = max(1, count / 2)
        for target in injuredAreas {
            let own = (forInjury + general.filter { !isClinicalOnly($0) }).filter { area(of: $0) == target }
            for exercise in own.prefix(2) where picked.count < reserved { take(exercise) }
        }

        // 2. One row per area, starting from a different area each day
        let everyone = (general + forInjury).filter { !isClinicalOnly($0) }
        let areas = Area.allCases
        let start = ((rotation % areas.count) + areas.count) % areas.count
        let order = Array(areas[start...] + areas[..<start])
        var covered = Set(picked.compactMap { area(of: $0) })
        for target in order where picked.count < count && !covered.contains(target) {
            if let exercise = everyone.first(where: { area(of: $0) == target && !names.contains($0.name.lowercased()) }) {
                take(exercise)
                covered.insert(target)
            }
        }

        // 3. Anything left over, when the areas ran out before the day was full
        for exercise in everyone where picked.count < count { take(exercise) }
        return picked
    }
}
