import Foundation

/// Fetches exercise data from a published Google Sheets Apps Script endpoint
/// and decodes it into the app's Exercise model.
///
/// The remote JSON is a flat array of objects with human-readable keys like
/// "Exercise Name", "Primary Muscles", etc. This service handles the mapping
/// to the app's internal Exercise type.
enum GoogleSheetsService {

    static let exercisesURL = URL(
        string: "https://script.google.com/macros/s/AKfycbzYatXzguZfY_JQvcw4zbHQfVjGWGkEHUNkBHAmc4iVpMDENZBSwXqw-wodTrjXs6wt/exec"
    )!

    // MARK: - Public

    /// Fetch exercises from the Google Sheets endpoint.
    static func fetchExercises() async throws -> [Exercise] {
        let (data, response) = try await URLSession.shared.data(from: exercisesURL)

        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw GoogleSheetsError.httpError(statusCode: code)
        }

        guard !data.isEmpty else {
            throw GoogleSheetsError.emptyResponse
        }

        let decoder = JSONDecoder()
        let rows = try decoder.decode([SheetRow].self, from: data)
        return rows.map { $0.toExercise() }
    }

    // MARK: - Errors

    enum GoogleSheetsError: LocalizedError {
        case httpError(statusCode: Int)
        case emptyResponse

        var errorDescription: String? {
            switch self {
            case .httpError(let code):
                return "Google Sheets request failed with status \(code)"
            case .emptyResponse:
                return "Google Sheets returned empty data"
            }
        }
    }

    // MARK: - Sheet Row DTO

    /// Matches the flat JSON structure returned by the Google Apps Script.
    /// All fields are strings; multi-value fields are comma-separated.
    private struct SheetRow: Decodable {
        let exerciseID: String
        let exerciseName: String
        let category: String
        let subCategory: String
        let primaryMuscles: String
        let secondaryMuscles: String
        let equipment: String
        let difficulty: String
        let setsTypical: String
        let repsDuration: String
        let notesCues: String

        enum CodingKeys: String, CodingKey {
            case exerciseID = "Exercise ID"
            case exerciseName = "Exercise Name"
            case category = "Category"
            case subCategory = "Sub-Category"
            case primaryMuscles = "Primary Muscles"
            case secondaryMuscles = "Secondary Muscles"
            case equipment = "Equipment"
            case difficulty = "Difficulty"
            case setsTypical = "Sets (Typical)"
            case repsDuration = "Reps / Duration"
            case notesCues = "Notes / Cues"
        }

        func toExercise() -> Exercise {
            let cat = category.lowercased()
            let isRehab = cat == "rehab"
            let isPrehab = cat == "rehab" || cat == "mobility"

            return Exercise(
                name: exerciseName,
                category: category,
                movementPattern: subCategory,
                primaryMuscles: splitCSV(primaryMuscles),
                secondaryMuscles: splitCSV(secondaryMuscles),
                equipment: splitCSV(equipment),
                difficulty: difficulty,
                isRehab: isRehab,
                isPrehab: isPrehab
            )
        }

        private func splitCSV(_ raw: String) -> [String] {
            guard !raw.isEmpty else { return [] }
            return raw
                .replacingOccurrences(of: " & ", with: ", ")
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
    }
}
