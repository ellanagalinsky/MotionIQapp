import Foundation

/// Three-tier coaching cue set surfaced in WorkoutDetailView.
/// Each tier represents a different clinical lens (doctor / PT / coach).
struct CoachingCueSet: Codable, Equatable, Hashable {
    /// Tissue-protection cues from a sports medicine doctor's perspective.
    var medical: [String]
    /// Movement-quality cues from a physical therapist's perspective.
    var rehab: [String]
    /// Performance / progression cues from a strength & conditioning coach.
    var performance: [String]

    static let empty = CoachingCueSet(medical: [], rehab: [], performance: [])

    var isEmpty: Bool {
        medical.isEmpty && rehab.isEmpty && performance.isEmpty
    }
}

/// Generates clinical coaching cues by combining the exercise's
/// AnatomicalProfile with the user's injuries, rehab phase, and experience.
///
/// This is a deterministic rule engine — the same inputs always produce
/// the same cues. The OpenAI Edge Function (`analyzeMovement`) can later
/// supplement these with AI-generated cues for specific patient scenarios,
/// but the engine here guarantees baseline coaching even without the AI
/// (and never serves an empty card).
struct ClinicalCoachingEngine {

    static func cues(
        for exercise: Exercise,
        injuries: [Injury],
        rehabPhase: RehabPhase,
        experienceLevel: ExperienceLevel
    ) -> CoachingCueSet {
        let profile = ExerciseAnatomyService.profile(for: exercise)
        var set = CoachingCueSet(medical: [], rehab: [], performance: [])

        // Joint-specific cues — driven by the exercise's loaded joints
        // and the user's injuries at those joints.
        for jointLoad in profile.loadedJoints {
            let injuriesAtJoint = injuriesAffecting(joint: jointLoad.joint,
                                                     injuries: injuries)
            for injury in injuriesAtJoint {
                appendJointInjuryCues(
                    joint: jointLoad.joint,
                    load: jointLoad,
                    injury: injury,
                    phase: rehabPhase,
                    into: &set
                )
            }
        }

        // Phase-driven cues — apply regardless of specific injury
        appendPhaseCues(phase: rehabPhase, exercise: exercise, into: &set)

        // Movement-pattern cues — universal quality cues per pattern
        appendPatternCues(profile: profile, exercise: exercise, into: &set)

        // Experience-tier cues — scale instruction depth to user level
        appendExperienceCues(level: experienceLevel, exercise: exercise, into: &set)

        return set
    }

    // MARK: - Joint × Injury

    private static func injuriesAffecting(
        joint: Joint,
        injuries: [Injury]
    ) -> [Injury] {
        let bodyParts = joint.bodyParts
        return injuries.filter { bodyParts.contains($0.bodyPart) }
    }

    private static func appendJointInjuryCues(
        joint: Joint,
        load: JointLoad,
        injury: Injury,
        phase: RehabPhase,
        into set: inout CoachingCueSet
    ) {
        switch joint {
        case .knee, .patellofemoral:
            if load.compressionScore >= 6 {
                set.medical.append(
                    "Patellofemoral compression force is elevated at this depth — limit forward knee travel and avoid end-range loading until pain is below 2/10."
                )
            }
            set.rehab.append(
                "Drive knees out over your third toe to activate the gluteus medius and reduce valgus collapse on the medial knee."
            )
            set.performance.append(
                "Sit back and down, chest tall, brace your core before descent."
            )
        case .lumbarSpine, .sacroiliac:
            if load.shearScore >= 5 {
                set.medical.append(
                    "Lumbar shear at this load increases disc and facet stress. Maintain a neutral spine — no flexion under load."
                )
            }
            set.rehab.append(
                "Brace your core with a 360° breath before the lift. Hinge from the hips, not the lower back."
            )
            set.performance.append(
                "Lats engaged, bar pulled tight to the body. Don't lose neutral spine to chase the next rep."
            )
        case .cervicalSpine:
            set.medical.append(
                "Keep your neck stacked over your spine. Loaded cervical flexion or extension increases disc shear and nerve root irritation."
            )
            set.rehab.append(
                "Pack your chin slightly — think 'long neck, not extended.' Eyes forward, not up."
            )
        case .glenohumeral, .acromioclavicular, .scapulothoracic:
            if load.compressionScore >= 7 {
                set.medical.append(
                    "Overhead position narrows the subacromial space. Avoid pain provocation, stop short of impingement range."
                )
            }
            set.rehab.append(
                "Set your scapulae down and back before the press. Active scapular control protects the cuff."
            )
            set.performance.append(
                "Strong vertical wrist over elbow. Don't let the bar drift forward."
            )
        case .hip:
            set.rehab.append(
                "Hinge at the hip first — knees track over toes. The hip is the prime mover, not the lower back."
            )
        case .ankle, .subtalar:
            if load.isWeightBearing {
                set.rehab.append(
                    "Keep the full foot tripod loaded — big toe, little toe, heel. No collapsing arch."
                )
            }
        default:
            break
        }

        // Severity-scaled medical warning
        if injury.severity == .severe && phase == .acute {
            set.medical.append(
                "Severe \(injury.bodyPart.displayName) injury in acute phase — perform only pain-free ROM. Stop immediately if sharp pain or new symptoms appear."
            )
        }
    }

    // MARK: - Phase

    private static func appendPhaseCues(
        phase: RehabPhase,
        exercise: Exercise,
        into set: inout CoachingCueSet
    ) {
        switch phase {
        case .acute:
            set.medical.append(
                "Acute phase: isometric only, pain-free range, no end-range loading. Pain > 3/10 means stop the set."
            )
            set.rehab.append(
                "Quality > quantity. Slow tempo (3-1-3-1) and full breath control with every rep."
            )
        case .subacute:
            set.medical.append(
                "Subacute phase: light isotonic with monitored response. Reassess pain 24 hours after the session."
            )
            set.rehab.append(
                "Add reps before adding load. Build motor pattern endurance first."
            )
        case .returnToFunction:
            set.performance.append(
                "Progressive loading allowed. Increase weight 5–10% only when last session was clean."
            )
        case .returnToSport:
            set.performance.append(
                "Reintroducing sport-specific patterns. Movement quality must remain symmetric and pain-free at all velocities."
            )
        }
    }

    // MARK: - Pattern

    private static func appendPatternCues(
        profile: AnatomicalProfile,
        exercise: Exercise,
        into set: inout CoachingCueSet
    ) {
        switch exercise.pattern {
        case .squat:
            set.performance.append("Feet shoulder-width, toes slightly out, full foot pressure.")
        case .hinge:
            set.performance.append("Push the hips back, not down. Knees soft, shins vertical.")
        case .push:
            set.performance.append("Brace before the press. Elbows under bar, controlled descent.")
        case .pull:
            set.performance.append("Initiate with the scapulae — lats then arms.")
        case .lunge:
            set.rehab.append("Stack the front knee over the ankle; don't let it cave inward.")
        case .rotation:
            set.medical.append("Rotation under load — keep the lumbar quiet, rotate from the thoracic spine.")
        case .core:
            set.rehab.append("Anti-rotation drills — resist the load, don't move with it.")
        case .mobility, .rehab:
            set.rehab.append("Move slowly. Breathe through full range. No bouncing into stretch.")
        }
    }

    // MARK: - Experience

    private static func appendExperienceCues(
        level: ExperienceLevel,
        exercise: Exercise,
        into set: inout CoachingCueSet
    ) {
        switch level {
        case .beginner:
            set.performance.append(
                "Master the movement pattern before adding weight. Empty bar / bodyweight is the right starting point."
            )
        case .intermediate:
            set.performance.append(
                "Warm up with 50% and 75% sets before your working weight."
            )
        case .advanced:
            set.performance.append(
                "Mind-muscle connection on the working sets. Top set RPE 8 — leave 2 reps in reserve."
            )
        case .elite:
            set.performance.append(
                "Anchor to RPE, not the bar weight. Velocity drop > 20% = stop the set."
            )
        }
    }
}
