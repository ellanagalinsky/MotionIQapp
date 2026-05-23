import Foundation

struct WorkoutItem: Identifiable {
    let id: UUID
    let exercise: Exercise
    let sets: Int
    let reps: String
    let reason: String

    /// True if this exercise replaced a contraindicated one.
    var isSubstitution: Bool = false

    /// The human-readable reason for the substitution (e.g. "Safer for shoulder injury").
    /// Nil when `isSubstitution` is false.
    var modificationReason: String? = nil
}

struct WorkoutGenerator {

    private let clinicalMapping: [BodyPart: Set<MuscleGroup>]

    init(clinicalMapping: [BodyPart: Set<MuscleGroup>] = [:]) {
        self.clinicalMapping = clinicalMapping
    }

    /// Generates a goal-specific workout from a pre-sorted exercise list.
    ///
    /// The input list is assumed to be sorted by safety score (best first),
    /// so the generator prefers higher-scored exercises by taking from the
    /// front of the list after any goal-specific filtering.
    ///
    /// Programming principles per goal:
    /// - **Rehab**: Controlled, low-impact movements. 2-3 sets, 10-15 reps or time-based.
    /// - **Strength**: Compound-heavy. 3-4 sets, 5-8 reps.
    /// - **Hypertrophy**: Moderate load, mix of compound + isolation. 3-4 sets, 8-12 reps.
    /// - **Conditioning**: Lighter movements, higher reps. 3 sets, 12-20 reps.
    func generateWorkout(
        from exercises: [Exercise],
        goal: TrainingGoal,
        injuries: [Injury] = [],
        substitutions: [UUID: Substitution] = [:],
        injuryTolerance: InjuryTolerance = .none
    ) -> [WorkoutItem] {
        guard !exercises.isEmpty else { return [] }

        // Rehab goal uses a specialized PT-based selection pipeline
        if goal == .rehab && !injuries.isEmpty {
            return generateRehabWorkout(
                from: exercises,
                injuries: injuries,
                substitutions: substitutions
            )
        }

        // Rehab + Strength hybrid: rehab exercises for injury, then
        // strength exercises for uninjured muscle groups
        if goal == .rehabStrength && !injuries.isEmpty {
            return generateRehabStrengthWorkout(
                from: exercises,
                injuries: injuries,
                substitutions: substitutions,
                injuryTolerance: injuryTolerance
            )
        }

        // Clinical contraindication filter — excludes exercises that load
        // injured or kinetically-linked muscle groups. Checks both primary
        // and secondary muscles plus exercise traits (impact, spinal load,
        // explosive movements).
        var safePool = exercises
        if !injuries.isEmpty {
            let contraindicatedMuscles = clinicallyContraindicatedMuscles(for: injuries)
            safePool = exercises.filter { exercise in
                let exerciseMuscles = Set(exercise.primaryMuscleGroups + exercise.secondaryMuscleGroups)
                return exerciseMuscles.isDisjoint(with: contraindicatedMuscles)
                    && !Self.isExerciseTraitUnsafe(exercise, for: injuries)
            }

            let poolNames = Set(safePool.map { $0.name.lowercased() })
            let safeSupplemental = Self.supplementalExercises.filter { exercise in
                let exerciseMuscles = Set(exercise.primaryMuscleGroups + exercise.secondaryMuscleGroups)
                return exerciseMuscles.isDisjoint(with: contraindicatedMuscles)
                    && !Self.isExerciseTraitUnsafe(exercise, for: injuries)
                    && !poolNames.contains(exercise.name.lowercased())
            }
            safePool += safeSupplemental

            if safePool.isEmpty { safePool = exercises }
        }

        let config = programConfig(for: goal)

        let preferred = safePool.filter(config.preferenceFilter)
        let others = safePool.filter { !config.preferenceFilter($0) }

        let pool = preferred + others
        let targetCount = min(safePool.count, config.exerciseCount)

        // Build the selection with balance constraints
        let selected = selectBalanced(
            from: pool,
            targetCount: targetCount,
            injuries: injuries,
            injuryTolerance: injuryTolerance
        )

        return selected.map { exercise in
            let prescription = prescribe(exercise: exercise, config: config)
            let sub = substitutions[exercise.id]
            return WorkoutItem(
                id: UUID(),
                exercise: exercise,
                sets: prescription.sets,
                reps: prescription.reps,
                reason: reason(for: exercise, goal: goal, injuries: injuries, workout: selected, substitution: sub),
                isSubstitution: sub != nil,
                modificationReason: sub?.reason
            )
        }
    }

    // MARK: - Evidence-Based Rehab Workout Generation

    /// Generates a rehabilitation workout tailored to specific injury sites.
    ///
    /// Based on current sports medicine and physical therapy research:
    /// - **Phase 1 (Isometric)**: Pain-free isometric holds to maintain tendon
    ///   loading and neuromuscular activation without joint movement.
    ///   (Rio et al. 2015, Br J Sports Med — isometric contractions reduce pain)
    /// - **Phase 2 (Eccentric)**: Slow eccentric loading to promote collagen
    ///   remodeling and tendon adaptation.
    ///   (Alfredson protocol, Br J Sports Med 1998)
    /// - **Phase 3 (Mobility)**: Controlled ROM work to maintain joint health
    ///   and prevent adhesions.
    /// - **Phase 4 (Light strengthening)**: Low-load exercises targeting the
    ///   injury-adjacent muscles for stabilization and support.
    ///   (Blanpied et al. 2017, JOSPT — graded exposure)
    ///
    /// Selection priority per injury site:
    /// 1. Rehab exercises targeting the injured muscle groups
    /// 2. Prehab exercises for the injured region
    /// 3. Isometric exercises for the area
    /// 4. Mobility exercises for adjacent joints
    /// 5. Light compound movements that don't load the injury
    private func generateRehabWorkout(
        from exercises: [Exercise],
        injuries: [Injury],
        substitutions: [UUID: Substitution]
    ) -> [WorkoutItem] {
        let injuredMuscles = Set(injuries.flatMap(\.affectedMuscleGroups))
        var selected: [Exercise] = []
        var usedIDs: Set<UUID> = []

        // Helper to add an exercise if not already used
        func tryAdd(_ exercise: Exercise) -> Bool {
            guard usedIDs.insert(exercise.id).inserted else { return false }
            selected.append(exercise)
            return true
        }

        // Tier 1: Rehab exercises directly targeting injury sites
        let rehabForSite = exercises.filter { ex in
            (ex.isRehab || ex.pattern == .rehab) &&
            ex.allMuscleGroups.contains(where: { injuredMuscles.contains($0) })
        }
        for ex in rehabForSite.prefix(2) { _ = tryAdd(ex) }

        // Tier 2: Prehab / activation exercises for the injury area
        let prehabForSite = exercises.filter { ex in
            ex.isPrehab && !ex.isRehab &&
            ex.allMuscleGroups.contains(where: { injuredMuscles.contains($0) })
        }
        for ex in prehabForSite.prefix(2) { _ = tryAdd(ex) }

        // Tier 3: Isometric exercises (pain-reducing, safe under load)
        let isometrics = exercises.filter { ex in
            ex.isIsometric && !usedIDs.contains(ex.id)
        }
        // Prefer isometrics that target the injured area
        let isometricsForSite = isometrics.filter { ex in
            ex.allMuscleGroups.contains(where: { injuredMuscles.contains($0) })
        }
        let isometricOther = isometrics.filter { ex in
            !ex.allMuscleGroups.contains(where: { injuredMuscles.contains($0) })
        }
        for ex in (isometricsForSite + isometricOther).prefix(1) { _ = tryAdd(ex) }

        // Tier 4: Mobility work for adjacent joints
        let mobilityExercises = exercises.filter { ex in
            (ex.pattern == .mobility || ex.isPrehab) && !usedIDs.contains(ex.id)
        }
        for ex in mobilityExercises.prefix(1) { _ = tryAdd(ex) }

        // Tier 5: Light compound movements that avoid the injury
        // These maintain overall fitness without aggravating the injury
        if selected.count < 5 {
            let lightCompounds = exercises.filter { ex in
                !usedIDs.contains(ex.id) &&
                !ex.isRehab && !ex.isPrehab &&
                ex.pattern != .mobility && ex.pattern != .rehab &&
                ex.impactLevel.lowercased() != "high" &&
                ex.spinalLoad.lowercased() != "high" &&
                !ex.allMuscleGroups.contains(where: { injuredMuscles.contains($0) })
            }
            for ex in lightCompounds.prefix(5 - selected.count) { _ = tryAdd(ex) }
        }

        // Fallback: if we still have very few, add any safe exercise
        if selected.count < 3 {
            let remaining = exercises.filter { !usedIDs.contains($0.id) }
            for ex in remaining.prefix(3 - selected.count) { _ = tryAdd(ex) }
        }

        // Prescribe with rehab-appropriate sets/reps
        return selected.map { exercise in
            let rx = prescribeRehab(exercise: exercise, injuries: injuries)
            let sub = substitutions[exercise.id]
            return WorkoutItem(
                id: UUID(),
                exercise: exercise,
                sets: rx.sets,
                reps: rx.reps,
                reason: rehabReason(for: exercise, injuries: injuries),
                isSubstitution: sub != nil,
                modificationReason: sub?.reason
            )
        }
    }

    /// Prescribes sets/reps for a rehab exercise based on PT principles.
    ///
    /// - Isometric: 3-5 sets × 30-45 sec holds (Rio et al. pain protocol)
    /// - Rehab/prehab: 2-3 sets × 10-15 reps, controlled tempo
    /// - Mobility: 2 sets × 30 sec holds or 8-10 reps
    /// - Light strength: 2-3 sets × 12-15 reps, pain-free ROM only
    private func prescribeRehab(exercise: Exercise, injuries: [Injury]) -> Prescription {
        let worstSeverity = injuries.map(\.severity).max(by: {
            severityRank($0) < severityRank($1)
        }) ?? .mild

        if exercise.isIsometric {
            // Isometric loading — evidence: reduces tendon pain within session
            let holdTime = worstSeverity == .severe ? "20-30 sec" : "30-45 sec"
            let sets = worstSeverity == .severe ? 3 : 5
            return Prescription(sets: sets, reps: holdTime)
        }

        if exercise.isRehab || exercise.pattern == .rehab {
            // Rehab exercises — controlled, sub-maximal
            let sets = worstSeverity == .severe ? 2 : 3
            return Prescription(sets: sets, reps: "10-15")
        }

        if exercise.pattern == .mobility {
            // Mobility — gentle ROM maintenance
            return Prescription(sets: 2, reps: "30 sec hold")
        }

        if exercise.isPrehab {
            // Prehab / activation — light neuromuscular priming
            return Prescription(sets: 2, reps: "12-15")
        }

        // Light strengthening — conservative loading
        let sets = worstSeverity == .severe ? 2 : 3
        let reps = worstSeverity == .severe ? "8-10" : "12-15"
        return Prescription(sets: sets, reps: reps)
    }

    /// Generates a human-readable reason for why a rehab exercise was selected.
    private func rehabReason(for exercise: Exercise, injuries: [Injury]) -> String {
        let injuredMuscles = Set(injuries.flatMap(\.affectedMuscleGroups))
        let exerciseMuscles = Set(exercise.allMuscleGroups)
        let injuredAreas = injuries.map { $0.bodyPart.displayName.lowercased() }
        let area = injuredAreas.first ?? "injured area"

        if exercise.isIsometric {
            return "Isometric hold — reduces pain and maintains neuromuscular activation around your \(area) without joint movement."
        }

        if exercise.isRehab || exercise.pattern == .rehab {
            if exerciseMuscles.contains(where: { injuredMuscles.contains($0) }) {
                return "Rehab exercise targeting your \(area) — controlled loading to promote tissue healing."
            }
            return "Corrective movement to support recovery and maintain movement quality."
        }

        if exercise.pattern == .mobility {
            return "Mobility work to maintain joint range of motion and prevent stiffness around your \(area)."
        }

        if exercise.isPrehab {
            if exerciseMuscles.contains(where: { injuredMuscles.contains($0) }) {
                return "Activation exercise for muscles around your \(area) — light neuromuscular priming."
            }
            return "Prehab movement to strengthen stabilizers and prevent compensation patterns."
        }

        // Light strengthening
        if exerciseMuscles.isDisjoint(with: injuredMuscles) {
            return "Light strengthening away from your \(area) to maintain overall fitness during recovery."
        }
        return "Low-load exercise with controlled range of motion for safe progressive loading."
    }

    private func severityRank(_ severity: Severity) -> Int {
        switch severity {
        case .mild: 1
        case .moderate: 2
        case .severe: 3
        }
    }

    // MARK: - Rehab + Strength Hybrid

    /// Generates a hybrid workout: evidence-based rehab exercises for the
    /// injured area, followed by strength training for uninjured muscles.
    ///
    /// Structure:
    /// 1. 2-3 PT-protocol rehab exercises targeting the injury site
    /// 2. 3-4 strength exercises avoiding contraindicated muscle groups
    private func generateRehabStrengthWorkout(
        from exercises: [Exercise],
        injuries: [Injury],
        substitutions: [UUID: Substitution],
        injuryTolerance: InjuryTolerance
    ) -> [WorkoutItem] {
        let injuredMuscles = Set(injuries.flatMap(\.affectedMuscleGroups))
        let contraindicatedMuscles = clinicallyContraindicatedMuscles(for: injuries)
        var usedIDs: Set<UUID> = []
        var rehabItems: [WorkoutItem] = []
        var strengthItems: [WorkoutItem] = []

        // Phase 1: PT-protocol rehab exercises for the injury
        let ptExercises = Self.ptProtocolExercises(for: injuries)
        let rehabPool = (ptExercises + exercises).filter { ex in
            (ex.isRehab || ex.isPrehab || ex.isIsometric || ex.pattern == .rehab || ex.pattern == .mobility)
            && ex.allMuscleGroups.contains(where: { injuredMuscles.contains($0) })
        }

        for ex in rehabPool.prefix(3) {
            guard usedIDs.insert(ex.id).inserted else { continue }
            let rx = prescribeRehab(exercise: ex, injuries: injuries)
            rehabItems.append(WorkoutItem(
                id: UUID(),
                exercise: ex,
                sets: rx.sets,
                reps: rx.reps,
                reason: rehabReason(for: ex, injuries: injuries)
            ))
        }

        // Phase 2: Strength exercises for uninjured areas
        let strengthPool = exercises.filter { ex in
            !usedIDs.contains(ex.id)
            && !ex.isRehab && !ex.isPrehab
            && ex.pattern != .rehab && ex.pattern != .mobility
            && Set(ex.primaryMuscleGroups + ex.secondaryMuscleGroups)
                .isDisjoint(with: contraindicatedMuscles)
            && !Self.isExerciseTraitUnsafe(ex, for: injuries)
        }

        let poolNames = Set(strengthPool.map { $0.name.lowercased() })
        let safeSupplemental = Self.supplementalExercises.filter { ex in
            let muscles = Set(ex.primaryMuscleGroups + ex.secondaryMuscleGroups)
            return muscles.isDisjoint(with: contraindicatedMuscles)
                && !Self.isExerciseTraitUnsafe(ex, for: injuries)
                && !poolNames.contains(ex.name.lowercased())
        }
        let fullStrengthPool = strengthPool + safeSupplemental

        let strengthSelected = selectBalanced(
            from: fullStrengthPool,
            targetCount: max(3, 6 - rehabItems.count),
            injuries: injuries,
            injuryTolerance: injuryTolerance
        )

        let strengthConfig = programConfig(for: .strength)
        for ex in strengthSelected {
            guard usedIDs.insert(ex.id).inserted else { continue }
            let rx = prescribe(exercise: ex, config: strengthConfig)
            let sub = substitutions[ex.id]
            strengthItems.append(WorkoutItem(
                id: UUID(),
                exercise: ex,
                sets: rx.sets,
                reps: rx.reps,
                reason: reason(for: ex, goal: .rehabStrength, injuries: injuries,
                              workout: strengthSelected, substitution: sub),
                isSubstitution: sub != nil,
                modificationReason: sub?.reason
            ))
        }

        return rehabItems + strengthItems
    }

    // MARK: - PT Protocol Exercises

    /// Returns evidence-based PT exercises specific to the injured body parts.
    ///
    /// Protocols sourced from:
    /// - JOSPT Clinical Practice Guidelines
    /// - Alfredson eccentric loading protocol (Achilles/patellar tendon)
    /// - McGill Big 3 (spine stabilization)
    /// - Wilk et al. (shoulder rehabilitation progressions)
    /// - Logerstedt et al. (knee rehabilitation after ACL)
    static func ptProtocolExercises(for injuries: [Injury]) -> [Exercise] {
        var exercises: [Exercise] = []
        let bodyParts = Set(injuries.map(\.bodyPart))

        if bodyParts.contains(.kneeLeft) || bodyParts.contains(.kneeRight) {
            exercises += kneeRehabProtocol
        }
        if bodyParts.contains(.shoulderLeft) || bodyParts.contains(.shoulderRight) {
            exercises += shoulderRehabProtocol
        }
        if bodyParts.contains(.lowerBack) {
            exercises += spineRehabProtocol
        }
        if bodyParts.contains(.hipLeft) || bodyParts.contains(.hipRight) {
            exercises += hipRehabProtocol
        }
        if bodyParts.contains(.ankleFootLeft) || bodyParts.contains(.ankleFootRight) {
            exercises += ankleRehabProtocol
        }
        if bodyParts.contains(.elbowLeft) || bodyParts.contains(.elbowRight) {
            exercises += elbowRehabProtocol
        }

        return exercises
    }

    // Knee — Logerstedt et al., JOSPT 2012; Rio et al., Br J Sports Med 2015
    private static let kneeRehabProtocol: [Exercise] = [
        Exercise(name: "Terminal Knee Extension", movementPattern: "rehab",
                 primaryMuscles: ["Quadriceps", "VMO (Quadriceps)"],
                 equipment: ["Resistance Band"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Wall Sit Isometric Hold", movementPattern: "squat",
                 movementTags: ["isometric"],
                 primaryMuscles: ["Quadriceps"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Eccentric Step-Down", movementPattern: "rehab",
                 primaryMuscles: ["Quadriceps", "Glutes"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
    ]

    // Shoulder — Wilk et al., JOSPT 2009; Cools et al., BJSM 2007
    private static let shoulderRehabProtocol: [Exercise] = [
        Exercise(name: "Pendulum Exercise", movementPattern: "rehab",
                 primaryMuscles: ["Shoulders", "Rotator Cuff"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Banded External Rotation", movementPattern: "rehab",
                 primaryMuscles: ["Rotator Cuff"],
                 equipment: ["Resistance Band"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Scapular Wall Slide", movementPattern: "rehab",
                 primaryMuscles: ["Trapezius", "Serratus Anterior"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
    ]

    // Spine — McGill (2010); Hides et al., Spine 2001
    private static let spineRehabProtocol: [Exercise] = [
        Exercise(name: "McGill Curl-Up", movementPattern: "core",
                 movementTags: ["isometric"],
                 primaryMuscles: ["Core", "Rectus Abdominis"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Bird Dog", movementPattern: "core",
                 movementTags: ["isolation"],
                 primaryMuscles: ["Core", "Lower Back"], secondaryMuscles: ["Glutes"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Side Plank", movementPattern: "core",
                 movementTags: ["isometric"],
                 primaryMuscles: ["Obliques", "Core"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
    ]

    // Hip — Reiman et al., IJSPT 2012; Distefano et al., JOSPT 2009
    private static let hipRehabProtocol: [Exercise] = [
        Exercise(name: "Clamshell", movementPattern: "rehab",
                 primaryMuscles: ["Glute Medius", "Hip Abductors"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Supine Hip Bridge", movementPattern: "hinge",
                 movementTags: ["isolation"],
                 primaryMuscles: ["Glutes"], secondaryMuscles: ["Core"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Lateral Band Walk", movementPattern: "rehab",
                 primaryMuscles: ["Glute Medius", "Hip Abductors"],
                 equipment: ["Resistance Band"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
    ]

    // Ankle — Martin et al., JOSPT 2013
    private static let ankleRehabProtocol: [Exercise] = [
        Exercise(name: "Towel Scrunches", movementPattern: "rehab",
                 primaryMuscles: ["Tibialis Anterior"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Single-Leg Balance", movementPattern: "rehab",
                 primaryMuscles: ["Calves", "Tibialis Anterior"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Eccentric Calf Lower", movementPattern: "rehab",
                 primaryMuscles: ["Gastrocnemius", "Soleus"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
    ]

    // Elbow — Coombes et al., BMJ 2013
    private static let elbowRehabProtocol: [Exercise] = [
        Exercise(name: "Wrist Flexor Eccentric Curl", movementPattern: "rehab",
                 primaryMuscles: ["Forearms"],
                 equipment: ["Dumbbell"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Wrist Extensor Eccentric Curl", movementPattern: "rehab",
                 primaryMuscles: ["Forearms"],
                 equipment: ["Dumbbell"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
        Exercise(name: "Supination/Pronation with Hammer", movementPattern: "rehab",
                 primaryMuscles: ["Forearms", "Biceps"],
                 equipment: ["Dumbbell"], difficulty: "Beginner",
                 impactLevel: "Low", spinalLoad: "Low", isRehab: true),
    ]

    // MARK: - Supplemental Science-Based Exercises

    /// Curated exercises from exercise science literature that supplement
    /// the database pool. Merged during workout generation when injuries
    /// reduce the available exercise count.
    ///
    /// Sources:
    /// - Schoenfeld et al. (2010, 2014) — EMG activation studies
    /// - Contreras et al. (2015) — Hip thrust glute activation
    /// - McGill (2010) — Core stability "Big 3"
    /// - NSCA Exercise Technique Manual, 4th ed.
    static let supplementalExercises: [Exercise] = [
        // Upper Push
        Exercise(name: "Dumbbell Incline Press", movementPattern: "push", movementTags: ["compound"],
                 primaryMuscles: ["Pectorals", "Anterior Deltoid"], secondaryMuscles: ["Triceps"],
                 equipment: ["Dumbbell", "Bench"], difficulty: "Intermediate", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Cable Chest Fly", movementPattern: "push", movementTags: ["isolation"],
                 primaryMuscles: ["Pectorals"], secondaryMuscles: ["Anterior Deltoid"],
                 equipment: ["Cable Machine"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Dumbbell Lateral Raise", movementPattern: "push", movementTags: ["isolation"],
                 primaryMuscles: ["Lateral Deltoid"], secondaryMuscles: ["Trapezius"],
                 equipment: ["Dumbbell"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Cable Tricep Pushdown", movementPattern: "push", movementTags: ["isolation"],
                 primaryMuscles: ["Triceps"], equipment: ["Cable Machine"],
                 difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),

        // Upper Pull
        Exercise(name: "Seated Cable Row", movementPattern: "pull", movementTags: ["compound"],
                 primaryMuscles: ["Latissimus Dorsi", "Rhomboids"], secondaryMuscles: ["Biceps", "Trapezius"],
                 equipment: ["Cable Machine"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Face Pull", movementPattern: "pull", movementTags: ["isolation"],
                 primaryMuscles: ["Posterior Deltoid", "Rotator Cuff"], secondaryMuscles: ["Trapezius", "Rhomboids"],
                 equipment: ["Cable Machine"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Dumbbell Hammer Curl", movementPattern: "pull", movementTags: ["isolation"],
                 primaryMuscles: ["Biceps", "Brachialis"], secondaryMuscles: ["Forearms"],
                 equipment: ["Dumbbell"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),

        // Lower Body — Hinge
        Exercise(name: "Cable Pull-Through", movementPattern: "hinge", movementTags: ["compound"],
                 primaryMuscles: ["Glutes", "Hamstrings"], secondaryMuscles: ["Lower Back"],
                 equipment: ["Cable Machine"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Barbell Hip Thrust", movementPattern: "hinge", movementTags: ["compound"],
                 primaryMuscles: ["Glutes"], secondaryMuscles: ["Hamstrings", "Core"],
                 equipment: ["Barbell", "Bench"], difficulty: "Intermediate", impactLevel: "Low", spinalLoad: "Low"),

        // Lower Body — Squat / Machine
        Exercise(name: "Leg Press", movementPattern: "squat", movementTags: ["compound", "machine"],
                 primaryMuscles: ["Quadriceps", "Glutes"], secondaryMuscles: ["Hamstrings"],
                 equipment: ["Machine"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Machine Leg Curl", movementPattern: "hinge", movementTags: ["isolation", "machine"],
                 primaryMuscles: ["Hamstrings"], secondaryMuscles: ["Calves"],
                 equipment: ["Machine"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Seated Calf Raise", movementPattern: "squat", movementTags: ["isolation"],
                 primaryMuscles: ["Calves"], equipment: ["Machine"],
                 difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),

        // Core — McGill Big 3 + Anti-rotation
        Exercise(name: "Dead Bug", movementPattern: "core", movementTags: ["isolation"],
                 primaryMuscles: ["Core"], secondaryMuscles: ["Hip Flexors"],
                 equipment: ["Bodyweight"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Pallof Press", movementPattern: "core", movementTags: ["isolation"],
                 primaryMuscles: ["Core", "Obliques"], equipment: ["Cable Machine"],
                 difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
        Exercise(name: "Bird Dog", movementPattern: "core", movementTags: ["isolation"],
                 primaryMuscles: ["Core", "Lower Back"], secondaryMuscles: ["Glutes"],
                 equipment: ["Bodyweight"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low"),
    ]

    // MARK: - Clinical Contraindication Mapping

    /// Aggregates all clinically contraindicated muscle groups across
    /// every active injury. Uses Supabase-backed mapping when available,
    /// falling back to the built-in mapping per body part.
    func clinicallyContraindicatedMuscles(for injuries: [Injury]) -> Set<MuscleGroup> {
        var muscles: Set<MuscleGroup> = []
        for injury in injuries {
            if let remote = clinicalMapping[injury.bodyPart], !remote.isEmpty {
                muscles.formUnion(remote)
            } else {
                muscles.formUnion(Self.clinicalContraindications(for: injury.bodyPart))
            }
        }
        return muscles
    }

    /// Returns the full set of muscle groups that are clinically unsafe
    /// to load when the given body part is injured.
    ///
    /// Based on functional anatomy — includes muscles that cross the
    /// injured joint or share a kinetic chain, not just local muscles.
    ///
    /// References:
    /// - Neumann (2017) Kinesiology of the Musculoskeletal System, 3rd ed.
    /// - Magee (2014) Orthopedic Physical Assessment, 6th ed.
    /// - Houglum & Bertoti (2012) Brunnstrom's Clinical Kinesiology
    static func clinicalContraindications(for bodyPart: BodyPart) -> Set<MuscleGroup> {
        switch bodyPart {
        case .cervicalSpineLeft, .cervicalSpineRight:
            return [.neck, .traps]

        case .shoulderLeft, .shoulderRight:
            // Pec major & lats insert on humerus; traps control scapula.
            // Biceps/triceps long heads cross the shoulder but strict
            // isolation arm work is generally safe per PT practice —
            // compound overhead/pressing caught by trait check.
            return [.shoulders, .rotatorCuff, .chest, .lats, .traps]

        case .chest:
            return [.chest, .shoulders]

        case .coreAbs:
            return [.core, .obliques]

        case .upperBack:
            return [.upperBack, .lats, .rhomboids, .traps]

        case .lowerBack:
            // Psoas originates L1-L5; core excluded because
            // McGill stabilization exercises are therapeutic.
            return [.lowerBack, .hipFlexors]

        case .upperArmLeft, .upperArmRight:
            return [.biceps, .triceps]

        case .elbowLeft, .elbowRight:
            // All three muscle groups cross the elbow joint.
            return [.biceps, .triceps, .forearms]

        case .forearmLeft, .forearmRight:
            return [.forearms]

        case .wristHandLeft, .wristHandRight:
            return [.forearms]

        case .hipLeft, .hipRight:
            // All muscles crossing the hip: glutes, hip flexors,
            // adductors, abductors, plus rectus femoris (quad)
            // and hamstrings which both cross the hip joint.
            return [.glutes, .hipFlexors, .adductors, .abductors,
                    .quadriceps, .hamstrings]

        case .upperLegLeft, .upperLegRight:
            return [.quadriceps, .hamstrings, .adductors]

        case .kneeLeft, .kneeRight:
            // Gastrocnemius crosses the knee; gracilis (adductor)
            // crosses the knee; rectus femoris and sartorius
            // (hip flexor) cross the knee from above.
            return [.quadriceps, .hamstrings, .calves,
                    .hipFlexors, .adductors]

        case .lowerLegLeft, .lowerLegRight:
            return [.calves, .tibialis]

        case .ankleFootLeft, .ankleFootRight:
            return [.calves, .tibialis]
        }
    }

    /// Returns true if the exercise's traits make it unsafe given the
    /// injury set, independent of which muscles it targets.
    ///
    /// Checks:
    /// - Explosive/plyometric movements — universally unsafe with injury
    /// - High spinal load — unsafe for back, neck, and hip injuries
    /// - High impact — unsafe for lower-body injuries
    static func isExerciseTraitUnsafe(_ exercise: Exercise, for injuries: [Injury]) -> Bool {
        let tags = Set(exercise.movementTags.map { $0.lowercased() })

        let explosiveTags: Set<String> = [
            "plyometric", "explosive", "ballistic", "power", "jumping"
        ]
        if !tags.isDisjoint(with: explosiveTags) { return true }

        let bodyParts = Set(injuries.map(\.bodyPart))

        let spinalSensitive: Set<BodyPart> = [
            .lowerBack, .upperBack, .cervicalSpineLeft, .cervicalSpineRight, .hipLeft, .hipRight
        ]
        if exercise.spinalLoad.lowercased() == "high"
            && !bodyParts.isDisjoint(with: spinalSensitive) {
            return true
        }

        let impactSensitive: Set<BodyPart> = [
            .kneeLeft, .kneeRight,
            .ankleFootLeft, .ankleFootRight,
            .hipLeft, .hipRight,
            .lowerLegLeft, .lowerLegRight,
            .upperLegLeft, .upperLegRight
        ]
        if exercise.impactLevel.lowercased() == "high"
            && !bodyParts.isDisjoint(with: impactSensitive) {
            return true
        }

        return false
    }

    // MARK: - Legacy (no goal)

    /// Generates a general-purpose workout without a specific training goal.
    func generateWorkout(from exercises: [Exercise], injuries: [Injury] = []) -> [WorkoutItem] {
        generateWorkout(from: exercises, goal: .hypertrophy, injuries: injuries)
    }

    /// Generates a workout from a FilterResult, propagating substitution metadata.
    func generateWorkout(
        from filterResult: FilterResult,
        goal: TrainingGoal,
        injuries: [Injury] = [],
        injuryTolerance: InjuryTolerance = .none
    ) -> [WorkoutItem] {
        generateWorkout(
            from: filterResult.exercises,
            goal: goal,
            injuries: injuries,
            substitutions: filterResult.substitutions,
            injuryTolerance: injuryTolerance
        )
    }

    // MARK: - Balanced Selection

    /// Selects exercises ensuring push/pull balance, pattern diversity,
    /// and injury-aware biasing.
    ///
    /// Rules:
    /// 1. Guarantee at least 1 push and 1 pull movement.
    /// 2. No more than 2 exercises with the same movement pattern.
    /// 3. When injuries exist, prefer exercises that don't target injured muscles.
    /// 4. Final count stays within 4–6.
    private func selectBalanced(
        from pool: [Exercise],
        targetCount: Int,
        injuries: [Injury],
        injuryTolerance: InjuryTolerance = .none
    ) -> [Exercise] {
        let count = max(4, min(targetCount, 7))
        let injuredMuscles = clinicallyContraindicatedMuscles(for: injuries)
        let hasInjuries = !injuredMuscles.isEmpty

        var selected: [Exercise] = []
        var patternCounts: [MovementPattern: Int] = [:]
        var usedIDs: Set<UUID> = []
        var compoundCount = 0
        let maxCompounds = 4

        // Helper: whether the exercise can still be added
        func canAdd(_ exercise: Exercise) -> Bool {
            guard !usedIDs.contains(exercise.id) else { return false }
            let p = exercise.pattern
            guard (patternCounts[p, default: 0]) < 2 else { return false }
            // Enforce compound cap — once at max, only non-compounds allowed
            let profile = MovementProfiles.profile(for: exercise.pattern)
            if profile.isCompound && compoundCount >= maxCompounds { return false }
            return true
        }

        // Helper: add an exercise to the selection
        func add(_ exercise: Exercise) {
            selected.append(exercise)
            usedIDs.insert(exercise.id)
            patternCounts[exercise.pattern, default: 0] += 1
            if MovementProfiles.profile(for: exercise.pattern).isCompound {
                compoundCount += 1
            }
        }

        // Step 1: Guarantee at least 1 push
        if let push = pool.first(where: { $0.pattern == .push && canAdd($0) }) {
            add(push)
        }

        // Step 2: Guarantee at least 1 pull
        if let pull = pool.first(where: { $0.pattern == .pull && canAdd($0) }) {
            add(pull)
        }

        // Step 3: Fill remaining slots from the pool
        // When injuries exist, use a stable sort so exercises with no injured-muscle
        // overlap come first, while preserving the safety-score order from the filter
        // as a tiebreaker (the input pool is already sorted by safety score).
        let remaining = pool.filter { canAdd($0) }
        let candidates: [Exercise]
        if hasInjuries {
            candidates = remaining.enumerated().sorted { a, b in
                let aOverlap = Set(a.element.primaryMuscleGroups).intersection(injuredMuscles).count
                let bOverlap = Set(b.element.primaryMuscleGroups).intersection(injuredMuscles).count
                if aOverlap != bOverlap { return aOverlap < bOverlap }
                // Use pre-filter score as secondary sort when available
                if injuryTolerance.hasInjuries {
                    let aScore = injuryTolerance.preFilterScore(for: a.element)
                    let bScore = injuryTolerance.preFilterScore(for: b.element)
                    if aScore != bScore { return aScore > bScore }
                }
                return a.offset < b.offset  // preserve safety-score order as tiebreaker
            }.map(\.element)
        } else {
            candidates = remaining
        }

        for exercise in candidates {
            guard selected.count < count else { break }
            guard canAdd(exercise) else { continue }
            add(exercise)
        }

        // Reorder to avoid back-to-back high jointLoad (≥3) exercises
        return spreadHighLoad(selected)
    }

    /// Reorders exercises so no two consecutive entries both have jointLoad ≥ 3.
    /// Uses a simple single-pass swap when a collision is found.
    private func spreadHighLoad(_ exercises: [Exercise]) -> [Exercise] {
        guard exercises.count > 2 else { return exercises }
        var result = exercises

        for i in 1..<result.count {
            let prevLoad = MovementProfiles.profile(for: result[i - 1].pattern).jointLoad
            let currLoad = MovementProfiles.profile(for: result[i].pattern).jointLoad

            if prevLoad >= 3 && currLoad >= 3 {
                // Find the nearest later exercise with low jointLoad to swap in
                if let swapIndex = (i + 1..<result.count).first(where: {
                    MovementProfiles.profile(for: result[$0].pattern).jointLoad < 3
                }) {
                    result.swapAt(i, swapIndex)
                }
            }
        }

        return result
    }

    // MARK: - Programming Config

    private struct ProgramConfig {
        let exerciseCount: Int
        let preferenceFilter: (Exercise) -> Bool
        let compoundSets: Int
        let compoundReps: String
        let isolationSets: Int
        let isolationReps: String
    }

    private func programConfig(for goal: TrainingGoal) -> ProgramConfig {
        switch goal {
        case .rehab:
            return ProgramConfig(
                exerciseCount: 5,
                preferenceFilter: { $0.isRehab || $0.isPrehab || $0.pattern == .mobility || $0.isIsometric },
                compoundSets: 2,
                compoundReps: "10-15",
                isolationSets: 3,
                isolationReps: "12-15"
            )

        case .strength:
            return ProgramConfig(
                exerciseCount: 7,
                preferenceFilter: { $0.isCompound },
                compoundSets: 4,
                compoundReps: "5-8",
                isolationSets: 3,
                isolationReps: "6-8"
            )

        case .hypertrophy:
            return ProgramConfig(
                exerciseCount: 7,
                preferenceFilter: { $0.isCompound || $0.isIsolation },
                compoundSets: 4,
                compoundReps: "8-12",
                isolationSets: 3,
                isolationReps: "10-12"
            )

        case .conditioning:
            return ProgramConfig(
                exerciseCount: 7,
                preferenceFilter: { !$0.isIsometric && !$0.isRehab },
                compoundSets: 3,
                compoundReps: "12-20",
                isolationSets: 3,
                isolationReps: "15-20"
            )

        case .rehabStrength:
            return ProgramConfig(
                exerciseCount: 7,
                preferenceFilter: { $0.isCompound || $0.isRehab || $0.isPrehab },
                compoundSets: 3,
                compoundReps: "8-12",
                isolationSets: 3,
                isolationReps: "10-15"
            )
        }
    }

    // MARK: - Prescription

    private struct Prescription {
        let sets: Int
        let reps: String
    }

    private func prescribe(exercise: Exercise, config: ProgramConfig) -> Prescription {
        // Rehab exercises and mobility work get time-based reps
        if exercise.isRehab || exercise.isPrehab || exercise.pattern == .mobility {
            return Prescription(sets: config.compoundSets, reps: "30 sec hold")
        }

        // Isometric exercises get time-based reps
        if exercise.isIsometric {
            return Prescription(sets: config.compoundSets, reps: "20-30 sec")
        }

        // Compound vs isolation prescription
        if exercise.isCompound {
            return Prescription(sets: config.compoundSets, reps: config.compoundReps)
        } else {
            return Prescription(sets: config.isolationSets, reps: config.isolationReps)
        }
    }

    // MARK: - Reason Generation

    private func reason(
        for exercise: Exercise,
        goal: TrainingGoal,
        injuries: [Injury],
        workout: [Exercise],
        substitution: Substitution? = nil
    ) -> String {
        let pattern = exercise.pattern.displayName.lowercased()
        let profile = MovementProfiles.profile(for: exercise.pattern)
        let injuredParts = injuries.map { $0.bodyPart.displayName.lowercased() }
        let injuredArea = injuredParts.first ?? "area"

        // --- Substitution reason (highest priority) ---

        if let sub = substitution {
            return "Replaces \(sub.originalExerciseName) — \(sub.reason)"
        }

        // --- Injury protection reasons ---

        if (exercise.isRehab || exercise.isPrehab) && !injuries.isEmpty {
            return "Safe corrective movement that protects your injured \(injuredArea)."
        }

        if exercise.isIsometric && !injuries.isEmpty {
            return "Static hold that minimizes load on your injured \(injuredArea)."
        }

        if exercise.pattern == .mobility && !injuries.isEmpty {
            return "Gentle mobility work to maintain range around your \(injuredArea)."
        }

        if !injuries.isEmpty {
            let injuredMuscles = Set(injuries.flatMap(\.affectedMuscleGroups))
            let exerciseMuscles = Set(exercise.primaryMuscleGroups)
            let overlap = exerciseMuscles.intersection(injuredMuscles)

            if overlap.isEmpty {
                return "\(pattern.capitalized) that works away from your injured \(injuredArea)."
            } else {
                return "Minimizes load on your injured \(injuredArea) while still training \(pattern)."
            }
        }

        // --- Movement balance reasons ---

        let workoutPatterns = Set(workout.map(\.pattern))
        if exercise.pattern == .pull && workoutPatterns.contains(.push) {
            return "Balances pushing with pulling for shoulder health."
        }
        if exercise.pattern == .push && workoutPatterns.contains(.pull) {
            return "Balances pulling with pressing for upper-body symmetry."
        }

        // --- Fatigue management reasons ---

        if !profile.isCompound && profile.jointLoad < 3 {
            let compoundsInWorkout = workout.filter {
                MovementProfiles.profile(for: $0.pattern).isCompound
            }.count
            if compoundsInWorkout >= 2 {
                return "Lower-load \(pattern) to avoid overfatigue late in the session."
            }
        }

        // --- Goal-based reasons (default) ---

        switch goal {
        case .strength:
            if exercise.isCompound {
                return "Compound \(pattern) for building maximal strength."
            }
            return "Accessory \(pattern) to support your strength work."

        case .hypertrophy:
            if exercise.isCompound {
                return "Compound \(pattern) for mechanical tension and muscle growth."
            }
            return "Isolation \(pattern) targeting muscle hypertrophy."

        case .rehab:
            return "Controlled \(pattern) movement for tissue recovery."

        case .conditioning:
            return "High-rep \(pattern) to build endurance and elevate heart rate."

        case .rehabStrength:
            if exercise.isRehab || exercise.isPrehab || exercise.isIsometric {
                return "Rehab \(pattern) to support injury recovery alongside your strength work."
            }
            if exercise.isCompound {
                return "Compound \(pattern) for building strength in uninjured areas."
            }
            return "Accessory \(pattern) to maintain overall strength during recovery."
        }
    }
}
