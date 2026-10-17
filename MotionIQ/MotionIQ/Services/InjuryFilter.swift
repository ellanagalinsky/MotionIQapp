import Foundation

/// Describes a named injury condition with its associated body region,
/// default severity, and the specific contraindication keywords and
/// injury tags that make certain exercises unsafe.
struct InjuryProfile: Identifiable, Hashable {
    let id: String
    let name: String
    let bodyPart: BodyPart
    let defaultSeverity: Severity
    /// Lowercase contraindication keywords to match against exercise contraindications.
    let contraindicationKeywords: [String]
    /// Injury tags from exercise_data.json that should be excluded.
    let restrictedTags: [String]
    /// Additional movement patterns that should be avoided entirely.
    let restrictedPatterns: [MovementPattern]
    /// Optional link to injury_catalog.catalog_id for protocol lookups.
    var catalogId: String? = nil
}

/// The result of running an exercise pool through the injury filter.
/// Separates exercises into safe, removed (contraindicated), and
/// provides alternatives for each removed exercise.
struct InjuryFilterResult {
    let safeExercises: [Exercise]
    let removedExercises: [Exercise]
    /// Maps each removed exercise ID to its safe alternatives
    /// (same pattern + overlapping muscles, but not contraindicated).
    let alternatives: [UUID: [Exercise]]
    /// The active injuries that were applied.
    let appliedInjuries: [Injury]

    /// The total number of removed exercises.
    var removedCount: Int { removedExercises.count }

    /// All alternatives flattened, deduplicated.
    var allAlternatives: [Exercise] {
        let all = alternatives.values.flatMap { $0 }
        var seen: Set<UUID> = []
        return all.filter { seen.insert($0.id).inserted }
    }
}

/// Injury-aware exercise filtering that maps named injury conditions
/// to specific contraindications, removes unsafe exercises, and
/// suggests safe replacements.
enum InjuryFilter {

    // MARK: - Named Injury Profiles

    /// Predefined injury profiles for common conditions. Each profile
    /// captures the body region, relevant contraindication keywords,
    /// restricted injury tags, and restricted movement patterns.
    static let profiles: [InjuryProfile] = [
        // Hip
        InjuryProfile(
            id: "hip_labrum_tear",
            name: "Hip Labrum Tear",
            bodyPart: .hipLeft,
            defaultSeverity: .severe,
            contraindicationKeywords: ["hip impingement", "hip labral", "groin"],
            restrictedTags: ["deep_hip_flexion", "rotation", "pivoting", "impact_high"],
            restrictedPatterns: [.squat, .lunge]
        ),
        InjuryProfile(
            id: "hip_flexor_strain",
            name: "Hip Flexor Strain",
            bodyPart: .hipLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["hip flexor", "hip impingement", "groin"],
            restrictedTags: ["deep_hip_flexion", "jumping", "running"],
            restrictedPatterns: [.lunge]
        ),
        InjuryProfile(
            id: "hip_impingement",
            name: "Hip Impingement (FAI)",
            bodyPart: .hipLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["hip impingement", "hip labral"],
            restrictedTags: ["deep_hip_flexion", "rotation", "pivoting"],
            restrictedPatterns: [.squat]
        ),

        // Knee
        InjuryProfile(
            id: "acl_tear",
            name: "ACL Tear / Reconstruction",
            bodyPart: .kneeLeft,
            defaultSeverity: .severe,
            contraindicationKeywords: ["acl", "knee pain", "patellar"],
            restrictedTags: ["deep_knee_flexion", "jumping", "pivoting", "single_leg_instability", "impact_high"],
            restrictedPatterns: [.squat, .lunge]
        ),
        InjuryProfile(
            id: "meniscus_tear",
            name: "Meniscus Tear",
            bodyPart: .kneeLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["knee pain", "patellar"],
            restrictedTags: ["deep_knee_flexion", "pivoting", "impact_high"],
            restrictedPatterns: [.squat]
        ),
        InjuryProfile(
            id: "patellar_tendinopathy",
            name: "Patellar Tendinopathy",
            bodyPart: .kneeLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["knee pain", "patellar tendinopathy"],
            restrictedTags: ["deep_knee_flexion", "jumping", "impact_high"],
            restrictedPatterns: []
        ),

        // Shoulder
        InjuryProfile(
            id: "rotator_cuff_tear",
            name: "Rotator Cuff Tear",
            bodyPart: .shoulderLeft,
            defaultSeverity: .severe,
            contraindicationKeywords: ["rotator cuff", "shoulder injury", "shoulder impingement", "ac joint"],
            restrictedTags: ["overhead_press", "overhead_load", "wide_grip_press", "deep_press", "jerky_movements"],
            restrictedPatterns: [.push]
        ),
        InjuryProfile(
            id: "shoulder_impingement",
            name: "Shoulder Impingement",
            bodyPart: .shoulderLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["shoulder impingement", "shoulder injury", "ac joint"],
            restrictedTags: ["overhead_press", "overhead_load", "wide_grip_press"],
            restrictedPatterns: []
        ),
        InjuryProfile(
            id: "shoulder_dislocation",
            name: "Shoulder Instability / Dislocation",
            bodyPart: .shoulderLeft,
            defaultSeverity: .severe,
            contraindicationKeywords: ["shoulder instability", "shoulder injury", "shoulder dislocation"],
            restrictedTags: ["overhead_press", "overhead_load", "wide_grip_press", "deep_press", "jerky_movements"],
            restrictedPatterns: [.push, .pull]
        ),

        // Lower Back
        InjuryProfile(
            id: "herniated_disc",
            name: "Herniated / Bulging Disc",
            bodyPart: .lowerBack,
            defaultSeverity: .severe,
            contraindicationKeywords: ["lumbar disc", "lower back pain", "lumbar instability", "sacroiliac"],
            restrictedTags: ["spinal_load_high", "axial_load", "flexion_under_load", "heavy_pull", "loaded_extension", "rotation"],
            restrictedPatterns: [.hinge]
        ),
        InjuryProfile(
            id: "lower_back_strain",
            name: "Lower Back Strain",
            bodyPart: .lowerBack,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["lower back pain", "lower back issues"],
            restrictedTags: ["spinal_load_high", "axial_load", "flexion_under_load"],
            restrictedPatterns: []
        ),
        InjuryProfile(
            id: "sciatica",
            name: "Sciatica",
            bodyPart: .lowerBack,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["lumbar disc", "lower back pain", "sacroiliac"],
            restrictedTags: ["spinal_load_high", "flexion_under_load", "loaded_extension"],
            restrictedPatterns: [.hinge]
        ),

        // Ankle / Foot
        InjuryProfile(
            id: "ankle_sprain",
            name: "Ankle Sprain",
            bodyPart: .ankleFootLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["achilles", "ankle", "balance issues"],
            restrictedTags: ["jumping", "impact_high", "pivoting", "single_leg_instability", "running"],
            restrictedPatterns: [.lunge]
        ),
        InjuryProfile(
            id: "foot_fracture",
            name: "Foot / Metatarsal Fracture",
            bodyPart: .ankleFootLeft,
            defaultSeverity: .severe,
            contraindicationKeywords: ["achilles", "ankle", "balance issues"],
            restrictedTags: ["jumping", "impact_high", "pivoting", "single_leg_instability", "running"],
            restrictedPatterns: [.squat, .lunge, .hinge]
        ),
        InjuryProfile(
            id: "achilles_tendinopathy",
            name: "Achilles Tendinopathy",
            bodyPart: .ankleFootLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["achilles", "ankle"],
            restrictedTags: ["jumping", "impact_high", "running"],
            restrictedPatterns: []
        ),
        InjuryProfile(
            id: "plantar_fasciitis",
            name: "Plantar Fasciitis",
            bodyPart: .ankleFootLeft,
            defaultSeverity: .mild,
            contraindicationKeywords: ["achilles", "ankle"],
            restrictedTags: ["jumping", "impact_high", "running"],
            restrictedPatterns: []
        ),

        // Elbow / Wrist
        InjuryProfile(
            id: "tennis_elbow",
            name: "Tennis Elbow (Lateral Epicondylitis)",
            bodyPart: .elbowLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["elbow pain", "elbow tendinopathy", "elbow hyperextension"],
            restrictedTags: ["heavy_pull", "overextension", "overhead_press"],
            restrictedPatterns: [.pull]
        ),
        InjuryProfile(
            id: "golfers_elbow",
            name: "Golfer's Elbow (Medial Epicondylitis)",
            bodyPart: .elbowLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["elbow pain", "elbow tendinopathy", "grip issues"],
            restrictedTags: ["heavy_pull", "overextension"],
            restrictedPatterns: [.pull]
        ),
        InjuryProfile(
            id: "wrist_sprain",
            name: "Wrist Sprain",
            bodyPart: .wristHandLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["wrist pain", "wrist mobility"],
            restrictedTags: ["front_rack", "overhead_load", "deep_press"],
            restrictedPatterns: []
        ),

        // Hamstring / Leg
        InjuryProfile(
            id: "hamstring_tear",
            name: "Hamstring Tear / Strain",
            bodyPart: .upperLegLeft,
            defaultSeverity: .severe,
            contraindicationKeywords: ["hamstring tear", "hamstring", "acute hamstring"],
            restrictedTags: ["deep_knee_flexion", "jumping", "impact_high", "single_leg_instability"],
            restrictedPatterns: [.hinge, .lunge]
        ),
        InjuryProfile(
            id: "quad_strain",
            name: "Quadriceps Strain",
            bodyPart: .upperLegLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["knee pain", "patellar"],
            restrictedTags: ["deep_knee_flexion", "jumping", "impact_high"],
            restrictedPatterns: [.squat, .lunge]
        ),
        InjuryProfile(
            id: "shin_splints",
            name: "Shin Splints",
            bodyPart: .lowerLegLeft,
            defaultSeverity: .mild,
            contraindicationKeywords: ["shin splints", "achilles"],
            restrictedTags: ["jumping", "impact_high", "running"],
            restrictedPatterns: []
        ),

        // Cervical Spine Left
        InjuryProfile(
            id: "cervical_spine_left",
            name: "Left Cervical Spine Strain",
            bodyPart: .cervicalSpineLeft,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["neck pain", "neck issues", "neck injury", "cervical disc"],
            restrictedTags: ["axial_load", "overhead_load", "spinal_load_high", "jerky_movements"],
            restrictedPatterns: []
        ),

        // Cervical Spine Right
        InjuryProfile(
            id: "cervical_spine_right",
            name: "Right Cervical Spine Strain",
            bodyPart: .cervicalSpineRight,
            defaultSeverity: .moderate,
            contraindicationKeywords: ["neck pain", "neck issues", "neck injury", "cervical disc"],
            restrictedTags: ["axial_load", "overhead_load", "spinal_load_high", "jerky_movements"],
            restrictedPatterns: []
        ),

        // Chest
        InjuryProfile(
            id: "pec_strain",
            name: "Pec Strain / Tear",
            bodyPart: .chest,
            defaultSeverity: .severe,
            contraindicationKeywords: ["shoulder injury", "shoulder impingement"],
            restrictedTags: ["deep_press", "wide_grip_press", "overhead_load"],
            restrictedPatterns: [.push]
        ),
    ]

    /// Profiles grouped by body region key for quick lookup.
    static let profilesByRegion: [String: [InjuryProfile]] = {
        var map: [String: [InjuryProfile]] = [:]
        for profile in profiles {
            let key = WorkoutEngine.injuryKey(for: profile.bodyPart)
            map[key, default: []].append(profile)
        }
        return map
    }()

    /// Find profiles that match a given BodyPart.
    static func profiles(for bodyPart: BodyPart) -> [InjuryProfile] {
        let key = WorkoutEngine.injuryKey(for: bodyPart)
        return profilesByRegion[key] ?? []
    }

    // MARK: - Filtering

    /// Filters exercises against a set of active injuries, returning a complete
    /// result with safe exercises, removed exercises, and alternatives.
    ///
    /// The filter applies three layers:
    /// 1. **Injury tags**: Checks exercise `injuryTags` against the combined
    ///    restricted tags from all active injuries and their profiles.
    /// 2. **Contraindication keywords**: Checks exercise `contraindications`
    ///    for substring matches against injury profile keywords.
    /// 3. **Movement pattern restrictions**: For severe injuries, entire
    ///    movement patterns can be blocked.
    ///
    /// Severity modulates strictness:
    /// - **Severe**: All three layers active, patterns fully blocked.
    /// - **Moderate**: Tags and contraindications active, patterns only for
    ///   compound movements.
    /// - **Mild**: Only direct tag matches and exact contraindication matches.
    static func filter(
        exercises: [Exercise],
        injuries: [Injury]
    ) -> InjuryFilterResult {
        let log = FilterDebugLog()
        log.header("InjuryFilter.filter")
        log.line("Total exercises: \(exercises.count)")
        log.line("Injuries passed: \(injuries.count)")

        let activeInjuries = injuries.filter(\.isActive)
        log.line("Active injuries: \(activeInjuries.count)")

        guard !activeInjuries.isEmpty else {
            log.line("No active injuries — returning all exercises")
            log.footer()
            return InjuryFilterResult(
                safeExercises: exercises,
                removedExercises: [],
                alternatives: [:],
                appliedInjuries: []
            )
        }

        for injury in activeInjuries {
            log.line("  - \(injury.bodyPart.displayName) (\(injury.severity.displayName)): \(injury.name)")
        }

        // Build combined restriction sets from all active injuries
        var allRestrictedTags: Set<String> = []
        var allContraindicationKeywords: Set<String> = []
        var severePatterns: Set<MovementPattern> = []
        var moderatePatterns: Set<MovementPattern> = []

        for injury in activeInjuries {
            // From WorkoutEngine's base rules
            let baseKey = WorkoutEngine.injuryKey(for: injury.bodyPart)
            if let baseTags = WorkoutEngine.injuryRules[baseKey] {
                allRestrictedTags.formUnion(baseTags)
            }

            // From matching named profile (if the injury name matches)
            let matchingProfile = findProfile(for: injury)
            if let profile = matchingProfile {
                allRestrictedTags.formUnion(profile.restrictedTags)
                allContraindicationKeywords.formUnion(
                    profile.contraindicationKeywords.map { $0.lowercased() }
                )
                switch injury.severity {
                case .severe:
                    severePatterns.formUnion(profile.restrictedPatterns)
                case .moderate:
                    moderatePatterns.formUnion(profile.restrictedPatterns)
                case .mild:
                    break
                }
                log.line("  Matched profile: \(profile.name) for \(injury.name)")
            } else {
                log.line("  No named profile matched for \(injury.name)")
            }

            // Always add the base region term for contraindication matching
            let term = baseKey.replacingOccurrences(of: "_", with: " ").lowercased()
            allContraindicationKeywords.insert(term)
        }

        log.line("Restricted tags: \(allRestrictedTags.sorted())")
        log.line("Contraindication keywords: \(allContraindicationKeywords.sorted())")
        log.line("Severe pattern restrictions: \(severePatterns.map(\.displayName))")
        log.line("Moderate pattern restrictions: \(moderatePatterns.map(\.displayName))")

        var safe: [Exercise] = []
        var removed: [Exercise] = []
        var removalReasons: [(exercise: Exercise, reason: String)] = []

        for exercise in exercises {
            // Never remove rehab/prehab/mobility exercises — they are specifically
            // designed for injury recovery and rehabilitation.
            if exercise.isRehab || exercise.isPrehab
                || exercise.pattern == .mobility || exercise.pattern == .rehab {
                safe.append(exercise)
                continue
            }

            let reason = unsafeReason(
                exercise,
                restrictedTags: allRestrictedTags,
                contraindicationKeywords: allContraindicationKeywords,
                severePatterns: severePatterns,
                moderatePatterns: moderatePatterns
            )
            if let reason {
                removed.append(exercise)
                removalReasons.append((exercise, reason))
            } else {
                safe.append(exercise)
            }
        }

        log.subheader("Removal summary")
        // Count by category
        let tagRemovals = removalReasons.filter { $0.reason.hasPrefix("restricted tag") }.count
        let contraRemovals = removalReasons.filter { $0.reason.hasPrefix("contraindication keyword") }.count
        let severePatternRemovals = removalReasons.filter { $0.reason.hasPrefix("severe pattern") }.count
        let moderatePatternRemovals = removalReasons.filter { $0.reason.hasPrefix("moderate pattern") }.count
        log.line("Removed by restricted injury tags: \(tagRemovals)")
        log.line("Removed by contraindication keywords: \(contraRemovals)")
        log.line("Removed by severe pattern restriction: \(severePatternRemovals)")
        log.line("Removed by moderate pattern restriction: \(moderatePatternRemovals)")
        log.line("Total removed: \(removed.count)")
        log.line("Safe remaining: \(safe.count)")

        // Log first 10 removed exercises with reasons
        if !removalReasons.isEmpty {
            log.subheader("Removed exercises (first 10)")
            for (i, entry) in removalReasons.prefix(10).enumerated() {
                log.line("  \(i + 1). \(entry.exercise.name) — \(entry.reason)")
            }
            if removalReasons.count > 10 {
                log.line("  ... and \(removalReasons.count - 10) more")
            }
        }

        // Build alternatives for each removed exercise
        var alternatives: [UUID: [Exercise]] = [:]
        for exercise in removed {
            alternatives[exercise.id] = findAlternatives(
                for: exercise,
                from: safe
            )
        }

        log.line("Alternatives found for \(alternatives.filter { !$0.value.isEmpty }.count) of \(removed.count) removed exercises")
        log.footer()

        return InjuryFilterResult(
            safeExercises: safe,
            removedExercises: removed,
            alternatives: alternatives,
            appliedInjuries: activeInjuries
        )
    }

    // MARK: - Alternative Finding

    /// Finds safe alternatives for a contraindicated exercise.
    /// Prioritizes exercises that:
    /// 1. Share the same movement pattern
    /// 2. Target overlapping primary muscle groups
    /// 3. Have similar or lower difficulty
    /// 4. Are rehab/prehab exercises for the affected area
    static func findAlternatives(
        for exercise: Exercise,
        from safePool: [Exercise],
        maxCount: Int = 3
    ) -> [Exercise] {
        let targetMuscles = Set(exercise.primaryMuscleGroups)
        let targetPattern = exercise.pattern

        let scored: [(Exercise, Int)] = safePool.compactMap { candidate in
            guard candidate.id != exercise.id else { return nil }
            var score = 0

            // Must have at least one overlapping muscle group to be relevant
            let overlap = Set(candidate.primaryMuscleGroups).intersection(targetMuscles)
            let secondaryOverlap = Set(candidate.secondaryMuscleGroups).intersection(targetMuscles)
            let totalOverlap = overlap.union(secondaryOverlap)
            guard !totalOverlap.isEmpty else { return nil }

            // Same movement pattern: +3
            if candidate.pattern == targetPattern {
                score += 3
            }

            // Overlapping primary muscles: +3 per overlap
            score += overlap.count * 3

            // Overlapping secondary muscles: +1 per overlap
            score += secondaryOverlap.count

            // Rehab/prehab for affected area: +2
            if candidate.isRehab || candidate.isPrehab {
                score += 2
            }

            // Lower or equal difficulty: +1
            if difficultyRank(candidate.difficulty) <= difficultyRank(exercise.difficulty) {
                score += 1
            }

            return (candidate, score)
        }

        return scored
            .sorted { $0.1 > $1.1 }
            .prefix(maxCount)
            .map(\.0)
    }

    // MARK: - Private

    /// Returns the reason an exercise is unsafe, or nil if safe.
    /// Used for debug logging only — mirrors `isExerciseUnsafe` logic.
    private static func unsafeReason(
        _ exercise: Exercise,
        restrictedTags: Set<String>,
        contraindicationKeywords: Set<String>,
        severePatterns: Set<MovementPattern>,
        moderatePatterns: Set<MovementPattern>
    ) -> String? {
        if let tag = exercise.injuryTags.first(where: { restrictedTags.contains($0) }) {
            return "restricted tag: \(tag)"
        }
        let lowerContras = exercise.contraindications.map { $0.lowercased() }
        for keyword in contraindicationKeywords {
            if lowerContras.contains(where: { $0.contains(keyword) }) {
                return "contraindication keyword: \(keyword)"
            }
        }
        if severePatterns.contains(exercise.pattern) {
            return "severe pattern restriction: \(exercise.pattern.displayName)"
        }
        if moderatePatterns.contains(exercise.pattern) && exercise.isCompound {
            return "moderate pattern restriction: \(exercise.pattern.displayName) (compound)"
        }
        return nil
    }

    private static func isExerciseUnsafe(
        _ exercise: Exercise,
        restrictedTags: Set<String>,
        contraindicationKeywords: Set<String>,
        severePatterns: Set<MovementPattern>,
        moderatePatterns: Set<MovementPattern>
    ) -> Bool {
        // 1. Check injury tags
        if exercise.injuryTags.contains(where: { restrictedTags.contains($0) }) {
            return true
        }

        // 2. Check contraindication keywords
        let lowerContras = exercise.contraindications.map { $0.lowercased() }
        for keyword in contraindicationKeywords {
            if lowerContras.contains(where: { $0.contains(keyword) }) {
                return true
            }
        }

        // 3. Check severe pattern restrictions (blocks everything in that pattern)
        if severePatterns.contains(exercise.pattern) {
            return true
        }

        // 4. Check moderate pattern restrictions (blocks only compound movements)
        if moderatePatterns.contains(exercise.pattern) && exercise.isCompound {
            return true
        }

        return false
    }

    /// Match an Injury to the best InjuryProfile by name similarity.
    static func findProfile(for injury: Injury) -> InjuryProfile? {
        let regionProfiles = profiles(for: injury.bodyPart)
        guard !regionProfiles.isEmpty else { return nil }

        let injuryName = injury.name.lowercased()

        // Exact id match
        if let exact = regionProfiles.first(where: { injuryName.contains($0.id.replacingOccurrences(of: "_", with: " ")) }) {
            return exact
        }

        // Fuzzy match on profile name
        if let nameMatch = regionProfiles.first(where: { profile in
            let profileWords = profile.name.lowercased().split(separator: " ")
            let matchCount = profileWords.filter { injuryName.contains($0) }.count
            return matchCount >= 2 || injuryName.contains(profile.name.lowercased())
        }) {
            return nameMatch
        }

        // Fall back to first profile for that region (generic)
        return regionProfiles.first
    }

    private static func difficultyRank(_ difficulty: String) -> Int {
        switch difficulty.lowercased() {
        case "beginner":     return 1
        case "intermediate": return 2
        case "advanced":     return 3
        case "elite":        return 4
        default:             return 2
        }
    }
}
