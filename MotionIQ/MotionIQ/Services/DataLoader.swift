import Foundation

/// Loads exercises from the bundled exercise_data.json into Exercise models.
enum DataLoader {

    // MARK: - Public

    /// Load and parse all exercises from the bundled JSON file.
    static func loadExercises() -> [Exercise] {
        guard let url = Bundle.main.url(forResource: "exercise_data", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            print("DataLoader: exercise_data.json not found in bundle")
            return []
        }

        guard let root = try? JSONDecoder().decode(ExerciseDataRoot.self, from: data) else {
            print("DataLoader: failed to decode exercise_data.json")
            return []
        }

        return root.exercises.map { mapToExercise($0) }
    }

    // MARK: - JSON Structures

    private struct ExerciseDataRoot: Decodable {
        let exercises: [RawExercise]
    }

    private struct RawExercise: Decodable {
        let id: String
        let name: String
        let category: String
        let movementPattern: String
        let movementTags: TagsOrString
        let injuryTags: TagsOrString
        let primaryMuscles: String
        let secondaryMuscles: String
        let equipment: String
        let difficulty: String
        let unilateral: String
        let impactLevel: String
        let spinalLoad: String
        let contraindications: String
        let videoUrl: String

        enum CodingKeys: String, CodingKey {
            case id, name, category, equipment, difficulty, unilateral, contraindications
            case movementPattern = "movement_pattern"
            case movementTags = "movement_tags"
            case injuryTags = "injury_tags"
            case primaryMuscles = "primary_muscles"
            case secondaryMuscles = "secondary_muscles"
            case impactLevel = "impact_level"
            case spinalLoad = "spinal_load"
            case videoUrl = "video_url"
        }
    }

    /// Handles JSON fields that can be either a [String] array or a plain String.
    private enum TagsOrString: Decodable {
        case array([String])
        case string(String)

        var values: [String] {
            switch self {
            case .array(let arr): return arr
            case .string(let str): return str.isEmpty ? [] : [str]
            }
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let arr = try? container.decode([String].self) {
                self = .array(arr)
            } else if let str = try? container.decode(String.self) {
                self = .string(str)
            } else {
                self = .string("")
            }
        }
    }

    // MARK: - Mapping

    private static func mapToExercise(_ raw: RawExercise) -> Exercise {
        let primary = splitCSV(raw.primaryMuscles)
        let secondary = splitCSV(raw.secondaryMuscles)
        let equip = splitCSV(raw.equipment)
        let contras = splitCSV(raw.contraindications)
        let tags = raw.movementTags.values
        let category = raw.category.lowercased()
        let isRehab = category == "rehab" || tags.contains("rehab-friendly")
        let isPrehab = category == "rehab" || category == "mobility"
            || tags.contains("warm-up") || tags.contains("activation")

        return Exercise(
            name: raw.name,
            category: raw.category,
            movementPattern: raw.movementPattern,
            movementTags: tags,
            primaryMuscles: primary,
            secondaryMuscles: secondary,
            equipment: equip,
            difficulty: raw.difficulty,
            unilateral: raw.unilateral.lowercased() == "yes",
            impactLevel: raw.impactLevel,
            spinalLoad: raw.spinalLoad,
            contraindications: contras,
            injuryTags: raw.injuryTags.values,
            videoURL: raw.videoUrl,
            isRehab: isRehab,
            isPrehab: isPrehab
        )
    }

    // MARK: - Helpers

    /// Split a comma-separated string into trimmed components,
    /// also handling " & " separators found in the JSON.
    private static func splitCSV(_ raw: String) -> [String] {
        guard !raw.isEmpty else { return [] }
        return raw
            .replacingOccurrences(of: " & ", with: ", ")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
