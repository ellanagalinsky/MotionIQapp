import Foundation

/// Maps an injured body region to the movement patterns and biomechanical
/// loads that must be restricted around that injury.
///
/// Three pieces of data per region/severity:
/// 1. `blockedPatterns(for:severity:)` — movement-pattern tokens that
///    the generator should NOT prescribe.
/// 2. `safeZones(for:)` — movement-pattern tokens that ARE safe and
///    where the user can still train at full capacity.
/// 3. `biomechanicalCaps(for:severity:)` — per-joint stress ceilings
///    used by the filter to hard-block individual exercises whose
///    biomechanical scores exceed the cap.
///
/// Source: clinical biomechanics + `Injuries.restricted_movements` from
/// Supabase. Token vocabulary is shared with `Exercise.movementPattern`,
/// `Exercise.movementTags`, and `Injuries.restricted_movements`.
enum BodyRegionImpactMap {

    /// Returns which movement patterns are blocked for an injury at a given severity.
    static func blockedPatterns(for bodyPart: BodyPart, severity: Severity) -> Set<String> {
        switch WorkoutEngine.injuryKey(for: bodyPart) {

        case "neck":
            // Cervical spine: blocks ALL movements that create cervical compression,
            // axial load, or require cervical stabilization under load
            switch severity {
            case .severe:
                return ["push", "pull", "carry", "overhead", "rotation",
                        "anti-rotation", "gait_locomotion"]
                // Lower body: squat/hinge/lunge are SAFE — no cervical load
            case .moderate:
                // Bar-on-traps / heavy axial loading extends and compresses the
                // cervical spine (radiculopathy provocation) — block it too.
                return ["overhead", "carry", "heavy_pull", "axial_compression", "shrug"]
                // Push is partially safe if cervicalLoad < 4
            case .mild:
                return ["overhead"]
            }

        case "shoulder":
            switch severity {
            case .severe:   return ["push", "pull", "overhead", "carry"]
            case .moderate: return ["overhead", "wide_grip_push"]
            case .mild:     return ["overhead"]
            }

        case "lower_back":
            switch severity {
            case .severe:   return ["hinge", "squat", "rotation", "carry", "push"]
            case .moderate: return ["hinge", "rotation", "carry"]
            case .mild:     return ["hinge"]
            }

        case "upper_back":
            switch severity {
            case .severe:   return ["pull", "hinge", "carry", "overhead"]
            case .moderate: return ["heavy_pull", "carry"]
            case .mild:     return []
            }

        case "hip":
            switch severity {
            case .severe:   return ["squat", "lunge", "hinge", "rotation", "gait_locomotion"]
            case .moderate: return ["deep_squat", "rotation", "impact"]
            case .mild:     return ["rotation"]
            }

        case "knee":
            switch severity {
            case .severe:   return ["squat", "lunge", "gait_locomotion", "plyometric"]
            case .moderate: return ["deep_squat", "plyometric", "impact"]
            case .mild:     return ["plyometric"]
            }
            // Upper body: push/pull are COMPLETELY UNAFFECTED by knee injury

        case "ankle":
            switch severity {
            case .severe:   return ["squat", "lunge", "gait_locomotion", "plyometric"]
            case .moderate: return ["plyometric", "impact", "gait_locomotion"]
            case .mild:     return ["plyometric"]
            }

        case "elbow", "wrist", "upper_arm", "forearm":
            switch severity {
            case .severe:   return ["push", "pull", "carry"]
            case .moderate: return ["heavy_pull", "overhead"]
            case .mild:     return ["overhead"]
            }
            // Lower body: completely unaffected

        case "chest":
            switch severity {
            case .severe:   return ["push"]
            case .moderate: return ["deep_press", "wide_grip_push"]
            case .mild:     return []
            }

        case "core":
            switch severity {
            case .severe:   return ["rotation", "hinge", "carry", "anti-rotation"]
            case .moderate: return ["rotation", "heavy_hinge"]
            case .mild:     return ["rotation"]
            }

        default:
            return []
        }
    }

    /// True for the regions that landing and push-off load: the lower limb
    /// from hip to foot, and the spine, which takes the jolt.
    static func limitsImpact(_ bodyPart: BodyPart) -> Bool {
        switch WorkoutEngine.injuryKey(for: bodyPart) {
        case "hip", "upper_leg", "knee", "lower_leg", "ankle", "lower_back", "neck": true
        default: false
        }
    }

    /// Returns which body region zones are COMPLETELY SAFE for an injury.
    /// Use this to build the full-strength portion of the session.
    static func safeZones(for bodyPart: BodyPart) -> [String] {
        switch WorkoutEngine.injuryKey(for: bodyPart) {

        case "neck", "shoulder", "upper_back", "chest", "elbow", "wrist":
            // All upper body injuries → LOWER BODY is fully safe
            return ["squat", "hinge", "lunge", "gait_locomotion",
                    "lower_body_isolation"]

        case "lower_back", "core", "hip":
            // Lower back/core/hip injuries → UPPER BODY is safe
            // (exercises with lumbarLoad < 4 only)
            return ["push", "pull", "upper_body_isolation"]

        case "knee", "ankle", "lower_leg":
            // Knee/ankle → UPPER BODY fully safe + hip work without knee load
            return ["push", "pull", "upper_body_isolation", "hip_dominant"]

        case "upper_leg":
            // Thigh injury → UPPER BODY safe + some hip work
            return ["push", "pull", "upper_body_isolation"]

        default:
            return ["push", "pull", "squat", "hinge", "lunge"]
        }
    }

    /// Biomechanical score thresholds for each injury region.
    /// Any exercise EXCEEDING these scores is hard-blocked.
    static func biomechanicalCaps(for bodyPart: BodyPart, severity: Severity) -> BiomechanicalCaps {
        let severityMultiplier: Double = severity == .severe ? 0.5 : (severity == .moderate ? 0.7 : 0.85)

        switch WorkoutEngine.injuryKey(for: bodyPart) {
        case "neck":
            // Cervical injury: what provokes a radiculopathy is direct cervical
            // load, axial compression through the neck (bar on traps), and
            // jarring impact. Glenohumeral stress and single-leg stability are
            // NOT cervical loads — the old caps (shoulder ≤3, stability ≤4 at
            // moderate) blocked every bench press, row and split squat and
            // left only cable isolation work. Overhead/shrug/heavy-pull are
            // handled by pattern tokens + InjuryContraindicationGuard.
            switch severity {
            case .severe:
                return BiomechanicalCaps(cervicalLoad: 3, lumbarLoad: 10, axialCompression: 4,
                                         stabilityDemand: 7, impactLoad: 4, shoulderLoad: 6,
                                         balanceComplexity: 10)
            case .moderate:
                return BiomechanicalCaps(cervicalLoad: 4, lumbarLoad: 10, axialCompression: 5,
                                         stabilityDemand: 10, impactLoad: 6, shoulderLoad: 8,
                                         balanceComplexity: 10)
            case .mild:
                return BiomechanicalCaps(cervicalLoad: 6, lumbarLoad: 10, axialCompression: 7,
                                         stabilityDemand: 10, impactLoad: 8, shoulderLoad: 10,
                                         balanceComplexity: 10)
            }
        case "lower_back":
            // A mild back keeps training: the hinge token and the lumbar joint
            // cap already take the deadlift away, so these caps only remove
            // the heaviest spinal loading (lumbar 9+, axial 10) and jumping
            // (impact 8+); running (impact 7) stays. Moderate loses loaded
            // squats, bent rows and running; severe keeps only light,
            // supported work.
            switch severity {
            case .mild:
                return BiomechanicalCaps(cervicalLoad: 10, lumbarLoad: 8, axialCompression: 9,
                                         stabilityDemand: 10, impactLoad: 7, shoulderLoad: 10, balanceComplexity: 10)
            case .moderate:
                return BiomechanicalCaps(cervicalLoad: 10, lumbarLoad: 5, axialCompression: 6,
                                         stabilityDemand: 7, impactLoad: 5, shoulderLoad: 10, balanceComplexity: 10)
            case .severe:
                return BiomechanicalCaps(cervicalLoad: 10, lumbarLoad: 3, axialCompression: 4,
                                         stabilityDemand: 5, impactLoad: 3, shoulderLoad: 10, balanceComplexity: 10)
            }
        case "shoulder":
            return BiomechanicalCaps(
                cervicalLoad:      10,
                lumbarLoad:        10,
                axialCompression:  Int(Double(6) * severityMultiplier),
                stabilityDemand:   Int(Double(6) * severityMultiplier),
                impactLoad:        10,
                shoulderLoad:      Int(Double(severity == .severe ? 3 : 5) * severityMultiplier),
                balanceComplexity: Int(Double(7) * severityMultiplier)
            )
        case "knee", "ankle", "hip":
            // What a knee, ankle or hip injury cannot take is impact and
            // single-leg balance under load. Axial compression and
            // stability demand are whole-body scores (a deadlift scores 8
            // on axial compression through the spine, a standing curl 6 on
            // stability), so capping them here blocked every hinge and most
            // standing upper-body work for a sore knee. The joint-specific
            // compression and shear caps in `ExerciseFilterService.
            // jointBlocked` handle squats and lunges for these joints.
            let impact: Int = switch severity {
            case .severe: 2
            case .moderate: 4
            case .mild: 8
            }
            let balance: Int = switch severity {
            case .severe: 4
            case .moderate: 6
            case .mild: 10
            }
            return BiomechanicalCaps(
                cervicalLoad: 10, lumbarLoad: 10, axialCompression: 10, stabilityDemand: 10,
                impactLoad: impact, shoulderLoad: 10, balanceComplexity: balance
            )
        default:
            return BiomechanicalCaps.unrestricted
        }
    }
}

/// Per-joint stress ceilings used to hard-block exercises whose
/// biomechanical scores exceed the cap for an injured region.
struct BiomechanicalCaps {
    var cervicalLoad:      Int
    var lumbarLoad:        Int
    var axialCompression:  Int
    var stabilityDemand:   Int
    var impactLoad:        Int
    var shoulderLoad:      Int
    var balanceComplexity: Int

    static let unrestricted = BiomechanicalCaps(
        cervicalLoad: 10, lumbarLoad: 10, axialCompression: 10,
        stabilityDemand: 10, impactLoad: 10, shoulderLoad: 10,
        balanceComplexity: 10
    )

    /// True if any of the exercise's biomechanical scores exceed the cap.
    func isBlocked(_ exercise: Exercise) -> Bool {
        exercise.cervicalLoad      > cervicalLoad      ||
        exercise.lumbarLoad        > lumbarLoad        ||
        exercise.axialCompression  > axialCompression  ||
        exercise.stabilityDemand   > stabilityDemand   ||
        exercise.impactLoad        > impactLoad        ||
        exercise.shoulderLoad      > shoulderLoad      ||
        exercise.balanceComplexity > balanceComplexity
    }
}
