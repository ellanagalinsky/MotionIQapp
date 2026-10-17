import Foundation

/// Four-way classification of the exercise pool for an injured user:
/// rehab/prehab (always safe), safe (full-load), modified (use the
/// substitute with a reason), and blocked (no safe path available).
struct ClassifiedPool {
    /// Rehab, prehab, and mobility movements — always safe, intended to
    /// be programmed alongside the strength pool for an injured user.
    var rehabExercises: [Exercise]
    /// Exercises that pass every gate at full prescription.
    var safeExercises: [Exercise]
    /// Exercises that would be unsafe as-prescribed but have a Supabase
    /// modification rule. Tuple: (substitute exercise, reason text).
    var modifiedExercises: [(Exercise, String)]
    /// Exercises that fail a gate and have no modification — strip these
    /// entirely from the prescription.
    var blockedExercises: [Exercise]
}

/// Builds a `ClassifiedPool` for the user's current injuries using the
/// three-gate pipeline:
///
/// 1. **Biomechanical caps** (`BodyRegionImpactMap.biomechanicalCaps`) —
///    hard-block exercises whose joint stress scores exceed the cap for
///    the most restrictive active injury.
/// 2. **Movement pattern restriction** (`BodyRegionImpactMap.blockedPatterns`) —
///    block any exercise whose `movementPattern` is on the per-injury
///    blocked-tokens list at the injury's severity.
/// 3. **Supabase `contraindications`** — block on `moderate` or `severe`
///    rows matching the user's injuries.
///
/// At each gate, if a Supabase `modifications` row exists for the
/// exercise, it's pushed into `modifiedExercises` with a coaching reason
/// rather than dropped.
///
/// Rehab, prehab, mobility, and the `rehab` movement pattern always
/// route to `rehabExercises` — they're never blocked.
enum ExerciseClassifier {

    /// Classifies exercises into 4 pools based on user injuries.
    /// Does NOT remove exercises that are safe for uninjured regions.
    static func classifyExercises(
        exercises: [Exercise],
        injuries: [Injury],
        contraindications: [ContraindicationRow],
        modifications: [SupabaseModification]
    ) -> ClassifiedPool {

        guard !injuries.isEmpty else {
            return ClassifiedPool(
                rehabExercises:    exercises.filter { $0.isRehab || $0.isPrehab },
                safeExercises:     exercises.filter { !$0.isRehab && !$0.isPrehab },
                modifiedExercises: [],
                blockedExercises:  []
            )
        }

        let activeInjuries = injuries.filter { $0.isActive }

        // Build combined biomechanical caps from ALL injuries
        // (most restrictive injury wins per score)
        var caps = BiomechanicalCaps.unrestricted
        for injury in activeInjuries {
            let injuryCaps = BodyRegionImpactMap.biomechanicalCaps(
                for: injury.bodyPart,
                severity: injury.severity
            )
            caps = BiomechanicalCaps(
                cervicalLoad:      min(caps.cervicalLoad,      injuryCaps.cervicalLoad),
                lumbarLoad:        min(caps.lumbarLoad,        injuryCaps.lumbarLoad),
                axialCompression:  min(caps.axialCompression,  injuryCaps.axialCompression),
                stabilityDemand:   min(caps.stabilityDemand,   injuryCaps.stabilityDemand),
                impactLoad:        min(caps.impactLoad,        injuryCaps.impactLoad),
                shoulderLoad:      min(caps.shoulderLoad,      injuryCaps.shoulderLoad),
                balanceComplexity: min(caps.balanceComplexity, injuryCaps.balanceComplexity)
            )
        }

        // Build blocked movement patterns set
        var blockedPatterns: Set<String> = []
        for injury in activeInjuries {
            blockedPatterns.formUnion(
                BodyRegionImpactMap.blockedPatterns(
                    for: injury.bodyPart,
                    severity: injury.severity
                )
            )
        }

        // Build contraindications and modifications lookups
        let ciByExercise = Dictionary(grouping: contraindications) { $0.exerciseId }
        let modByExercise = Dictionary(grouping: modifications) {
            SupabaseService.stableUUID(from: $0.baseExerciseId).uuidString.lowercased()
        }

        var rehabPool:    [Exercise] = []
        var safePool:     [Exercise] = []
        var modifiedPool: [(Exercise, String)] = []
        var blockedPool:  [Exercise] = []

        for exercise in exercises {

            // Rehab/prehab/mobility always goes to rehab pool — always safe
            if exercise.isRehab || exercise.isPrehab
                || exercise.pattern == .mobility
                || exercise.pattern == .rehab {
                rehabPool.append(exercise)
                continue
            }

            let exerciseKey = exercise.id.uuidString.lowercased()

            // GATE 1: Biomechanical caps
            if caps.isBlocked(exercise) {
                if let mod = modByExercise[exerciseKey]?.first {
                    modifiedPool.append((exercise, modificationReason(mod, fallback: "Modify for injury")))
                } else {
                    blockedPool.append(exercise)
                }
                continue
            }

            // GATE 2: Movement pattern restriction
            let pattern = exercise.movementPattern.lowercased()
            if blockedPatterns.contains(pattern) {
                if let mod = modByExercise[exerciseKey]?.first {
                    modifiedPool.append((exercise, modificationReason(mod, fallback: "Use modified variant")))
                } else {
                    blockedPool.append(exercise)
                }
                continue
            }

            // GATE 3: Contraindications table
            let matchingCIs = (ciByExercise[exerciseKey] ?? []).filter { ci in
                activeInjuries.contains { injury in
                    ci.injuryId.contains(WorkoutEngine.injuryKey(for: injury.bodyPart))
                }
            }

            let maxSeverity = matchingCIs.compactMap { ci -> Int? in
                switch ci.minSeverity?.lowercased() {
                case "severe":   return 3
                case "moderate": return 2
                case "mild":     return 1
                default:         return nil
                }
            }.max() ?? 0

            switch maxSeverity {
            case 3:
                if let mod = modByExercise[exerciseKey]?.first {
                    modifiedPool.append((exercise, modificationReason(mod, fallback: "Use safer variant")))
                } else {
                    blockedPool.append(exercise)
                }
            case 2:
                if let mod = modByExercise[exerciseKey]?.first {
                    modifiedPool.append((exercise, modificationReason(mod, fallback: "Reduce load/ROM")))
                } else {
                    blockedPool.append(exercise)
                }
            default:
                // Mild or no contraindication → safe pool
                safePool.append(exercise)
            }
        }

        return ClassifiedPool(
            rehabExercises:    rehabPool,
            safeExercises:     safePool,
            modifiedExercises: modifiedPool,
            blockedExercises:  blockedPool
        )
    }

    /// Coaching text shown next to a modified exercise. Prefers the named
    /// modification, then falls back to its description, then a generic
    /// per-gate label.
    private static func modificationReason(_ mod: SupabaseModification, fallback: String) -> String {
        if !mod.modificationName.isEmpty { return mod.modificationName }
        if let desc = mod.description, !desc.isEmpty { return desc }
        return fallback
    }
}
