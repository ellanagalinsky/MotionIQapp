import SwiftUI

/// A selected muscle paired with its body side.
/// Two selections with the same muscle but different sides are distinct.
struct MuscleSelection: Equatable, Hashable, Identifiable {
    let muscle: MuscleGroup
    let side: BodySide

    var id: String { "\(muscle.rawValue)-\(side.rawValue)" }

    var displayName: String {
        switch side {
        case .both:  muscle.displayName
        case .left:  "L \(muscle.displayName)"
        case .right: "R \(muscle.displayName)"
        }
    }
}

@Observable
class AppState {
    var isAuthenticated = false
    var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding") }
    }
    var currentUser: User? {
        didSet { persistUser() }
    }
    var selectedTab: AppTab = .home
    let allInjuries: [Injury] = InjuryDataLoader.load()

    /// Side-aware muscle selections — the source of truth.
    var selectedMuscleSelections: [MuscleSelection] = [] {
        didSet { updateFilteredExercises() }
    }

    /// Unique muscle groups derived from selections.
    /// Keeps ExerciseFilterService and downstream consumers working unchanged.
    var selectedMuscles: [MuscleGroup] {
        Array(Set(selectedMuscleSelections.map(\.muscle)))
    }

    var selectedInjuries: [Injury] = [] {
        didSet { updateFilteredExercises() }
    }

    private(set) var filteredExercises: [Exercise] = []
    private(set) var generatedWorkout: [WorkoutItem] = []

    var needsOnboarding: Bool {
        !hasCompletedOnboarding
    }

    init() {
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        self.currentUser = Self.loadUser()
        if hasCompletedOnboarding && currentUser != nil {
            isAuthenticated = true
        }
        updateFilteredExercises()
    }

    func completeOnboarding(user: User) {
        currentUser = user
        hasCompletedOnboarding = true
        isAuthenticated = true
    }

    func signOut() {
        currentUser = nil
        isAuthenticated = false
        hasCompletedOnboarding = false
        selectedTab = .home
    }

    // MARK: - User Persistence

    private func persistUser() {
        guard let user = currentUser,
              let data = try? JSONEncoder().encode(user) else {
            UserDefaults.standard.removeObject(forKey: "currentUser")
            return
        }
        UserDefaults.standard.set(data, forKey: "currentUser")
    }

    private static func loadUser() -> User? {
        guard let data = UserDefaults.standard.data(forKey: "currentUser") else { return nil }
        return try? JSONDecoder().decode(User.self, from: data)
    }

    func generateWorkout() {
        generatedWorkout = WorkoutGenerator().generateWorkout(
            from: filteredExercises,
            injuries: selectedInjuries
        )
    }

    func generateTodayWorkout(goal: TrainingGoal) {
        let filtered = ExerciseFilterService().filterExercises(
            exercises: ExerciseData.all,
            selectedMuscles: selectedMuscles,
            selectedInjuries: selectedInjuries
        )
        generatedWorkout = WorkoutGenerator().generateWorkout(
            from: filtered,
            goal: goal,
            injuries: selectedInjuries
        )
    }

    // MARK: - Private

    private func updateFilteredExercises() {
        filteredExercises = ExerciseFilterService().filterExercises(
            exercises: ExerciseData.all,
            selectedMuscles: selectedMuscles,
            selectedInjuries: selectedInjuries
        )
    }
}

enum AppTab: Int, Hashable, CaseIterable {
    case home = 0
    case programs = 1
    case bodyMap = 2
    case profile = 3
    
    var title: String {
        switch self {
        case .home: "Home"
        case .programs: "Programs"
        case .bodyMap: "Body Map"
        case .profile: "Profile"
        }
    }
    
    var systemImage: String {
        switch self {
        case .home: "house"
        case .programs: "calendar"
        case .bodyMap: "figure.stand"
        case .profile: "person.crop.circle"
        }
    }
}
