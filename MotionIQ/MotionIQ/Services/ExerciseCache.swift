import Foundation

/// Keeps the last good copy of the exercise catalog on the device so the app
/// opens instantly and works offline. A successful network fetch replaces it.
enum ExerciseCache {
    // Bump when the Exercise model changes shape; an old file then just
    // fails to decode and is ignored.
    private static let fileName = "exercise-catalog-v1.json"

    private static var fileURL: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let directory = base.appendingPathComponent("MotionIQ", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(fileName)
    }

    static func load() -> [Exercise]? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([Exercise].self, from: data)
    }

    static func save(_ exercises: [Exercise]) {
        guard let url = fileURL, let data = try? JSONEncoder().encode(exercises) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func clear() {
        guard let url = fileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
