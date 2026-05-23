import Foundation

/// Maps the backend API response to the iOS Exercise model.
/// Handles field name differences between the API schema and the local model.
struct ExerciseAPIResponse: Decodable {
    let id: String
    let name: String
    let category: String
    let movementPattern: String
    let movementTags: [String]
    let injuryTags: [String]
    let primaryMuscles: [String]
    let secondaryMuscles: [String]
    let equipment: [String]
    let difficulty: String
    let unilateral: Bool
    let impactLevel: String
    let spinalLoad: String
    let contraindicationTexts: [String]
    let videoUrl: String?
    let isRehab: Bool
    let isPrehab: Bool

    /// Convert to the app's Exercise model.
    func toExercise() -> Exercise {
        Exercise(
            name: name,
            category: category,
            movementPattern: movementPattern,
            movementTags: movementTags,
            primaryMuscles: primaryMuscles,
            secondaryMuscles: secondaryMuscles,
            equipment: equipment,
            difficulty: difficulty,
            unilateral: unilateral,
            impactLevel: impactLevel,
            spinalLoad: spinalLoad,
            contraindications: contraindicationTexts,
            injuryTags: injuryTags,
            videoURL: videoUrl ?? "",
            isRehab: isRehab,
            isPrehab: isPrehab
        )
    }
}
