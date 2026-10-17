import Foundation

/// Minimum-viable in-memory exercise pool used as a safety net when
/// Supabase is unreachable (simulator network glitches, airplane mode,
/// captive portals, etc.). NOT a replacement for the live database —
/// just ~36 well-distributed exercises across every movement pattern so
/// the body map and generator can still produce a workable session.
///
/// The pool is intentionally curated, not auto-generated, so each entry
/// has correct primary muscle, equipment, and a sane biomechanical
/// profile. Supabase remains the source of truth when reachable.
enum OfflineExerciseSeed {

    /// All ~36 fallback exercises across push / pull / squat / hinge /
    /// lunge / core / rotation / carry / gait / mobility / rehab.
    static let all: [Exercise] = pushExercises
        + pullExercises
        + squatExercises
        + hingeExercises
        + lungeExercises
        + coreExercises
        + rotationCarryExercises
        + mobilityExercises
        + rehabExercises

    // MARK: - Push

    private static let pushExercises: [Exercise] = [
        Exercise(
            name: "Barbell Bench Press",
            category: "Upper Body", movementPattern: "push",
            movementTags: ["compound", "horizontal-push"],
            primaryMuscles: ["Pectorals"], secondaryMuscles: ["Triceps", "Anterior Deltoid"],
            equipment: ["Barbell", "Bench"], difficulty: "Intermediate",
            shoulderLoad: 5
        ),
        Exercise(
            name: "Push-Up",
            category: "Upper Body", movementPattern: "push",
            movementTags: ["compound", "bodyweight", "horizontal-push"],
            primaryMuscles: ["Pectorals"], secondaryMuscles: ["Triceps", "Core"],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            shoulderLoad: 3
        ),
        Exercise(
            name: "Overhead Press",
            category: "Upper Body", movementPattern: "push",
            movementTags: ["compound", "overhead"],
            primaryMuscles: ["Anterior Deltoid"], secondaryMuscles: ["Triceps", "Upper Traps"],
            equipment: ["Barbell"], difficulty: "Intermediate",
            cervicalLoad: 4, shoulderLoad: 8
        ),
        Exercise(
            name: "Dumbbell Shoulder Press",
            category: "Upper Body", movementPattern: "push",
            movementTags: ["compound", "overhead"],
            primaryMuscles: ["Anterior Deltoid"], secondaryMuscles: ["Triceps"],
            equipment: ["Dumbbells"], difficulty: "Beginner",
            cervicalLoad: 3, shoulderLoad: 6
        )
    ]

    // MARK: - Pull

    private static let pullExercises: [Exercise] = [
        Exercise(
            name: "Pull-Up",
            category: "Upper Body", movementPattern: "pull",
            movementTags: ["compound", "bodyweight", "vertical-pull"],
            primaryMuscles: ["Lats"], secondaryMuscles: ["Biceps", "Rear Deltoid"],
            equipment: ["Pull-Up Bar"], difficulty: "Intermediate",
            shoulderLoad: 5
        ),
        Exercise(
            name: "Bent-Over Barbell Row",
            category: "Upper Body", movementPattern: "pull",
            movementTags: ["compound", "horizontal-pull"],
            primaryMuscles: ["Lats"], secondaryMuscles: ["Rhomboids", "Biceps"],
            equipment: ["Barbell"], difficulty: "Intermediate",
            spinalLoad: "High",
            lumbarLoad: 6
        ),
        Exercise(
            name: "Seated Cable Row",
            category: "Upper Body", movementPattern: "pull",
            movementTags: ["compound", "horizontal-pull"],
            primaryMuscles: ["Lats"], secondaryMuscles: ["Rhomboids", "Biceps"],
            equipment: ["Cable Machine"], difficulty: "Beginner",
            lumbarLoad: 3
        ),
        Exercise(
            name: "Lat Pulldown",
            category: "Upper Body", movementPattern: "pull",
            movementTags: ["compound", "vertical-pull"],
            primaryMuscles: ["Lats"], secondaryMuscles: ["Biceps"],
            equipment: ["Cable Machine"], difficulty: "Beginner",
            shoulderLoad: 3
        ),
        Exercise(
            name: "Dumbbell Row",
            category: "Upper Body", movementPattern: "pull",
            movementTags: ["compound", "horizontal-pull"],
            primaryMuscles: ["Lats"], secondaryMuscles: ["Biceps", "Rear Deltoid"],
            equipment: ["Dumbbell", "Bench"], difficulty: "Beginner",
            unilateral: true
        )
    ]

    // MARK: - Squat

    private static let squatExercises: [Exercise] = [
        Exercise(
            name: "Back Squat",
            category: "Lower Body", movementPattern: "squat",
            movementTags: ["compound"],
            primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes", "Hamstrings"],
            equipment: ["Barbell", "Rack"], difficulty: "Intermediate",
            spinalLoad: "High",
            lumbarLoad: 6, axialCompression: 8
        ),
        Exercise(
            name: "Goblet Squat",
            category: "Lower Body", movementPattern: "squat",
            movementTags: ["compound"],
            primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes", "Core"],
            equipment: ["Dumbbell", "Kettlebell"], difficulty: "Beginner",
            axialCompression: 4
        ),
        Exercise(
            name: "Bodyweight Squat",
            category: "Lower Body", movementPattern: "squat",
            movementTags: ["bodyweight"],
            primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes"],
            equipment: ["Bodyweight"], difficulty: "Beginner"
        ),
        Exercise(
            name: "Leg Press",
            category: "Lower Body", movementPattern: "squat",
            movementTags: ["compound", "machine"],
            primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes"],
            equipment: ["Leg Press Machine"], difficulty: "Beginner"
        )
    ]

    // MARK: - Hinge

    private static let hingeExercises: [Exercise] = [
        Exercise(
            name: "Conventional Deadlift",
            category: "Lower Body", movementPattern: "hinge",
            movementTags: ["compound"],
            primaryMuscles: ["Hamstrings"], secondaryMuscles: ["Glutes", "Erectors", "Lats"],
            equipment: ["Barbell"], difficulty: "Advanced",
            spinalLoad: "High",
            lumbarLoad: 9, axialCompression: 7
        ),
        Exercise(
            name: "Romanian Deadlift",
            category: "Lower Body", movementPattern: "hinge",
            movementTags: ["compound"],
            primaryMuscles: ["Hamstrings"], secondaryMuscles: ["Glutes", "Erectors"],
            equipment: ["Barbell"], difficulty: "Intermediate",
            spinalLoad: "High",
            lumbarLoad: 7
        ),
        Exercise(
            name: "Kettlebell Swing",
            category: "Full Body", movementPattern: "hinge",
            movementTags: ["compound", "power"],
            primaryMuscles: ["Glutes"], secondaryMuscles: ["Hamstrings", "Core"],
            equipment: ["Kettlebell"], difficulty: "Intermediate",
            lumbarLoad: 5, impactLoad: 3
        ),
        Exercise(
            name: "Hip Thrust",
            category: "Lower Body", movementPattern: "hinge",
            movementTags: ["compound"],
            primaryMuscles: ["Glutes"], secondaryMuscles: ["Hamstrings"],
            equipment: ["Barbell", "Bench"], difficulty: "Beginner",
            lumbarLoad: 3
        )
    ]

    // MARK: - Lunge

    private static let lungeExercises: [Exercise] = [
        Exercise(
            name: "Walking Lunge",
            category: "Lower Body", movementPattern: "lunge",
            movementTags: ["compound", "dynamic"],
            primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes", "Hamstrings"],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            unilateral: true
        ),
        Exercise(
            name: "Bulgarian Split Squat",
            category: "Lower Body", movementPattern: "lunge",
            movementTags: ["compound"],
            primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes"],
            equipment: ["Dumbbells", "Bench"], difficulty: "Intermediate",
            unilateral: true, balanceComplexity: 6
        ),
        Exercise(
            name: "Reverse Lunge",
            category: "Lower Body", movementPattern: "lunge",
            movementTags: ["compound"],
            primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes"],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            unilateral: true
        )
    ]

    // MARK: - Core

    private static let coreExercises: [Exercise] = [
        Exercise(
            name: "Plank",
            category: "Core", movementPattern: "core",
            movementTags: ["isometric", "anti-extension"],
            primaryMuscles: ["Transverse Abdominis"], secondaryMuscles: ["Glutes"],
            equipment: ["Bodyweight"], difficulty: "Beginner"
        ),
        Exercise(
            name: "Dead Bug",
            category: "Core", movementPattern: "core",
            movementTags: ["anti-extension", "coordination"],
            primaryMuscles: ["Transverse Abdominis"], secondaryMuscles: ["Hip Flexors"],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            isPrehab: true
        ),
        Exercise(
            name: "Side Plank",
            category: "Core", movementPattern: "core",
            movementTags: ["isometric", "anti-lateral-flexion"],
            primaryMuscles: ["Obliques"], secondaryMuscles: ["Glute Medius"],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            unilateral: true
        ),
        Exercise(
            name: "Hanging Leg Raise",
            category: "Core", movementPattern: "core",
            movementTags: ["dynamic"],
            primaryMuscles: ["Rectus Abdominis"], secondaryMuscles: ["Hip Flexors"],
            equipment: ["Pull-Up Bar"], difficulty: "Intermediate",
            shoulderLoad: 3
        )
    ]

    // MARK: - Rotation / Anti-rotation / Carry / Gait

    private static let rotationCarryExercises: [Exercise] = [
        Exercise(
            name: "Pallof Press",
            category: "Core", movementPattern: "anti-rotation",
            movementTags: ["isometric"],
            primaryMuscles: ["Obliques"], secondaryMuscles: ["Core"],
            equipment: ["Cable Machine"], difficulty: "Beginner",
            isPrehab: true
        ),
        Exercise(
            name: "Cable Woodchop",
            category: "Core", movementPattern: "rotation",
            movementTags: ["dynamic"],
            primaryMuscles: ["Obliques"], secondaryMuscles: ["Core"],
            equipment: ["Cable Machine"], difficulty: "Intermediate"
        ),
        Exercise(
            name: "Farmer Carry",
            category: "Full Body", movementPattern: "carry",
            movementTags: ["compound"],
            primaryMuscles: ["Traps"], secondaryMuscles: ["Forearms", "Core"],
            equipment: ["Dumbbells", "Kettlebells"], difficulty: "Beginner",
            cervicalLoad: 4, axialCompression: 4
        ),
        Exercise(
            name: "Treadmill Walk",
            category: "Cardio", movementPattern: "gait_locomotion",
            movementTags: ["low-impact"],
            primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes", "Calves"],
            equipment: ["Treadmill"], difficulty: "Beginner",
            impactLoad: 2
        )
    ]

    // MARK: - Mobility & Prehab

    private static let mobilityExercises: [Exercise] = [
        Exercise(
            name: "Cat-Cow",
            category: "Mobility", movementPattern: "mobility",
            movementTags: ["spinal", "warm-up"],
            primaryMuscles: ["Spinal Extensors"], secondaryMuscles: [],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            isPrehab: true
        ),
        Exercise(
            name: "Hip Flexor Stretch",
            category: "Mobility", movementPattern: "mobility",
            movementTags: ["static-stretch"],
            primaryMuscles: ["Hip Flexors"], secondaryMuscles: [],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            isPrehab: true
        ),
        Exercise(
            name: "World's Greatest Stretch",
            category: "Mobility", movementPattern: "mobility",
            movementTags: ["dynamic", "warm-up"],
            primaryMuscles: ["Hip Flexors"], secondaryMuscles: ["T-Spine"],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            isPrehab: true
        )
    ]

    // MARK: - Rehab

    private static let rehabExercises: [Exercise] = [
        Exercise(
            name: "Band Pull-Apart",
            category: "Rehab", movementPattern: "rehab",
            movementTags: ["activation", "shoulder"],
            primaryMuscles: ["Posterior Deltoid"], secondaryMuscles: ["Rhomboids", "Rotator Cuff"],
            equipment: ["Resistance Band"], difficulty: "Beginner",
            isRehab: true, isPrehab: true
        ),
        Exercise(
            name: "External Rotation with Band",
            category: "Rehab", movementPattern: "rehab",
            movementTags: ["activation", "rotator-cuff"],
            primaryMuscles: ["Infraspinatus"], secondaryMuscles: ["Teres Minor"],
            equipment: ["Resistance Band"], difficulty: "Beginner",
            unilateral: true,
            isRehab: true, isPrehab: true
        ),
        Exercise(
            name: "Bird Dog",
            category: "Rehab", movementPattern: "rehab",
            movementTags: ["coordination"],
            primaryMuscles: ["Core"], secondaryMuscles: ["Glutes"],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            isRehab: true, isPrehab: true
        ),
        Exercise(
            name: "Glute Bridge",
            category: "Rehab", movementPattern: "rehab",
            movementTags: ["activation"],
            primaryMuscles: ["Glutes"], secondaryMuscles: ["Hamstrings", "Core"],
            equipment: ["Bodyweight"], difficulty: "Beginner",
            isRehab: true, isPrehab: true
        ),
        Exercise(
            name: "Wall Slide",
            category: "Rehab", movementPattern: "rehab",
            movementTags: ["activation", "scapular"],
            primaryMuscles: ["Lower Trapezius"], secondaryMuscles: ["Serratus Anterior"],
            equipment: ["Wall"], difficulty: "Beginner",
            isRehab: true, isPrehab: true
        ),
        Exercise(
            name: "Clamshell",
            category: "Rehab", movementPattern: "rehab",
            movementTags: ["activation", "glute-med"],
            primaryMuscles: ["Glute Medius"], secondaryMuscles: [],
            equipment: ["Resistance Band"], difficulty: "Beginner",
            unilateral: true,
            isRehab: true, isPrehab: true
        )
    ]
}
