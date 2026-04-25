import Foundation

/// Single point of access for exercise and program data.
///
/// On launch, serves exercises from the bundled JSON for instant availability.
/// Call `refresh()` to fetch the latest from the API and update the cache.
/// When the API returns data, it replaces the bundled data for the session
/// and is persisted to disk so the next launch uses the freshest data.
final class ExerciseRepository: @unchecked Sendable {

    static let shared = ExerciseRepository()

    private let client = APIClient()

    /// Thread-safe storage using a serial queue for writes.
    private let queue = DispatchQueue(label: "com.motioniq.exerciserepository")
    private var _exercises: [Exercise]

    private init() {
        // Load from disk cache first, fall back to bundled JSON
        if let cached = Self.loadCachedExercises() {
            _exercises = cached
        } else {
            _exercises = DataLoader.loadExercises()
        }
    }

    // MARK: - Synchronous Access (used by ViewModels)

    /// All exercises — always available, never blocks.
    var all: [Exercise] {
        queue.sync { _exercises }
    }

    /// All exercises as a function call for compatibility.
    func allExercises() -> [Exercise] { all }

    /// All saved programs (currently mock).
    func allPrograms() -> [Program] { MockPrograms.all }

    /// The active program (currently mock).
    func activeProgram() -> Program? { MockPrograms.sampleActive }

    /// Generate a program for the given parameters.
    func generateProgram(duration: ProgramLength, goal: Goal) -> Program {
        MockPrograms.generate(duration: duration, goal: goal)
    }

    // MARK: - Async Refresh from API

    /// Fetch the latest exercises from the backend API.
    /// Updates the in-memory cache and persists to disk.
    /// Silently falls back to existing data on failure.
    func refresh() async {
        do {
            let responses: [ExerciseAPIResponse] = try await client.request(.getExercisesPublic)
            let exercises = responses.map { $0.toExercise() }

            guard !exercises.isEmpty else { return }

            queue.sync { _exercises = exercises }

            Self.saveCachedExercises(exercises)
            print("ExerciseRepository: refreshed \(exercises.count) exercises from API")
        } catch {
            print("ExerciseRepository: API refresh failed, using local data — \(error.localizedDescription)")
        }
    }

    // MARK: - Disk Cache

    private static let cacheFileName = "exercises_cache.json"

    private static var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(cacheFileName)
    }

    private static func loadCachedExercises() -> [Exercise]? {
        guard let url = cacheURL,
              let data = try? Data(contentsOf: url),
              let exercises = try? JSONDecoder().decode([Exercise].self, from: data),
              !exercises.isEmpty else {
            return nil
        }
        return exercises
    }

    private static func saveCachedExercises(_ exercises: [Exercise]) {
        guard let url = cacheURL,
              let data = try? JSONEncoder().encode(exercises) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

// MARK: - Static Convenience (backwards-compatible with existing call sites)

extension ExerciseRepository {
    static var all: [Exercise] { shared.all }
    static func allExercises() -> [Exercise] { shared.all }
    static func allPrograms() -> [Program] { shared.allPrograms() }
    static func activeProgram() -> Program? { shared.activeProgram() }
    static func generateProgram(duration: ProgramLength, goal: Goal) -> Program {
        shared.generateProgram(duration: duration, goal: goal)
    }
}

/// Convenience alias so call sites can write `ExerciseData.all`.
enum ExerciseData {
    static var all: [Exercise] { ExerciseRepository.all }
}
