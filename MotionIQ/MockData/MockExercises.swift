import Foundation

enum MockExercises {
    // MARK: - Full Exercise Database

    /// Exercises loaded from the bundled exercise_data.json.
    /// Falls back to a hardcoded set if the JSON is unavailable.
    static let all: [Exercise] = {
        let loaded = DataLoader.loadExercises()
        return loaded.isEmpty ? fallbackExercises : loaded
    }()

    // MARK: - Filtering

    static func exercises(forMuscle muscle: String) -> [Exercise] {
        let key = muscle.lowercased()
        return all.filter { ex in
            ex.primaryMuscles.contains { $0.lowercased() == key }
        }
    }

    static func safeExercises(excluding injuries: [Injury]) -> [Exercise] {
        let keys = injuries.filter(\.isActive).map { WorkoutEngine.injuryKey(for: $0.bodyPart) }
        return WorkoutEngine.filterExercises(exercises: all, injuries: keys)
    }

    static func rehabExercises() -> [Exercise] {
        all.filter(\.isRehab)
    }

    static func prehabExercises() -> [Exercise] {
        all.filter(\.isPrehab)
    }

    // MARK: - Hardcoded Fallback

    private static let fallbackExercises: [Exercise] = [
        Exercise(name: "Barbell Bench Press", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["horizontal-push", "compound", "bilateral"],
                 primaryMuscles: ["Pectorals"], secondaryMuscles: ["Triceps", "Anterior Deltoid"],
                 equipment: ["Barbell", "Bench"], difficulty: "Intermediate",
                 contraindications: ["Shoulder impingement", "AC joint issues"]),

        Exercise(name: "Dumbbell Bench Press", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["horizontal-push", "compound", "bilateral"],
                 primaryMuscles: ["Pectorals"], secondaryMuscles: ["Triceps", "Anterior Deltoid"],
                 equipment: ["Dumbbells", "Bench"], difficulty: "Beginner",
                 contraindications: ["Shoulder impingement"]),

        Exercise(name: "Push-Up", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["horizontal-push", "compound", "bodyweight"],
                 primaryMuscles: ["Pectorals"], secondaryMuscles: ["Triceps", "Anterior Deltoid"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 contraindications: ["Wrist pain", "Shoulder impingement"]),

        Exercise(name: "Incline Dumbbell Press", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["horizontal-push", "compound"],
                 primaryMuscles: ["Upper Pectorals"], secondaryMuscles: ["Triceps", "Anterior Deltoid"],
                 equipment: ["Dumbbells", "Incline Bench"], difficulty: "Beginner",
                 contraindications: ["Shoulder impingement"]),

        Exercise(name: "Cable Fly", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["horizontal-push", "isolation"],
                 primaryMuscles: ["Pectorals"], secondaryMuscles: ["Anterior Deltoid"],
                 equipment: ["Cable Machine"], difficulty: "Beginner",
                 contraindications: ["Shoulder impingement"]),

        Exercise(name: "Barbell Row", category: "Upper Body", movementPattern: "Pull",
                 movementTags: ["horizontal-pull", "compound"],
                 primaryMuscles: ["Latissimus Dorsi"], secondaryMuscles: ["Biceps", "Rear Deltoid", "Traps"],
                 equipment: ["Barbell"], difficulty: "Intermediate", spinalLoad: "High",
                 contraindications: ["Lower back pain", "Lumbar disc issues"]),

        Exercise(name: "Pull-Up", category: "Upper Body", movementPattern: "Pull",
                 movementTags: ["vertical-pull", "compound", "bodyweight"],
                 primaryMuscles: ["Latissimus Dorsi"], secondaryMuscles: ["Biceps", "Rear Deltoid"],
                 equipment: ["Pull-Up Bar"], difficulty: "Intermediate",
                 contraindications: ["Shoulder impingement", "Elbow tendinopathy"]),

        Exercise(name: "Lat Pulldown", category: "Upper Body", movementPattern: "Pull",
                 movementTags: ["vertical-pull", "compound"],
                 primaryMuscles: ["Latissimus Dorsi"], secondaryMuscles: ["Biceps"],
                 equipment: ["Cable Machine"], difficulty: "Beginner",
                 contraindications: ["Shoulder impingement"]),

        Exercise(name: "Seated Cable Row", category: "Upper Body", movementPattern: "Pull",
                 movementTags: ["horizontal-pull", "compound"],
                 primaryMuscles: ["Latissimus Dorsi"], secondaryMuscles: ["Biceps", "Rhomboids"],
                 equipment: ["Cable Machine"], difficulty: "Beginner",
                 contraindications: ["Lower back pain"]),

        Exercise(name: "Dumbbell Row", category: "Upper Body", movementPattern: "Pull",
                 movementTags: ["horizontal-pull", "compound", "unilateral"],
                 primaryMuscles: ["Latissimus Dorsi"], secondaryMuscles: ["Biceps", "Rear Deltoid"],
                 equipment: ["Dumbbell", "Bench"], difficulty: "Beginner", unilateral: true,
                 contraindications: ["Shoulder impingement"]),

        Exercise(name: "Overhead Press", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["vertical-push", "compound"],
                 primaryMuscles: ["Anterior Deltoid"], secondaryMuscles: ["Triceps", "Upper Traps"],
                 equipment: ["Barbell"], difficulty: "Intermediate", spinalLoad: "Moderate",
                 contraindications: ["Shoulder impingement", "Lumbar instability"]),

        Exercise(name: "Lateral Raise", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["isolation"],
                 primaryMuscles: ["Lateral Deltoid"], secondaryMuscles: ["Supraspinatus"],
                 equipment: ["Dumbbells"], difficulty: "Beginner",
                 contraindications: ["Shoulder impingement", "Rotator cuff tears"]),

        Exercise(name: "Face Pull", category: "Upper Body", movementPattern: "Pull",
                 movementTags: ["horizontal-pull", "isolation"],
                 primaryMuscles: ["Posterior Deltoid"], secondaryMuscles: ["Rotator Cuff", "Traps"],
                 equipment: ["Cable Machine"], difficulty: "Beginner",
                 contraindications: ["Shoulder impingement"], isPrehab: true),

        Exercise(name: "Barbell Curl", category: "Upper Body", movementPattern: "Pull",
                 movementTags: ["isolation"],
                 primaryMuscles: ["Biceps"], secondaryMuscles: ["Brachialis"],
                 equipment: ["Barbell"], difficulty: "Beginner",
                 contraindications: ["Elbow tendinopathy", "Wrist pain"]),

        Exercise(name: "Tricep Pushdown", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["isolation"],
                 primaryMuscles: ["Triceps"], equipment: ["Cable Machine"], difficulty: "Beginner",
                 contraindications: ["Elbow tendinopathy"]),

        Exercise(name: "Hammer Curl", category: "Upper Body", movementPattern: "Pull",
                 movementTags: ["isolation"],
                 primaryMuscles: ["Brachialis"], secondaryMuscles: ["Biceps", "Brachioradialis"],
                 equipment: ["Dumbbells"], difficulty: "Beginner",
                 contraindications: ["Elbow tendinopathy"]),

        Exercise(name: "Skull Crusher", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["isolation"],
                 primaryMuscles: ["Triceps"], equipment: ["Barbell", "Bench"], difficulty: "Intermediate",
                 contraindications: ["Elbow tendinopathy", "Wrist pain"]),

        Exercise(name: "Dumbbell Shoulder Press", category: "Upper Body", movementPattern: "Push",
                 movementTags: ["vertical-push", "compound"],
                 primaryMuscles: ["Anterior Deltoid"], secondaryMuscles: ["Triceps", "Lateral Deltoid"],
                 equipment: ["Dumbbells"], difficulty: "Beginner", spinalLoad: "Moderate",
                 contraindications: ["Shoulder impingement"]),

        Exercise(name: "Barbell Back Squat", category: "Lower Body", movementPattern: "Squat",
                 movementTags: ["bilateral-squat", "compound"],
                 primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes", "Hamstrings", "Core"],
                 equipment: ["Barbell", "Rack"], difficulty: "Intermediate", spinalLoad: "High",
                 contraindications: ["Knee pain", "Lumbar disc issues", "Hip impingement"]),

        Exercise(name: "Romanian Deadlift", category: "Lower Body", movementPattern: "Hinge",
                 movementTags: ["bilateral-hinge", "compound"],
                 primaryMuscles: ["Hamstrings"], secondaryMuscles: ["Glutes", "Erectors"],
                 equipment: ["Barbell"], difficulty: "Beginner", spinalLoad: "High",
                 contraindications: ["Lumbar disc issues", "Hamstring tears"]),

        Exercise(name: "Leg Press", category: "Lower Body", movementPattern: "Squat",
                 movementTags: ["bilateral-squat", "compound", "machine"],
                 primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes", "Hamstrings"],
                 equipment: ["Leg Press Machine"], difficulty: "Beginner",
                 contraindications: ["Knee pain", "Lower back pain (rounding)"]),

        Exercise(name: "Walking Lunge", category: "Lower Body", movementPattern: "Lunge",
                 movementTags: ["unilateral", "compound", "dynamic"],
                 primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes", "Hamstrings"],
                 equipment: ["Bodyweight"], difficulty: "Beginner", unilateral: true,
                 contraindications: ["Knee pain", "Balance issues"]),

        Exercise(name: "Leg Curl", category: "Lower Body", movementPattern: "Hinge",
                 movementTags: ["isolation", "machine"],
                 primaryMuscles: ["Hamstrings"], equipment: ["Machine"], difficulty: "Beginner",
                 contraindications: ["Knee pain"]),

        Exercise(name: "Leg Extension", category: "Lower Body", movementPattern: "Squat",
                 movementTags: ["isolation", "machine"],
                 primaryMuscles: ["Quadriceps"], equipment: ["Leg Extension Machine"], difficulty: "Beginner",
                 contraindications: ["Patellar tendinopathy", "ACL issues"]),

        Exercise(name: "Bulgarian Split Squat", category: "Lower Body", movementPattern: "Squat",
                 movementTags: ["unilateral-squat", "compound"],
                 primaryMuscles: ["Quadriceps"], secondaryMuscles: ["Glutes", "Hip Flexors"],
                 equipment: ["Dumbbells", "Bench"], difficulty: "Intermediate", unilateral: true,
                 contraindications: ["Knee pain", "Hip flexor issues"]),

        Exercise(name: "Hip Thrust", category: "Lower Body", movementPattern: "Hinge",
                 movementTags: ["glute-dominant", "compound"],
                 primaryMuscles: ["Glutes"], secondaryMuscles: ["Hamstrings"],
                 equipment: ["Barbell", "Bench"], difficulty: "Beginner",
                 contraindications: ["Lower back pain", "Lumbar disc issues"]),

        Exercise(name: "Calf Raise", category: "Lower Body", movementPattern: "Squat",
                 movementTags: ["isolation"],
                 primaryMuscles: ["Gastrocnemius"], secondaryMuscles: ["Soleus"],
                 equipment: ["Machine"], difficulty: "Beginner",
                 contraindications: ["Achilles issues"]),

        Exercise(name: "Plank", category: "Core", movementPattern: "Core",
                 movementTags: ["anti-extension", "isometric"],
                 primaryMuscles: ["Transverse Abdominis"], secondaryMuscles: ["Glutes", "Shoulders"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 contraindications: ["Shoulder injuries", "Wrist pain"]),

        Exercise(name: "Dead Bug", category: "Core", movementPattern: "Core",
                 movementTags: ["anti-extension", "coordination"],
                 primaryMuscles: ["Transverse Abdominis"], secondaryMuscles: ["Hip Flexors"],
                 equipment: ["Bodyweight"], difficulty: "Beginner", isPrehab: true),

        Exercise(name: "Cable Crunch", category: "Core", movementPattern: "Core",
                 movementTags: ["flexion", "dynamic"],
                 primaryMuscles: ["Rectus Abdominis"], secondaryMuscles: ["Obliques"],
                 equipment: ["Cable Machine"], difficulty: "Beginner",
                 contraindications: ["Neck pain", "Lumbar disc issues"]),

        Exercise(name: "Hanging Leg Raise", category: "Core", movementPattern: "Core",
                 movementTags: ["flexion", "dynamic"],
                 primaryMuscles: ["Rectus Abdominis"], secondaryMuscles: ["Hip Flexors"],
                 equipment: ["Pull-Up Bar"], difficulty: "Intermediate",
                 contraindications: ["Shoulder injuries", "Hip flexor strain"]),

        Exercise(name: "Band Pull-Apart", category: "Rehab", movementPattern: "Rehab",
                 movementTags: ["shoulder", "activation"],
                 primaryMuscles: ["Posterior Deltoid", "Rhomboids"], secondaryMuscles: ["Rotator Cuff"],
                 equipment: ["Resistance Band"], difficulty: "Beginner",
                 contraindications: ["Acute shoulder injury"], isRehab: true, isPrehab: true),

        Exercise(name: "External Rotation with Band", category: "Rehab", movementPattern: "Rehab",
                 movementTags: ["rotator-cuff", "activation", "unilateral"],
                 primaryMuscles: ["Infraspinatus", "Teres Minor"],
                 equipment: ["Resistance Band"], difficulty: "Beginner", unilateral: true,
                 contraindications: ["Acute rotator cuff tear"], isRehab: true, isPrehab: true),

        Exercise(name: "Bird Dog", category: "Rehab", movementPattern: "Rehab",
                 movementTags: ["coordination"],
                 primaryMuscles: ["Core"], secondaryMuscles: ["Glutes"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 isRehab: true, isPrehab: true),

        Exercise(name: "Cat-Cow", category: "Mobility", movementPattern: "Mobility",
                 movementTags: ["spinal", "dynamic", "warm-up"],
                 primaryMuscles: ["Spinal Extensors & Flexors"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 contraindications: ["Acute spinal fractures"], isPrehab: true),

        Exercise(name: "Glute Bridge", category: "Rehab", movementPattern: "Hinge",
                 movementTags: ["glute-dominant", "compound"],
                 primaryMuscles: ["Glutes"], secondaryMuscles: ["Hamstrings", "Core"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 contraindications: ["Lower back pain"], isRehab: true, isPrehab: true),

        Exercise(name: "Wall Slide", category: "Rehab", movementPattern: "Rehab",
                 movementTags: ["shoulder", "scapular"],
                 primaryMuscles: ["Lower Trapezius"], secondaryMuscles: ["Serratus Anterior"],
                 equipment: ["Wall"], difficulty: "Beginner",
                 contraindications: ["Acute shoulder injury"], isRehab: true, isPrehab: true),

        Exercise(name: "Clamshell", category: "Rehab", movementPattern: "Rehab",
                 movementTags: ["glute-med", "activation", "unilateral"],
                 primaryMuscles: ["Glute Medius"], secondaryMuscles: ["Glute Minimus"],
                 equipment: ["Resistance Band"], difficulty: "Beginner", unilateral: true,
                 isRehab: true, isPrehab: true),

        Exercise(name: "Kettlebell Swing", category: "Full Body", movementPattern: "Hinge",
                 movementTags: ["bilateral-hinge", "power", "explosive"],
                 primaryMuscles: ["Glutes", "Hamstrings"], secondaryMuscles: ["Core", "Shoulders", "Traps"],
                 equipment: ["Kettlebell"], difficulty: "Intermediate", impactLevel: "Moderate",
                 contraindications: ["Lumbar disc issues", "Shoulder injuries"]),

        Exercise(name: "McGill Curl-Up", category: "Rehab", movementPattern: "Core",
                 movementTags: ["anti-extension", "isometric"],
                 primaryMuscles: ["Core"], equipment: ["Bodyweight"], difficulty: "Beginner",
                 isRehab: true, isPrehab: true),

        Exercise(name: "Side Plank", category: "Core", movementPattern: "Core",
                 movementTags: ["anti-lateral-flexion", "isometric"],
                 primaryMuscles: ["Obliques"], secondaryMuscles: ["Glute Medius", "Shoulder"],
                 equipment: ["Bodyweight"], difficulty: "Beginner",
                 contraindications: ["Shoulder injuries"], isPrehab: true),
    ]
}
