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

    /// Recommended working weight (lbs) carried from the program prescription.
    var prescribedWeightLbs: Double? = nil

    /// What the set tracker starts on when no recommendation is shown: the
    /// last weight the person logged for this exercise. Saves retyping it,
    /// and is not labelled as a recommendation.
    var lastLoggedWeightLbs: Double? = nil
}

/// Focus area of a generated workout. Caller passes this so the generator
/// can avoid injecting unrelated patterns (no push exercises in a "Lower
/// Body" session) and can filter the supplemental pool to match.
enum SplitFocus {
    case general
    case upperBody
    case lowerBody
    case push
    case pull
    case rehab
    case mobility
    /// Hybrid: rehab Block A followed by full-body strength that is filtered
    /// through injury tolerance. Used for "Rehab + Full Body" days in the
    /// rehabStrength program goal where the user wants both therapeutic and
    /// compound work in the same session.
    case rehabFullBody

    /// True if push patterns belong in this split.
    var allowsPush: Bool {
        switch self {
        case .general, .upperBody, .push, .rehabFullBody: true
        case .lowerBody, .pull, .rehab, .mobility:        false
        }
    }
    /// True if pull patterns belong in this split.
    var allowsPull: Bool {
        switch self {
        case .general, .upperBody, .pull, .rehabFullBody: true
        case .lowerBody, .push, .rehab, .mobility:        false
        }
    }
    /// True if leg patterns (squat/hinge/lunge) belong in this split.
    var allowsLegs: Bool {
        switch self {
        case .general, .lowerBody, .rehabFullBody:         true
        case .upperBody, .push, .pull, .rehab, .mobility:  false
        }
    }

    /// Derives the split focus from a workout name. Falls back to .general.
    static func fromWorkoutName(_ name: String) -> SplitFocus {
        let n = name.lowercased()
        if n.contains("rehab + full") || n.contains("rehab + strength") { return .rehabFullBody }
        if n.contains("upper") { return .upperBody }
        if n.contains("lower") || n.contains("leg") { return .lowerBody }
        if n.contains("push") { return .push }
        if n.contains("pull") { return .pull }
        if n.contains("rehab") { return .rehab }
        if n.contains("mobility") || n.contains("recovery") { return .mobility }
        return .general
    }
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
        injuryTolerance: InjuryTolerance = .none,
        splitFocus: SplitFocus = .general,
        excludedExerciseIDs: Set<UUID> = []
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
        // injured or kinetically-linked muscle groups. Checks:
        //   1. Biomechanical cap hard-block (cervical/lumbar/axial/etc.) —
        //      catches indirect loading patterns (overhead press loads neck
        //      even though .neck isn't a listed muscle).
        //   2. Primary/secondary muscle overlap with contraindicated muscles.
        //   3. Exercise trait check (high impact, high spinal load, explosive).
        // First-pass exclusion: strip exercises the caller has already
        // used elsewhere in the week. Applied BEFORE pool building so
        // both the user pool and the static supplemental list are filtered.
        var safePool = exercises.filter { !excludedExerciseIDs.contains($0.id) }
        if !injuries.isEmpty {
            let contraindicatedMuscles = clinicallyContraindicatedMuscles(for: injuries)
            let isInjurySafe: (Exercise) -> Bool = { exercise in
                let exerciseMuscles = Set(exercise.primaryMuscleGroups + exercise.secondaryMuscleGroups)
                return !injuryTolerance.isHardBlocked(for: exercise)
                    && exerciseMuscles.isDisjoint(with: contraindicatedMuscles)
                    && !Self.isExerciseTraitUnsafe(exercise, for: injuries)
            }
            safePool = safePool.filter(isInjurySafe)

            // Last-resort relaxation: when the week's used-exercise exclusion
            // plus the injury filter empty the pool, allow repeats from earlier
            // in the week. The injury filter itself is never relaxed: a short
            // day beats a contraindicated lift.
            if safePool.isEmpty { safePool = exercises.filter(isInjurySafe) }
        }

        // Hard filter: in body-part-specific splits, drop any exercise
        // whose pattern doesn't belong (e.g. push in Lower Body).
        //
        // When the filter empties the pool (e.g. user's injury hard-blocked
        // every leg exercise), fall back to recovery exercises that STILL
        // target the right region — so a Lower Body day with knee injury
        // gets knee rehab, not shoulder rehab.
        if splitFocus != .general {
            let onSplit = safePool.filter { Self.matchesSplitFocus($0, focus: splitFocus) }
            if !onSplit.isEmpty {
                safePool = onSplit
            } else {
                safePool = safePool.filter { ex in
                    let isRecovery = ex.isRehab || ex.isPrehab
                        || ex.pattern == .rehab || ex.pattern == .mobility
                    guard isRecovery else { return false }
                    // Region-aware recovery fallback
                    switch splitFocus {
                    case .lowerBody, .pull:
                        let primary = ex.primaryMuscleGroups
                        return primary.contains { $0.isLowerBody }
                            || splitFocus == .pull
                    case .upperBody, .push:
                        let primary = ex.primaryMuscleGroups
                        return primary.contains { $0.isUpperBody }
                    default:
                        return true
                    }
                }
                // Last-resort: if region-aware recovery is also empty, allow ANY
                // recovery exercise so the user isn't left with a blank workout.
                if safePool.isEmpty {
                    safePool = exercises.filter {
                        $0.isRehab || $0.isPrehab
                        || $0.pattern == .rehab || $0.pattern == .mobility
                    }
                }
            }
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
            goal: goal,
            injuries: injuries,
            injuryTolerance: injuryTolerance,
            splitFocus: splitFocus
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

    // MARK: - Slot prescriptions (used by ProgramPlanner)

    /// Sets and reps for an exercise filling a slot of the given role.
    /// Therapeutic and isometric rows keep the catalog's own dose.
    func slotPrescription(
        for exercise: Exercise,
        role: SlotRole,
        goal: TrainingGoal,
        experienceLevel: ExperienceLevel
    ) -> (sets: Int, reps: String) {
        if exercise.isTherapeutic || exercise.isIsometric,
           let rx = Self.catalogPrescription(for: exercise) {
            return (rx.sets, rx.reps)
        }
        if exercise.isCarry {
            return (3, "45 sec")
        }
        let config = programConfig(for: goal, experienceLevel: experienceLevel)
        switch role {
        case .primary:
            return (config.compoundSets, config.compoundReps)
        case .secondary:
            // The second compound in a family builds the muscle behind the
            // main lift rather than peaking it: in a strength block it sits
            // at 6–8 while the primary works at 3–6.
            if goal == .strength && experienceLevel != .beginner {
                return (config.compoundSets, "6-8")
            }
            return (config.compoundSets, config.compoundReps)
        case .accessory:
            return (config.isolationSets, config.isolationReps)
        }
    }

    /// The therapeutic opener of a hybrid day: PT-protocol rehab, prehab,
    /// isometric and mobility work for the injuries, in that priority.
    func rehabBlock(from exercises: [Exercise], injuries: [Injury], limit: Int) -> [WorkoutItem] {
        Array(
            generateRehabWorkout(from: exercises, injuries: injuries, substitutions: [:])
                .filter { $0.exercise.isTherapeutic || $0.exercise.isIsometric }
                .prefix(limit)
        )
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

        // The catalog's own dose comes first: it was written for the exercise
        // ("5 × 45s", "15 reps, 3 s lower") rather than for its category.
        if let rx = Self.catalogPrescription(for: exercise, severeInjury: worstSeverity == .severe) {
            return rx
        }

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

        // Supabase is the only source — no hardcoded supplemental pool.
        // If the Supabase pool is short for this split, the AI augmenter
        // (Phase 2) tops it up before calling this method.
        let fullStrengthPool = strengthPool

        // Rehab + Strength days carry real strength volume: 4–7 lifts,
        // tier-ordered so compounds lead (see selectBalanced).
        let strengthSelected = selectBalanced(
            from: fullStrengthPool,
            targetCount: max(4, 7 - rehabItems.count),
            goal: .strength,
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

    /// True if this exercise belongs in the given split focus.
    ///
    /// **Critical**: rehab/prehab/mobility exercises must ALSO target the
    /// correct body region. Previously a blanket exemption let shoulder
    /// rehab (Rotator Cuff IR Iso, Scapular Wall Slide) leak into Lower
    /// Body sessions. Now every exercise has to pass on pattern OR muscle
    /// region, regardless of its rehab flag.
    ///
    /// `.general` accepts anything. `.rehab` / `.mobility` focuses accept
    /// any rehab-tagged exercise (those splits are recovery-only by design).
    static func matchesSplitFocus(_ exercise: Exercise, focus: SplitFocus) -> Bool {
        switch focus {
        case .general, .rehabFullBody:
            // `.rehabFullBody` is a hybrid: rehab Block A + full-body
            // strength filtered through injury tolerance. Accept any
            // exercise here — the injury filter upstream decides safety.
            return true
        case .upperBody:
            let upper: Set<MovementPattern> = [.push, .pull]
            if upper.contains(exercise.pattern) { return true }
            let primary = exercise.primaryMuscleGroups
            return !primary.isEmpty && primary.allSatisfy { $0.isUpperBody }
        case .lowerBody:
            let lower: Set<MovementPattern> = [.squat, .hinge, .lunge]
            if lower.contains(exercise.pattern) { return true }
            // Strict: all primary movers must be lower-body muscles —
            // catches upper-body rehab tagged exercises like Rotator Cuff IR.
            let primary = exercise.primaryMuscleGroups
            return !primary.isEmpty && primary.allSatisfy { $0.isLowerBody }
        case .push:
            if exercise.pattern == .push { return true }
            let pushSet: Set<MuscleGroup> = [.chest, .shoulders, .triceps]
            let primary = exercise.primaryMuscleGroups
            return !primary.isEmpty && primary.allSatisfy { pushSet.contains($0) }
        case .pull:
            if exercise.pattern == .pull { return true }
            let pullSet: Set<MuscleGroup> = [.lats, .upperBack, .rhomboids, .biceps]
            let primary = exercise.primaryMuscleGroups
            return !primary.isEmpty && primary.allSatisfy { pullSet.contains($0) }
        case .rehab, .mobility:
            // Recovery-focused splits — only allow recovery-tagged exercises.
            return exercise.isRehab || exercise.isPrehab
                || exercise.pattern == .rehab || exercise.pattern == .mobility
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
        injuryTolerance: InjuryTolerance = .none,
        splitFocus: SplitFocus = .general,
        excludedExerciseIDs: Set<UUID> = []
    ) -> [WorkoutItem] {
        generateWorkout(
            from: filterResult.exercises,
            goal: goal,
            injuries: injuries,
            substitutions: filterResult.substitutions,
            injuryTolerance: injuryTolerance,
            splitFocus: splitFocus,
            excludedExerciseIDs: excludedExerciseIDs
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
    /// Stable tier-first ordering for strength days. Within a tier the
    /// incoming order (safety score / shuffle) is preserved, so variety and
    /// injury ranking still apply — the tier only decides which *class* of
    /// exercise gets first claim on a slot. Tier-4 regressions (chair squat,
    /// wall sit…) are dropped entirely when the pool has enough real strength
    /// work, so they only appear as a last resort.
    static func tierOrdered(_ pool: [Exercise], strengthDay: Bool) -> [Exercise] {
        guard strengthDay else { return pool }
        let ranked = pool.enumerated()
            .sorted { a, b in
                let ta = a.element.effectiveStrengthTier, tb = b.element.effectiveStrengthTier
                return ta != tb ? ta < tb : a.offset < b.offset
            }
            .map(\.element)
        let real = ranked.filter { $0.effectiveStrengthTier <= 3 }
        return real.count >= 6 ? real : ranked
    }

    private func selectBalanced(
        from rawPool: [Exercise],
        targetCount: Int,
        goal: TrainingGoal,
        injuries: [Injury],
        injuryTolerance: InjuryTolerance = .none,
        splitFocus: SplitFocus = .general
    ) -> [Exercise] {
        // Raised cap from 7 to 12 so advanced/elite strength programs can
        // fill all 5 blocks (compound primary + unilateral compound +
        // isometric + isolation + prehab). Caller controls the actual
        // target via `targetCount`; this just lifts the ceiling.
        let count = max(4, min(targetCount, 12))

        // Tier 1 → 4 ordering on strength days (goal-driven, not just split):
        // the contraindication guard has already removed unsafe lifts, so the
        // heaviest *remaining* compounds lead the session.
        let strengthDay = goal != .rehab
            && splitFocus != .rehab && splitFocus != .mobility && splitFocus != .rehabFullBody
        let pool = Self.tierOrdered(rawPool, strengthDay: strengthDay)
        let injuredMuscles = clinicallyContraindicatedMuscles(for: injuries)
        let hasInjuries = !injuredMuscles.isEmpty

        var selected: [Exercise] = []
        var patternCounts: [MovementPattern: Int] = [:]
        var usedIDs: Set<UUID> = []
        var compoundCount = 0
        let maxCompounds = 5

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

        // Step 0: Reserve slots for isometric + unilateral exercises.
        // CAP combined iso+uni at 40% of the session — compound strength
        // must keep at least 60% of slots so the workout has substance.
        // For an 8-exercise session: max 1–2 iso + max 1–2 uni, leaving
        // 4–6 slots for compound strength.
        let phase = RehabPhaseEngine.worstPhase(across: injuries)
        let isoCount = IsometricSelector.isometricSlotCount(
            injuries: injuries, rehabPhase: phase,
            goal: goal,
            experienceLevel: .intermediate
        )
        let uniCount = UnilateralSelector.unilateralSlotCount(
            injuries: injuries,
            goal: goal,
            experienceLevel: .intermediate
        )

        // Each block capped at ~20% of session, total accessory work
        // stays under 40% so strength compounds remain the focus.
        let isoSlots = min(isoCount, max(1, count / 5))   // ~20%
        let uniSlots = min(uniCount, max(1, count / 5))   // ~20%

        // Acute phase is the exception — everything should be isometric/
        // mobility so we let isometrics fill the whole session.
        let finalIsoSlots = (phase == .acute && !injuries.isEmpty)
            ? max(isoCount, count) : isoSlots

        // Isometric block — target injury-adjacent muscles when relevant
        if finalIsoSlots > 0 {
            let targets = Set(injuries.flatMap(\.affectedMuscleGroups))
            let isometrics = IsometricSelector.selectIsometrics(
                from: pool, injuries: injuries,
                targetMuscles: targets,
                count: finalIsoSlots
            )
            for ex in isometrics where canAdd(ex) {
                add(ex)
            }
        }

        // Unilateral block — uninjured side leads per UnilateralSelector.
        // Bulgarian Split Squat / Single-Leg RDL count as compound for
        // lower-body sessions even though they're tagged unilateral.
        if uniSlots > 0 {
            let targets = Set(pool.flatMap(\.primaryMuscleGroups))
            let unis = UnilateralSelector.selectUnilaterals(
                from: pool, injuries: injuries,
                targetMuscles: targets,
                experienceLevel: .intermediate,
                count: uniSlots
            )
            for ex in unis where canAdd(ex) {
                add(ex)
            }
        }

        // Step 0.5: Guarantee compound primary lifts for strength splits.
        // Always secured BEFORE the generic fill so the session's backbone
        // is real strength movements, not accessories.
        // Full body (.general) and upper body need more compounds than single-
        // muscle splits — target 5 for full body, 4 for upper, 3 for push/pull.
        let isStrengthDay = splitFocus != .rehab && splitFocus != .mobility
        if isStrengthDay {
            let compoundTarget: Int
            switch splitFocus {
            case .general:              compoundTarget = 5
            case .upperBody:            compoundTarget = 4
            default:                    compoundTarget = 3
            }
            let compoundCandidates = pool.filter { ex in
                MovementProfiles.profile(for: ex.pattern).isCompound
                && !ex.isRehab && !ex.isPrehab
                && (splitFocus == .general || Self.matchesSplitFocus(ex, focus: splitFocus))
            }
            var compoundsAdded = 0
            for ex in compoundCandidates where canAdd(ex) {
                if compoundsAdded >= compoundTarget { break }
                add(ex)
                compoundsAdded += 1
            }
        }

        // Step 1: Guarantee at least 1 push — only when split allows it.
        // Lower-Body / Pull / Rehab / Mobility sessions skip this so the
        // selector doesn't sneak a bench press into leg day.
        if splitFocus.allowsPush,
           let push = pool.first(where: { $0.pattern == .push && canAdd($0) }) {
            add(push)
        }

        // Step 2: Guarantee at least 1 pull — same split-aware gating.
        if splitFocus.allowsPull,
           let pull = pool.first(where: { $0.pattern == .pull && canAdd($0) }) {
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

    /// Returns the target exercise count for a given goal + experience tier.
    /// Used by ProgramBuilderViewModel when building the AI context.
    func exerciseCount(for goal: TrainingGoal, experienceLevel: ExperienceLevel) -> Int {
        programConfig(for: goal, experienceLevel: experienceLevel).exerciseCount
    }

    /// Applies experience-tier constraints on top of the goal config.
    /// Beginner: hard-cap exercise count, restrict to stable/low-load
    ///   machines/bodyweight. Linear progression.
    /// Intermediate: balanced count + all equipment.
    /// Advanced/Elite: full pool, more compound work.
    private func programConfig(
        for goal: TrainingGoal,
        experienceLevel: ExperienceLevel
    ) -> ProgramConfig {
        let base = programConfig(for: goal)

        // Per-tier target counts driven by the spec:
        //   Beginner:     5–6 (strength) / 6–7 (hypertrophy)
        //   Intermediate: 7–8 / 8–9
        //   Advanced:     8–10 / 10–12
        //   Elite:        9–12 / 10–12
        let count: Int
        switch (goal, experienceLevel) {
        case (.strength, .beginner):       count = 6
        case (.strength, .intermediate):   count = 8
        case (.strength, .advanced):       count = 10
        case (.strength, .elite):          count = 12

        case (.hypertrophy, .beginner):    count = 7
        case (.hypertrophy, .intermediate): count = 9
        case (.hypertrophy, .advanced):    count = 12
        case (.hypertrophy, .elite):       count = 12

        case (.rehabStrength, _):          count = 8
        case (.rehab, _):                  count = 6
        case (.conditioning, _):           count = 8
        }

        switch experienceLevel {
        case .beginner:
            return ProgramConfig(
                exerciseCount: count,
                preferenceFilter: { ex in
                    // Beginners stay on stable, low-impact movements
                    let okLoad = ex.cervicalLoad <= 4 && ex.lumbarLoad <= 4
                        && ex.stabilityDemand <= 4 && ex.impactLoad <= 4
                    let okEquip = ex.equipment.contains(where: { eq in
                        let l = eq.lowercased()
                        return l.contains("machine") || l.contains("cable")
                            || l.contains("bodyweight") || l.contains("smith")
                    })
                    return (okLoad && okEquip) || ex.isRehab || ex.isPrehab
                },
                // ~10 hard sets/muscle/week is near-maximal for novices.
                // 8-12 reps at 2-3 RIR balances motor learning and stimulus;
                // a strength goal uses 6-10 so the lifts are heavy enough to
                // learn bracing without going near a 3-rep max in month one.
                compoundSets: 3, compoundReps: goal == .strength ? "6-10" : "8-12",
                isolationSets: 2, isolationReps: "10-15"
            )
        case .intermediate:
            return ProgramConfig(
                exerciseCount: count,
                preferenceFilter: base.preferenceFilter,
                compoundSets: max(3, base.compoundSets),
                compoundReps: base.compoundReps,
                isolationSets: base.isolationSets,
                isolationReps: base.isolationReps
            )
        case .advanced:
            return ProgramConfig(
                exerciseCount: count,
                preferenceFilter: base.preferenceFilter,
                compoundSets: base.compoundSets + 1,
                compoundReps: base.compoundReps,
                isolationSets: base.isolationSets,
                isolationReps: base.isolationReps
            )
        case .elite:
            return ProgramConfig(
                exerciseCount: count,
                preferenceFilter: base.preferenceFilter,
                compoundSets: base.compoundSets + 1,
                compoundReps: base.compoundReps,
                isolationSets: base.isolationSets,
                isolationReps: base.isolationReps
            )
        }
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
            // ≥80% 1RM (≤6 reps) is superior for maximal strength; accessories
            // sit in the 6-10 zone to build the muscle behind the lift.
            return ProgramConfig(
                exerciseCount: 7,
                preferenceFilter: { $0.isCompound },
                compoundSets: 4,
                compoundReps: "3-6",
                isolationSets: 3,
                isolationReps: "6-10"
            )

        case .hypertrophy:
            // Load is largely irrelevant from 6-30 reps near failure; 6-10 on
            // compounds and 8-15 on isolations is the most time/fatigue-efficient.
            return ProgramConfig(
                exerciseCount: 7,
                preferenceFilter: { $0.isCompound || $0.isIsolation },
                compoundSets: 4,
                compoundReps: "6-10",
                isolationSets: 3,
                isolationReps: "8-15"
            )

        case .conditioning:
            // Resistance work is still trained near failure at moderate reps;
            // the conditioning stimulus is delivered by cardio, not by 20-rep sets.
            return ProgramConfig(
                exerciseCount: 7,
                preferenceFilter: { !$0.isIsometric && !$0.isRehab },
                compoundSets: 3,
                compoundReps: "8-12",
                isolationSets: 3,
                isolationReps: "12-15"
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
        // Therapeutic and isometric rows carry their own dose in the catalog
        if exercise.isTherapeutic || exercise.isIsometric,
           let rx = Self.catalogPrescription(for: exercise) {
            return rx
        }

        // Rehab exercises and mobility work get time-based reps
        if exercise.isTherapeutic {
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

    // MARK: - Catalog Prescriptions

    /// The dose the catalog wrote for a therapeutic or isometric row, with a
    /// set taken off for a severe injury. Nil when the row has none.
    private static func catalogPrescription(for exercise: Exercise, severeInjury: Bool = false) -> Prescription? {
        guard let raw = exercise.defaultReps?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        let baseSets = exercise.defaultSets ?? 3
        let sets = max(1, severeInjury ? baseSets - 1 : baseSets)
        return Prescription(sets: sets, reps: normalizeReps(raw))
    }

    /// "30s" → "30 sec", "30-45 s" → "30-45 sec", "10s holds" → "10 sec holds",
    /// "15 reps" → "15". Anything else is kept as written.
    static func normalizeReps(_ raw: String) -> String {
        var text = raw
        if let regex = try? NSRegularExpression(pattern: #"(\d)\s*s(?=\b|\s|$)(?!ec)"#) {
            text = regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "$1 sec")
        }
        if let regex = try? NSRegularExpression(pattern: #"^(\d+(?:\s*-\s*\d+)?)\s*reps?$"#, options: .caseInsensitive) {
            text = regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "$1")
        }
        return text.replacingOccurrences(of: "  ", with: " ")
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
            if sub.isInPlace {
                return "Modified for your \(injuredArea): \(sub.reason)"
            }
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
