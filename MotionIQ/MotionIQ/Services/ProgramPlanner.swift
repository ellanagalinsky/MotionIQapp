import Foundation

/// Fills a week of day plans from safety-filtered exercise pools, keeps the
/// weekly set count per muscle inside the evidence-based band, fixes each
/// pattern's primary lift across the week and the block, rotates
/// accessories every block, and expands a planned week into the weeks of a
/// phase with volume accumulation and deloads.
final class ProgramPlanner {

    struct Context {
        let trainingGoal: TrainingGoal
        let experience: ExperienceLevel
        let schedule: TrainingSchedule
        /// Active injuries, for the run blocks' impact check.
        let injuries: [Injury]
        /// The programme's safety engine; run blocks are judged by it too.
        var safety: InjurySafetyEngine = .none
        let generator: WorkoutGenerator
        let startingLoad: ((Exercise, String) -> Double?)?
        /// Catalog advice for a lift on a given day (modification or
        /// regression note), or nil.
        let noteFor: (DayPlan, Exercise) -> String?
    }

    struct PlannedItem {
        var item: WorkoutExercise
        /// Nil for opener and therapeutic rows, which keep their own dose.
        let role: SlotRole?
    }

    struct PlannedDay {
        let plan: DayPlan
        var items: [PlannedItem]

        var accessoryIDs: Set<UUID> {
            Set(items.filter { $0.role == .accessory }.map(\.item.exercise.id))
        }
    }

    private let context: Context
    /// The lift chosen for each primary family. Set once, reused on every
    /// day and in every block of the programme.
    private var primaries: [SlotFamily: Exercise] = [:]
    /// `Exercise.movementKey` is string work; each exercise is asked many times.
    private var movementKeys: [UUID: String] = [:]

    init(context: Context) {
        self.context = context
    }

    private func movementKey(_ exercise: Exercise) -> String {
        if let cached = movementKeys[exercise.id] { return cached }
        let key = exercise.movementKey
        movementKeys[exercise.id] = key
        return key
    }

    /// Lower-body compound patterns load the same joints whatever the
    /// variant, so a session takes at most two lifts of each: two lunges,
    /// two hinges, two squats. Upper-body accessories are single-joint work
    /// filed under push or pull and are not limited this way (a day with two
    /// presses and two pulls still gets its triceps and biceps work).
    private static let jointLimitedPatterns: Set<MovementPattern> = [.squat, .lunge, .hinge]

    private static func isPatternSaturated(_ exercise: Exercise, in items: [PlannedItem]) -> Bool {
        // Runs, carries and sled work are filed beside lunges; they are not lunges
        func counts(_ candidate: Exercise) -> Bool {
            jointLimitedPatterns.contains(candidate.pattern) && candidate.rawPattern != "gait_locomotion"
        }
        guard counts(exercise) else { return false }
        return items.filter {
            $0.role != nil && counts($0.item.exercise) && $0.item.exercise.pattern == exercise.pattern
        }.count >= 2
    }

    // MARK: - Planning a week

    /// Plans one week. `pool` gives a day's safety-filtered strength pool,
    /// `opener` the rehab and activation work that starts a hybrid day, and
    /// `therapeuticDay` builds a whole rehab or mobility day. Accessories in
    /// `avoidAccessories` (last block's) are passed over when there is a
    /// choice; `rungShift` moves calisthenics ladders up one rung per block.
    func planWeek(
        days: [DayPlan],
        tuning: PhaseTuning,
        pool: (DayPlan) -> [Exercise],
        opener: (DayPlan) -> [WorkoutExercise],
        therapeuticDay: (DayPlan) -> [WorkoutExercise],
        avoidAccessories: Set<UUID>,
        rungShift: Int
    ) -> [PlannedDay] {
        var used: Set<UUID> = []
        // Conditioning athletes lift to support the running and stations,
        // not for size: half the strength band is plenty.
        let fullTarget = VolumeLedger.weeklyTarget(for: context.experience)
        var ledger = VolumeLedger(target: context.trainingGoal == .conditioning ? max(6, fullTarget / 2) : fullTarget)
        var pools: [Int: [Exercise]] = [:]
        var result: [PlannedDay] = []
        let budget = context.schedule.sessionMinutes

        // Pools first, then the week's primary lift for every family that has
        // a primary slot. Days are filled in order, and without this a
        // secondary slot on Monday took the barbell overhead press that
        // Thursday's primary slot was built around, leaving Thursday with the
        // dumbbell variant as its main lift.
        for day in days where day.kind != .rehab && day.kind != .mobility {
            pools[day.dayOfWeek] = pool(day)
        }
        for day in days where day.kind != .rehab && day.kind != .mobility {
            for slot in day.slots where slot.role == .primary && !slot.family.isSkill && primaries[slot.family] == nil {
                if case .run = slot.family { continue }
                if case .station = slot.family { continue }
                let matching = (pools[day.dayOfWeek] ?? []).filter { slot.family.matches($0) && !Self.isActivationMove($0) }
                guard !matching.isEmpty else { continue }
                primaries[slot.family] = Self.rankedForCompound(
                    matching, family: slot.family, role: .primary, goal: context.trainingGoal,
                    preferStable: tuning.preferStable, experience: context.experience
                )[0]
            }
        }

        for day in days {
            if day.kind == .rehab || day.kind == .mobility {
                let items = therapeuticDay(day).map { PlannedItem(item: $0, role: nil) }
                result.append(PlannedDay(plan: day, items: items))
                continue
            }

            let candidates = pools[day.dayOfWeek] ?? pool(day)
            pools[day.dayOfWeek] = candidates
            var items: [PlannedItem] = day.rehabBlock
                ? opener(day).map { PlannedItem(item: $0, role: nil) }
                : []

            for role in [SlotRole.primary, .secondary, .accessory] {
                for slot in day.slots where slot.role == role {
                    let item: WorkoutExercise
                    if case .run(let block) = slot.family {
                        item = SyntheticExercises.runItem(
                            block, experience: context.experience, injuries: context.injuries,
                            isBlocked: { !context.safety.isUsable($0) }
                        )
                    } else {
                        let avoid = role == .accessory ? avoidAccessories : []
                        // Never the movement the session already has under
                        // another implement (a reverse lunge after a barbell
                        // reverse lunge, a clamshell after the opener's), and
                        // no accessory that would be a third lunge, hinge or
                        // squat for the day.
                        let dayKeys = Set(items.map { movementKey($0.item.exercise) })
                        let pool = candidates.filter { candidate in
                            !dayKeys.contains(movementKey(candidate))
                                && (role != .accessory || !Self.isPatternSaturated(candidate, in: items))
                        }
                        guard let chosen = choose(slot, from: pool, used: used, avoid: avoid,
                                                  rungShift: rungShift, tuning: tuning) else { continue }
                        item = make(chosen, family: slot.family, role: role, day: day, tuning: tuning)
                    }
                    // Primaries always fit; the rest only while the session has time
                    if role != .primary {
                        let draft = items.map(\.item) + [item]
                        if WorkoutEngine.estimateDuration(exercises: draft) > budget + 5 { continue }
                    }
                    items.append(PlannedItem(item: item, role: role))
                    used.insert(item.exercise.id)
                    ledger.credit(item)
                }
            }
            result.append(PlannedDay(plan: day, items: items))
        }

        topUp(&result, ledger: &ledger, pools: pools, used: &used, avoid: avoidAccessories, tuning: tuning)
        trim(&result, ledger: &ledger)

        for d in result.indices {
            for i in result[d].items.indices { result[d].items[i].item.order = i }
        }
        return result
    }

    // MARK: Choosing

    private func choose(
        _ slot: ExerciseSlot,
        from candidates: [Exercise],
        used: Set<UUID>,
        avoid: Set<UUID>,
        rungShift: Int,
        tuning: PhaseTuning
    ) -> Exercise? {
        var matching = candidates.filter { slot.family.matches($0) && !used.contains($0.id) }
        if slot.role != .accessory {
            matching = matching.filter { !Self.isActivationMove($0) }
        }
        guard !matching.isEmpty else { return nil }

        if slot.family.isSkill {
            return ladderPick(matching, role: slot.role, rungShift: rungShift)
        }

        switch slot.role {
        case .primary:
            if let fixed = primaries[slot.family], matching.contains(where: { $0.id == fixed.id }) {
                return fixed
            }
            let pick = Self.rankedForCompound(matching, family: slot.family, role: .primary,
                                              goal: context.trainingGoal, preferStable: tuning.preferStable,
                                              experience: context.experience)[0]
            // The programme's main lift for the family stays what it is: a
            // day that cannot use it (already used this week, or the opener
            // holds the same movement) takes another without replacing it.
            if primaries[slot.family] == nil { primaries[slot.family] = pick }
            return pick
        case .secondary:
            let primaryID = primaries[slot.family]?.id
            let others = matching.filter { $0.id != primaryID }
            let ranked = Self.rankedForCompound(others.isEmpty ? matching : others, family: slot.family, role: .secondary,
                                                goal: context.trainingGoal, preferStable: tuning.preferStable,
                                                experience: context.experience)
            return ranked[0]
        case .accessory:
            let fresh = matching.filter { !avoid.contains($0.id) }
            return Self.rankedForAccessory(fresh.isEmpty ? matching : fresh)[0]
        }
    }

    /// The lifts a coach reaches for first in each family. A candidate whose
    /// name matches an earlier entry ranks higher; the rest follow by tier.
    static let preferredNames: [SlotFamily: [String]] = [
        .station:        ["sled push", "sled pull", "burpee broad jump", "broad jump", "rower", "rowing", "ski erg",
                          "farmer's carry", "farmer carry", "sandbag", "walking lunge", "wall ball", "kettlebell swing",
                          "box jump", "jump rope", "step-up"],
        .squat:          ["back squat", "front squat", "high-bar", "low-bar", "safety bar squat", "goblet squat", "hack squat", "leg press"],
        .hinge:          ["conventional deadlift", "deadlift", "trap bar", "hex bar", "romanian deadlift", "hip thrust", "good morning"],
        .lunge:          ["bulgarian split squat", "split squat", "walking lunge", "reverse lunge", "forward lunge", "step-up", "step up"],
        .horizontalPush: ["barbell bench press", "bench press", "dumbbell bench press", "incline barbell press", "incline dumbbell press", "push-up", "dip"],
        .verticalPush:   ["overhead press (barbell)", "overhead press", "military press", "dumbbell overhead press", "seated dumbbell press", "arnold press", "landmine press", "pike push-up"],
        .horizontalPull: ["barbell row", "bent-over barbell row", "pendlay row", "chest-supported row", "seal row", "dumbbell row", "one-arm dumbbell row", "seated cable row", "cable row", "inverted row"],
        .verticalPull:   ["pull-up", "chin-up", "neutral-grip pull-up", "lat pulldown", "pulldown"],
    ]

    /// What a coach hands a novice first: the same patterns on implements
    /// that are easier to learn and self-limiting under fatigue. A goblet
    /// squat teaches the squat before a bar goes on the back; a trap bar
    /// keeps the load centred; dumbbells let each side find its own path;
    /// chest-supported and cable rows take the lower back out of it;
    /// pulldowns and assisted pull-ups build toward the first pull-up.
    static let beginnerPreferredNames: [SlotFamily: [String]] = [
        .squat:          ["goblet squat", "leg press", "box squat", "safety bar squat", "front squat", "back squat", "hack squat"],
        .hinge:          ["trap bar", "hex bar", "romanian deadlift", "hip thrust", "kettlebell deadlift", "dumbbell deadlift", "deadlift"],
        .lunge:          ["split squat", "reverse lunge", "step-up", "step up", "walking lunge", "bulgarian split squat"],
        .horizontalPush: ["dumbbell bench press", "push-up", "machine chest press", "chest press", "incline dumbbell press", "bench press"],
        .verticalPush:   ["dumbbell overhead press", "seated dumbbell press", "landmine press", "arnold press", "overhead press"],
        .horizontalPull: ["chest-supported row", "seated cable row", "cable row", "dumbbell row", "one-arm dumbbell row", "inverted row", "seal row", "barbell row"],
        .verticalPull:   ["lat pulldown", "pulldown", "assisted pull-up", "neutral-grip pull-up", "chin-up", "pull-up"],
    ]

    /// Specialised variants that belong in secondary slots, not as the
    /// lift a block is built around.
    static let variantMarkers = [
        "snatch-grip", "snatch grip", "z-press", "z press", "decline", "push press", "paused", "pause ",
        "deficit", "tempo", "1.5", "pin ", "board", "floor press", "spoto", "jefferson", "zercher",
        "sissy", "pistol", "shrimp", "bottoms-up", "kneeling", "overhead squat", "assisted", "anderson",
        "block pull", "rack pull", "good morning",
    ]

    /// Primary and secondary ordering: for the primary, no specialised
    /// variants first; then the coach's preferred lifts; then catalog tier;
    /// then stability (re-establish phases) or a barbell (strength goal);
    /// then the pool's own safety order.
    static func rankedForCompound(
        _ pool: [Exercise], family: SlotFamily, role: SlotRole, goal: TrainingGoal, preferStable: Bool,
        experience: ExperienceLevel = .intermediate
    ) -> [Exercise] {
        let beginner = experience == .beginner
        let preferred = (beginner ? beginnerPreferredNames[family] : nil) ?? preferredNames[family] ?? []
        func preference(_ exercise: Exercise) -> Int {
            let n = exercise.name.lowercased()
            return preferred.firstIndex { n.contains($0) } ?? preferred.count
        }
        func isVariant(_ exercise: Exercise) -> Bool {
            let n = exercise.name.lowercased()
            return variantMarkers.contains { n.contains($0) }
        }
        return pool.enumerated().sorted { a, b in
            // Multi-joint lifts (tier 1–2) before loaded accessories that
            // share the pattern (a cable fly is filed as a push)
            let ma = a.element.effectiveStrengthTier <= 2, mb = b.element.effectiveStrengthTier <= 2
            if ma != mb { return ma }
            if preferStable {
                let sa = a.element.stabilityDemand, sb = b.element.stabilityDemand
                if sa != sb { return sa < sb }
            }
            // Specialised variants and regressions (paused, deficit, assisted)
            // rank behind the plain lift for primaries and secondaries alike;
            // a beginner's preference list is the authority instead
            if !beginner {
                let va = isVariant(a.element), vb = isVariant(b.element)
                if va != vb { return !va }
            }
            let pa = preference(a.element), pb = preference(b.element)
            if pa != pb { return pa < pb }
            let ta = a.element.effectiveStrengthTier, tb = b.element.effectiveStrengthTier
            if ta != tb { return ta < tb }
            if !preferStable && goal == .strength && !beginner {
                let ba = a.element.usesBarbell, bb = b.element.usesBarbell
                if ba != bb { return ba }
            }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// Accessories: real isolation work before warm-up activation moves,
    /// loaded (tier 3) before bodyweight regressions (tier 4), then the
    /// pool's own order.
    static func rankedForAccessory(_ pool: [Exercise]) -> [Exercise] {
        pool.enumerated().sorted { a, b in
            let aa = isActivationMove(a.element), ab = isActivationMove(b.element)
            if aa != ab { return !aa }
            let ta = min(4, a.element.effectiveStrengthTier), tb = min(4, b.element.effectiveStrengthTier)
            if ta != tb { return ta < tb }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// Calisthenics ladder: candidates sorted easiest to hardest; the rung
    /// follows experience and moves up one per block. The secondary slot
    /// takes the next rung down so the day has a volume variant.
    private func ladderPick(_ pool: [Exercise], role: SlotRole, rungShift: Int) -> Exercise? {
        let ladder = pool.enumerated().sorted { a, b in
            let ha = Self.hardness(a.element), hb = Self.hardness(b.element)
            return ha != hb ? ha < hb : a.offset < b.offset
        }.map(\.element)
        guard !ladder.isEmpty else { return nil }
        let fraction: Double = switch context.experience {
        case .beginner: 0.15
        case .intermediate: 0.45
        case .advanced: 0.7
        case .elite: 0.9
        }
        let base = Int((Double(ladder.count - 1) * fraction).rounded())
        let index = min(ladder.count - 1, max(0, base + rungShift))
        switch role {
        case .primary:   return ladder[index]
        case .secondary: return ladder[max(0, index - 1)] == ladder[index] && ladder.count > 1 ? ladder[min(ladder.count - 1, index + 1)] : ladder[max(0, index - 1)]
        case .accessory: return ladder[max(0, index - 1)]
        }
    }

    /// 0 (easiest) upward: bodyweight regressions first, then by stability.
    static func hardness(_ exercise: Exercise) -> Int {
        (5 - exercise.effectiveStrengthTier) * 3 + exercise.stabilityDemand / 3 + (exercise.unilateral ? 2 : 0)
    }

    /// Glute, core and shoulder activation moves that belong in a warm-up,
    /// never in a primary or secondary slot.
    static let activationNameBlocklist: [String] = [
        "donkey kick", "fire hydrant", "clamshell", "bird dog", "dead bug", "glute bridge",
        "pull-apart", "pull apart", "wall slide", "scapular slide", "scapular wall slide",
        "monster walk", "lateral band walk", "lateral walk", "hip abduction", "hip adduction",
        "leg raise hold", "kickback", "ankle pump", "calf pump", "hip hinge drill", "wall push-up",
        "serratus punch", "wrist circle", "ankle circle", "finger extension",
    ]

    static func isActivationMove(_ exercise: Exercise) -> Bool {
        let n = exercise.name.lowercased()
        return activationNameBlocklist.contains { n.contains($0) }
    }

    // MARK: Prescribing

    private func make(_ exercise: Exercise, family: SlotFamily, role: SlotRole, day: DayPlan, tuning: PhaseTuning) -> WorkoutExercise {
        let rx: (sets: Int, reps: String)
        if family == .station || family == .carry || exercise.isCarry {
            rx = Self.stationPrescription(for: exercise)
        } else {
            rx = context.generator.slotPrescription(
                for: exercise, role: role, goal: context.trainingGoal, experienceLevel: context.experience
            )
        }
        let sets = max(1, Int((Double(rx.sets) * tuning.setScale).rounded()))
        return WorkoutExercise(
            exercise: exercise,
            sets: sets,
            reps: rx.reps,
            restSeconds: Self.rest(for: role, exercise: exercise, goal: context.trainingGoal),
            order: 0,
            coachNote: context.noteFor(day, exercise)
        )
    }

    /// Stations are worked for distance, reps or time the way the event
    /// runs them, not in a strength rep range.
    static func stationPrescription(for exercise: Exercise) -> (sets: Int, reps: String) {
        let n = exercise.name.lowercased()
        if n.contains("carry") || n.contains("farmer") { return (3, "45 sec") }
        if n.contains("sled") { return (4, "45 sec") }
        if n.contains("swing") { return (4, "15") }
        if n.contains("wall ball") { return (4, "20") }
        if n.contains("jump") || n.contains("burpee") { return (4, "10") }
        if n.contains("lunge") || n.contains("step") { return (4, "20 steps") }
        if n.contains("rower") || n.contains("rowing") || n.contains("ski") || n.contains("bike") { return (4, "250 m") }
        return (4, "45 sec work")
    }

    /// Compounds get the recovery they need; single-joint work recovers faster.
    static func rest(for role: SlotRole, exercise: Exercise, goal: TrainingGoal) -> Int {
        if exercise.isHyroxStation && !exercise.isCompound { return 60 }
        switch (goal, role) {
        case (.strength, .primary):          return 180
        case (.strength, .secondary):        return 150
        case (.strength, .accessory):        return 90
        case (.conditioning, .primary):      return 90
        case (.conditioning, .secondary):    return 75
        case (.conditioning, .accessory):    return 60
        case (_, .primary):                  return 120
        case (_, .secondary):                return 120
        case (_, .accessory):                return 90
        }
    }

    // MARK: Weekly volume

    private func topUp(
        _ result: inout [PlannedDay],
        ledger: inout VolumeLedger,
        pools: [Int: [Exercise]],
        used: inout Set<UUID>,
        avoid: Set<UUID>,
        tuning: PhaseTuning
    ) {
        let budget = context.schedule.sessionMinutes
        var exhausted: Set<VolumeLedger.Key> = []
        // At most two extra accessories per day, one per muscle: the
        // template decides the shape of a day, the top-up only fills gaps
        var addedPerDay: [Int: Int] = [:]
        var toppedUp: Set<String> = []   // "\(dayOfWeek)-\(key)"
        for _ in 0..<16 {
            let deficits = VolumeLedger.Key.allCases
                .filter { !exhausted.contains($0) && ledger.deficit($0) > 2 }
                .sorted { ledger.deficit($0) > ledger.deficit($1) }
            guard let key = deficits.first else { break }

            let keyMuscles = VolumeLedger.muscles(for: key)
            let dayIndices = result.indices
                .filter { d in
                    result[d].plan.kind == .strength
                        && VolumeLedger.dayFits(key, focus: result[d].plan.focus)
                        && addedPerDay[result[d].plan.dayOfWeek, default: 0] < 2
                        && !toppedUp.contains("\(result[d].plan.dayOfWeek)-\(key)")
                        // One accessory per muscle per day: the template may already have one
                        && !result[d].items.contains { entry in
                            entry.role == .accessory
                                && entry.item.exercise.primaryMuscleGroups.contains(where: keyMuscles.contains)
                        }
                }
                .sorted { spare(result[$0], budget: budget) > spare(result[$1], budget: budget) }

            var added = false
            for d in dayIndices {
                let muscles = VolumeLedger.muscles(for: key)
                let dayItems = result[d].items
                let dayKeys = Set(dayItems.map { movementKey($0.item.exercise) })
                let candidates = (pools[result[d].plan.dayOfWeek] ?? []).filter { ex in
                    !used.contains(ex.id) && (!ex.isTherapeutic || ex.strengthTier != nil)
                        && ex.primaryMuscleGroups.contains(where: muscles.contains)
                        && (ex.effectiveStrengthTier >= 3 || !ex.isCompound)
                        && !Self.isActivationMove(ex)
                        // Same rules as the accessory slots: no repeat of a
                        // movement in the session, no third lunge or hinge
                        && !dayKeys.contains(movementKey(ex))
                        && !Self.isPatternSaturated(ex, in: dayItems)
                }
                let fresh = candidates.filter { !avoid.contains($0.id) }
                guard let pick = Self.rankedForAccessory(fresh.isEmpty ? candidates : fresh).first else { continue }
                let item = make(pick, family: .isolation(muscles[0]), role: .accessory, day: result[d].plan, tuning: tuning)
                let draft = result[d].items.map(\.item) + [item]
                guard WorkoutEngine.estimateDuration(exercises: draft) <= budget + 5 else { continue }
                result[d].items.append(PlannedItem(item: item, role: .accessory))
                used.insert(pick.id)
                ledger.credit(item)
                addedPerDay[result[d].plan.dayOfWeek, default: 0] += 1
                toppedUp.insert("\(result[d].plan.dayOfWeek)-\(key)")
                added = true
                break
            }
            if !added { exhausted.insert(key) }
        }
    }

    private func spare(_ day: PlannedDay, budget: Int) -> Int {
        budget - WorkoutEngine.estimateDuration(exercises: day.items.map(\.item))
    }

    /// Takes sets off accessories for muscles well over the weekly band.
    private func trim(_ result: inout [PlannedDay], ledger: inout VolumeLedger) {
        for key in VolumeLedger.Key.allCases {
            var excess = (ledger.sets[key] ?? 0) - Double(ledger.target + 4)
            guard excess > 0 else { continue }
            let muscles = VolumeLedger.muscles(for: key)
            for d in result.indices where excess > 0 {
                for i in result[d].items.indices where excess > 0 {
                    guard result[d].items[i].role == .accessory,
                          result[d].items[i].item.sets > 2,
                          result[d].items[i].item.exercise.primaryMuscleGroups.contains(where: muscles.contains)
                    else { continue }
                    result[d].items[i].item.sets -= 1
                    excess -= 1
                    ledger.sets[key, default: 0] -= 1
                }
            }
        }
    }

    // MARK: - Expanding a planned week into programme weeks

    /// One week of workouts from a planned week. Sets accumulate across the
    /// block (+1 on every slot from week 3), effort tightens, and a deload
    /// week halves the sets at RPE 6. Therapeutic rows keep their dose.
    /// Every week is then fitted to the session length the person chose.
    func expand(
        week planned: [PlannedDay],
        programID: UUID,
        weekNumber: Int,
        weekInBlock: Int,
        isDeload: Bool,
        tuning: PhaseTuning,
        phaseName: String?
    ) -> [Workout] {
        let budget = context.schedule.sessionMinutes
        return planned.map { day in
            var exercises = day.items.enumerated().map { index, entry -> WorkoutExercise in
                var we = entry.item
                let therapeutic = entry.role == nil || we.exercise.isTherapeutic
                if SyntheticExercises.isRunBlock(we.exercise) {
                    // Runs progress by distance or efforts, not by sets
                    we = SyntheticExercises.progressed(we, weekInBlock: weekInBlock, isDeload: isDeload)
                } else if !therapeutic {
                    if isDeload {
                        we.sets = max(2, we.sets / 2)
                    } else {
                        we.sets = min(5, we.sets + (weekInBlock >= 3 ? 1 : 0))
                        if tuning.repProgression, let bumped = Self.bumpReps(we.reps, by: 2 * (weekInBlock - 1)) {
                            we.reps = bumped
                        }
                    }
                    we.prescribedWeightLbs = context.startingLoad?(we.exercise, we.reps)
                    we.targetRPE = isDeload ? 6 : Self.rpe(goal: context.trainingGoal, weekInBlock: weekInBlock, offset: tuning.rpeOffset)
                } else {
                    we.targetRPE = 5
                }
                we.order = index
                return we
            }
            // The session has to fit its length in every week. What a week
            // adds (a set from week 3, reps on bodyweight work, distance or
            // efforts on a run) gives way first, from the least important
            // lift up, so the volume moves toward the main lifts:
            //  1. the added set comes back off accessories, then secondaries;
            //  2. the added reps come back off accessories, then secondaries;
            //  3. accessories give up one of their own sets (never below two);
            //  4. the main lifts give back their added set, then their added reps;
            //  5. a run gives back distance or efforts until the session fits;
            //  6. when the main lifts alone outrun a short session, they give
            //     up a set at a time (never below two).
            // Rehab and activation work keeps its dose throughout.
            func isOver() -> Bool { WorkoutEngine.estimateDuration(exercises: exercises) > budget + 5 }
            if isOver() {
                let indices = Array(day.items.indices)
                func lifts(_ role: SlotRole) -> [Int] {
                    Array(indices.filter {
                        day.items[$0].role == role && !SyntheticExercises.isRunBlock(day.items[$0].item.exercise)
                    }.reversed())
                }
                let accessories = lifts(.accessory), secondaries = lifts(.secondary), mains = lifts(.primary)
                func giveBackSet(_ i: Int) {
                    if exercises[i].sets > day.items[i].item.sets { exercises[i].sets -= 1 }
                }
                func giveBackReps(_ i: Int) {
                    let base = day.items[i].item.reps
                    guard exercises[i].reps != base else { return }
                    var delta = 2 * (weekInBlock - 1)
                    while delta > 0 && isOver() {
                        delta -= 2
                        exercises[i].reps = Self.bumpReps(base, by: delta) ?? base
                    }
                    exercises[i].prescribedWeightLbs = context.startingLoad?(exercises[i].exercise, exercises[i].reps)
                }
                for i in accessories + secondaries where isOver() { giveBackSet(i) }
                for i in accessories + secondaries where isOver() { giveBackReps(i) }
                for i in accessories where isOver() {
                    if exercises[i].sets > 2 && !exercises[i].exercise.isTherapeutic { exercises[i].sets -= 1 }
                }
                for i in mains where isOver() { giveBackSet(i) }
                for i in mains where isOver() { giveBackReps(i) }
                for i in indices.reversed() where SyntheticExercises.isRunBlock(exercises[i].exercise) {
                    while isOver(), let shorter = SyntheticExercises.shortened(exercises[i]) { exercises[i] = shorter }
                }
                var gaveUp = true
                while isOver() && gaveUp {
                    gaveUp = false
                    for i in mains where isOver() && exercises[i].sets > 2 && !exercises[i].exercise.isTherapeutic {
                        exercises[i].sets -= 1
                        gaveUp = true
                    }
                }
            }
            let name = (phaseName.map { "\($0) · " } ?? "") + day.plan.name + (isDeload ? " (Deload)" : "")
            return Workout(
                programId: programID,
                weekNumber: weekNumber,
                dayNumber: day.plan.dayOfWeek,
                name: name,
                exercises: exercises,
                estimatedDuration: WorkoutEngine.estimateDuration(exercises: exercises)
            )
        }
    }

    /// Effort by week in the block: 7 → 7 → 8 → 8 for strength (proximity
    /// to failure adds fatigue, not strength); one notch higher by the end
    /// for the other goals.
    static func rpe(goal: TrainingGoal, weekInBlock: Int, offset: Int) -> Int {
        let base = 7 + (weekInBlock - 1) / 2
        let value: Int = switch goal {
        case .strength:                  min(9, base)
        case .rehab:                     5
        case .rehabStrength:             min(7, 5 + (weekInBlock - 1) / 2)
        case .hypertrophy, .conditioning: min(10, base + (weekInBlock >= 4 ? 1 : 0))
        }
        return max(5, min(10, value + offset))
    }

    /// "6-10" + 2 → "8-12"; "8" + 2 → "10". Nil for holds, distances and AMRAP.
    static func bumpReps(_ reps: String, by delta: Int) -> String? {
        guard delta > 0, let range = ProgressiveOverloadService.repRange(from: reps) else { return nil }
        let text = reps.trimmingCharacters(in: .whitespaces)
        guard text.allSatisfy({ $0.isNumber || $0 == "-" || $0 == " " }) else { return nil }
        if range.lowerBound == range.upperBound { return "\(range.lowerBound + delta)" }
        return "\(range.lowerBound + delta)-\(range.upperBound + delta)"
    }
}

// MARK: - Volume ledger

/// Weekly hard sets per muscle. The band of 10 to 20 sets a week per muscle
/// is where growth and strength are best supported; beginners sit at the
/// bottom of it. Primary movers get the full set count, secondary half.
struct VolumeLedger {
    enum Key: CaseIterable {
        case chest, back, shoulders, biceps, triceps, quads, hamstrings, glutes, calves, core
    }

    let target: Int
    var sets: [Key: Double] = [:]

    init(target: Int) { self.target = target }

    static func weeklyTarget(for level: ExperienceLevel) -> Int {
        switch level {
        case .beginner: 10
        case .intermediate: 14
        case .advanced: 17
        case .elite: 20
        }
    }

    static func key(for muscle: MuscleGroup) -> Key? {
        switch muscle {
        case .chest:                                   .chest
        case .lats, .upperBack, .rhomboids, .traps:    .back
        case .shoulders, .rotatorCuff:                 .shoulders
        case .biceps:                                  .biceps
        case .triceps:                                 .triceps
        case .quadriceps:                              .quads
        case .hamstrings:                              .hamstrings
        case .glutes, .abductors, .adductors:          .glutes
        case .calves:                                  .calves
        case .core, .obliques, .hipFlexors:            .core
        default:                                       nil
        }
    }

    static func muscles(for key: Key) -> [MuscleGroup] {
        switch key {
        case .chest:      [.chest]
        case .back:       [.lats, .upperBack, .rhomboids, .traps]
        case .shoulders:  [.shoulders, .rotatorCuff]
        case .biceps:     [.biceps]
        case .triceps:    [.triceps]
        case .quads:      [.quadriceps]
        case .hamstrings: [.hamstrings]
        case .glutes:     [.glutes, .abductors, .adductors]
        case .calves:     [.calves]
        case .core:       [.core, .obliques, .hipFlexors]
        }
    }

    /// Whether an accessory for `key` belongs on a day with this focus.
    static func dayFits(_ key: Key, focus: SplitFocus) -> Bool {
        switch key {
        case .chest, .shoulders, .triceps:
            return [.push, .upperBody, .general, .rehabFullBody].contains(focus)
        case .back, .biceps:
            return [.pull, .upperBody, .general, .rehabFullBody].contains(focus)
        case .quads, .hamstrings, .glutes, .calves:
            return [.lowerBody, .general, .rehabFullBody].contains(focus)
        case .core:
            return focus != .rehab && focus != .mobility
        }
    }

    mutating func credit(_ item: WorkoutExercise) {
        // Rehab rows with a strength tier (calf raises, leg curls) are real
        // sets for the muscle; the rest of the rehab catalog is not counted
        guard !item.exercise.isTherapeutic || item.exercise.strengthTier != nil else { return }
        let count = Double(item.sets)
        for muscle in item.exercise.primaryMuscleGroups {
            if let key = Self.key(for: muscle) { sets[key, default: 0] += count }
        }
        for muscle in item.exercise.secondaryMuscleGroups {
            if let key = Self.key(for: muscle) { sets[key, default: 0] += count / 2 }
        }
    }

    func deficit(_ key: Key) -> Double {
        Double(target) - (sets[key] ?? 0)
    }
}

private extension Exercise {
    var usesBarbell: Bool {
        equipment.contains { item in
            let l = item.lowercased()
            return l.contains("barbell") || l.contains("trap bar") || l.contains("trap_bar")
        }
    }
}
