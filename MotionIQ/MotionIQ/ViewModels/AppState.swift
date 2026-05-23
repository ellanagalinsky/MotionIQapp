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
        didSet {
            persistUser()
            syncInjuriesFromUser()
        }
    }
    var selectedTab: AppTab = .home
    let allInjuries: [Injury] = InjuryDataLoader.load()

    // MARK: - Exercise Data (Supabase-backed)

    /// All exercises fetched from Supabase. This is the single source of truth.
    private(set) var allExercises: [Exercise] = []

    /// Structured contraindication rows from Supabase, keyed by exercise ID string.
    private(set) var contraindicationsByExercise: [String: [ContraindicationRow]] = [:]

    /// Modification rules mapping contraindicated exercises to safer alternatives.
    /// Populated from Supabase or local configuration.
    private(set) var exerciseModifications: [ExerciseModification] = []

    /// Clinical contraindication mapping from Supabase.
    /// Maps each BodyPart to the set of MuscleGroups that are clinically
    /// unsafe to load. Empty until Supabase data is fetched — WorkoutGenerator
    /// falls back to built-in rules when empty.
    private(set) var clinicalContraindicationMap: [BodyPart: Set<MuscleGroup>] = [:]

    /// Substitution metadata from the last filter pass.
    /// Keyed by the substitute exercise's UUID.
    private(set) var lastSubstitutions: [UUID: Substitution] = [:]

    /// Whether exercises are currently loading from Supabase.
    private(set) var isLoadingExercises = false

    /// Last error from exercise loading, if any.
    private(set) var exerciseLoadError: String?

    /// Side-aware muscle selections — the source of truth.
    var selectedMuscleSelections: [MuscleSelection] = [] {
        didSet { updateFilteredExercises() }
    }

    /// Unique muscle groups derived from selections.
    var selectedMuscles: [MuscleGroup] {
        Array(Set(selectedMuscleSelections.map(\.muscle)))
    }

    var selectedInjuries: [Injury] = [] {
        didSet {
            updateFilteredExercises()
            persistInjuries()
        }
    }

    /// The active training goal — drives workout generation style.
    /// When injuries are present and no goal is explicitly set, defaults to .rehab.
    var activeTrainingGoal: TrainingGoal = .hypertrophy

    private(set) var filteredExercises: [Exercise] = []
    private(set) var generatedWorkout: [WorkoutItem] = []

    // MARK: - Program Data

    /// User's saved programs. Managed via ProgramViewModel.
    var programs: [Program] = []

    /// User-saved/favorited workouts (independent of programs).
    var savedWorkouts: [Workout] = [] {
        didSet { persistSavedWorkouts() }
    }

    /// User-saved/bookmarked individual exercises.
    var savedExercises: [Exercise] = [] {
        didSet { persistSavedExercises() }
    }

    var needsOnboarding: Bool {
        !hasCompletedOnboarding
    }

    init() {
        // One-time reset so the user sees the redesigned onboarding flow.
        // Uses a versioned key — bump the suffix to force another reset.
        let redesignKey = "hasSeenRedesign_v4"
        if !UserDefaults.standard.bool(forKey: redesignKey) {
            UserDefaults.standard.set(true, forKey: redesignKey)
            UserDefaults.standard.set(false, forKey: "hasCompletedOnboarding")
        }

        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        self.currentUser = Self.loadUser()
        self.savedWorkouts = Self.loadSavedWorkouts()
        self.savedExercises = Self.loadSavedExercises()
        self.selectedInjuries = Self.loadInjuries()
        if hasCompletedOnboarding && currentUser != nil {
            isAuthenticated = true
        }
        if selectedInjuries.isEmpty {
            syncInjuriesFromUser()
        }
    }

    // MARK: - Load Exercises from Supabase

    /// Fetches all exercises and contraindications from Supabase. Call on app launch.
    /// Falls back to bundled JSON if Supabase fails.
    func loadExercises() async {
        isLoadingExercises = true
        exerciseLoadError = nil

        do {
            async let exercisesFetch = SupabaseService.fetchExercises()
            async let contrasFetch = SupabaseService.fetchContraindications()
            async let modsFetch = SupabaseService.fetchModifications()

            let exercises = try await exercisesFetch
            let contras = try await contrasFetch
            let mods = try await modsFetch

            allExercises = exercises
            contraindicationsByExercise = Dictionary(grouping: contras, by: \.exerciseId)

            // Map Supabase modifications to ExerciseModification
            exerciseModifications = mods.map { mod in
                let baseUUID = SupabaseService.stableUUID(from: mod.baseExerciseId).uuidString.lowercased()
                return ExerciseModification(
                    baseExerciseId: baseUUID,
                    modifiedExerciseId: mod.modId,
                    condition: mod.injuryId,
                    reason: mod.description ?? mod.modificationName
                )
            }

            updateFilteredExercises()
            print("AppState: loaded \(exercises.count) exercises, \(contras.count) contraindications, \(mods.count) modifications from Supabase")
        } catch {
            // Fall back to bundled JSON so the app is never empty
            let fallback = ExerciseRepository.all
            if !fallback.isEmpty {
                allExercises = fallback
                updateFilteredExercises()
                print("AppState: Supabase failed, loaded \(fallback.count) exercises from bundled JSON")
            } else {
                exerciseLoadError = error.localizedDescription
                print("AppState: failed to load exercises — \(error.localizedDescription)")
            }
        }

        // Fetch clinical contraindication rules separately — table may not exist yet.
        // WorkoutGenerator falls back to built-in rules when this is empty.
        do {
            let clinicalRows = try await SupabaseService.fetchClinicalContraindications()
            var map: [BodyPart: Set<MuscleGroup>] = [:]
            for row in clinicalRows {
                if let bodyPart = BodyPart(rawValue: row.bodyRegion),
                   let muscle = MuscleGroup(rawValue: row.contraindicatedMuscle) {
                    map[bodyPart, default: []].insert(muscle)
                }
            }
            clinicalContraindicationMap = map
            print("AppState: loaded \(clinicalRows.count) clinical contraindication rules from Supabase")
        } catch {
            print("AppState: clinical contraindications not available — using built-in rules")
        }

        isLoadingExercises = false
    }

    // MARK: - Auth

    func completeOnboarding(user: User) {
        currentUser = user
        hasCompletedOnboarding = true
        isAuthenticated = true
        syncInjuriesFromUser()
    }

    func signOut() {
        currentUser = nil
        isAuthenticated = false
        hasCompletedOnboarding = false
        selectedTab = .home
    }

    /// Resets onboarding so the user sees the redesigned flow once.
    func resetForRedesign() {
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

    // MARK: - Saved Workouts

    func toggleFavorite(workout: Workout) {
        if let idx = savedWorkouts.firstIndex(where: { $0.id == workout.id }) {
            savedWorkouts[idx].isFavorite.toggle()
            if !savedWorkouts[idx].isFavorite && !savedWorkouts[idx].isCustom {
                savedWorkouts.remove(at: idx)
            }
        } else {
            var saved = workout
            saved.isFavorite = true
            savedWorkouts.append(saved)
        }
    }

    func saveCustomWorkout(_ workout: Workout) {
        if let idx = savedWorkouts.firstIndex(where: { $0.id == workout.id }) {
            savedWorkouts[idx] = workout
        } else {
            savedWorkouts.append(workout)
        }
    }

    func updateExerciseNotes(workoutId: UUID, exerciseId: UUID, notes: String) {
        if let wi = savedWorkouts.firstIndex(where: { $0.id == workoutId }),
           let ei = savedWorkouts[wi].exercises.firstIndex(where: { $0.id == exerciseId }) {
            savedWorkouts[wi].exercises[ei].notes = notes.isEmpty ? nil : notes
        }
        // Also update in programs
        for pi in programs.indices {
            for wi in programs[pi].workouts.indices where programs[pi].workouts[wi].id == workoutId {
                if let ei = programs[pi].workouts[wi].exercises.firstIndex(where: { $0.id == exerciseId }) {
                    programs[pi].workouts[wi].exercises[ei].notes = notes.isEmpty ? nil : notes
                }
            }
        }
    }

    func isFavorite(workoutId: UUID) -> Bool {
        savedWorkouts.contains { $0.id == workoutId && $0.isFavorite }
    }

    var favoriteWorkouts: [Workout] {
        savedWorkouts.filter(\.isFavorite)
    }

    private func persistSavedWorkouts() {
        if let data = try? JSONEncoder().encode(savedWorkouts) {
            UserDefaults.standard.set(data, forKey: "savedWorkouts")
        }
    }

    private static func loadSavedWorkouts() -> [Workout] {
        guard let data = UserDefaults.standard.data(forKey: "savedWorkouts") else { return [] }
        return (try? JSONDecoder().decode([Workout].self, from: data)) ?? []
    }

    // MARK: - Saved Exercises

    func toggleSavedExercise(_ exercise: Exercise) {
        if let idx = savedExercises.firstIndex(where: { $0.id == exercise.id }) {
            savedExercises.remove(at: idx)
        } else {
            savedExercises.append(exercise)
        }
    }

    func isExerciseSaved(_ exercise: Exercise) -> Bool {
        savedExercises.contains { $0.id == exercise.id }
    }

    private func persistSavedExercises() {
        if let data = try? JSONEncoder().encode(savedExercises) {
            UserDefaults.standard.set(data, forKey: "savedExercises")
        }
    }

    private static func loadSavedExercises() -> [Exercise] {
        guard let data = UserDefaults.standard.data(forKey: "savedExercises") else { return [] }
        return (try? JSONDecoder().decode([Exercise].self, from: data)) ?? []
    }

    // MARK: - Injury Management

    func toggleInjury(for region: TappableBodyRegion) {
        if let index = selectedInjuries.firstIndex(where: { $0.name == region.name }) {
            selectedInjuries.remove(at: index)
        } else {
            let side: Side = switch region.bodySide {
            case .left: .left
            case .right: .right
            case .both: .both
            }
            let injury = Injury(name: region.name, bodyPart: region.bodyPart, side: side)
            selectedInjuries.append(injury)
        }
    }

    func removeInjury(_ injury: Injury) {
        selectedInjuries.removeAll { $0.id == injury.id }
    }

    func isRegionInjured(_ region: TappableBodyRegion) -> Bool {
        selectedInjuries.contains { $0.name == region.name }
    }

    private func persistInjuries() {
        if let data = try? JSONEncoder().encode(selectedInjuries) {
            UserDefaults.standard.set(data, forKey: "selectedInjuries")
        }
    }

    private static func loadInjuries() -> [Injury] {
        guard let data = UserDefaults.standard.data(forKey: "selectedInjuries") else { return [] }
        return (try? JSONDecoder().decode([Injury].self, from: data)) ?? []
    }

    /// Populates `selectedInjuries` from the user's profile injuries.
    func syncInjuriesFromUser() {
        let userInjuries = currentUser?.injuries.filter(\.isActive) ?? []
        if selectedInjuries.isEmpty && !userInjuries.isEmpty {
            selectedInjuries = userInjuries
        }
    }

    /// Updates the user's injury list and re-syncs to the filter pipeline.
    func updateUserInjuries(_ injuries: [Injury]) {
        currentUser?.injuries = injuries
        syncInjuriesFromUser()
    }

    // MARK: - Workout Generation

    func generateWorkout() {
        let injuries = selectedInjuries
        let tolerance = InjuryToleranceBuilder.build(from: injuries)

        let generator = WorkoutGenerator(clinicalMapping: clinicalContraindicationMap)
        generatedWorkout = generator.generateWorkout(
            from: filteredExercises,
            goal: activeTrainingGoal,
            injuries: injuries,
            substitutions: lastSubstitutions,
            injuryTolerance: tolerance
        )
    }

    func generateTodayWorkout(goal: TrainingGoal) {
        let tolerance = InjuryToleranceBuilder.build(from: selectedInjuries)
        let result = ExerciseFilterService().filterWithSubstitutions(
            exercises: allExercises,
            selectedMuscles: selectedMuscles,
            selectedInjuries: selectedInjuries,
            contraindications: contraindicationsByExercise,
            modifications: exerciseModifications,
            injuryTolerance: tolerance
        )
        lastSubstitutions = result.substitutions
        let generator = WorkoutGenerator(clinicalMapping: clinicalContraindicationMap)
        generatedWorkout = generator.generateWorkout(
            from: result,
            goal: goal,
            injuries: selectedInjuries,
            injuryTolerance: tolerance
        )
    }

    // MARK: - Private

    /// Sets the generated workout directly. Used by previews and tests.
    func setGeneratedWorkout(_ items: [WorkoutItem]) {
        generatedWorkout = items
    }

    #if DEBUG
    /// Creates an AppState populated with a sample rehab workout for previews.
    static func previewWithWorkout() -> AppState {
        let state = AppState()
        let exercises = [
            Exercise(name: "Wall Sit Isometric Hold", movementPattern: "squat", movementTags: ["isometric"], primaryMuscles: ["quadriceps"], equipment: ["Bodyweight"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low", isRehab: true),
            Exercise(name: "Banded Terminal Knee Extension", movementPattern: "rehab", primaryMuscles: ["quadriceps"], equipment: ["Resistance Band"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low", isRehab: true),
            Exercise(name: "Seated Leg Curl", movementPattern: "hinge", movementTags: ["isolation"], primaryMuscles: ["hamstrings"], equipment: ["Machine"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low", isPrehab: true),
            Exercise(name: "Standing Calf Raise", movementPattern: "squat", movementTags: ["isolation"], primaryMuscles: ["calves"], equipment: ["Bodyweight"], difficulty: "Beginner"),
            Exercise(name: "Lat Pulldown", movementPattern: "pull", movementTags: ["compound"], primaryMuscles: ["lats"], equipment: ["Cable Machine"], difficulty: "Intermediate"),
        ]
        state.selectedInjuries = [
            Injury(name: "Patellar Tendinitis", bodyPart: .kneeLeft, severity: .moderate)
        ]
        state.generatedWorkout = [
            WorkoutItem(id: UUID(), exercise: exercises[0], sets: 5, reps: "30-45 sec", reason: "Isometric hold — reduces pain and maintains activation around your left knee without joint movement."),
            WorkoutItem(id: UUID(), exercise: exercises[1], sets: 3, reps: "10-15", reason: "Rehab exercise targeting your left knee — controlled loading to promote tissue healing."),
            WorkoutItem(id: UUID(), exercise: exercises[2], sets: 2, reps: "12-15", reason: "Activation exercise for muscles around your left knee — light neuromuscular priming.", isSubstitution: true, modificationReason: "Safer alternative for patellar loading"),
            WorkoutItem(id: UUID(), exercise: exercises[3], sets: 3, reps: "12-15", reason: "Light strengthening away from your left knee to maintain overall fitness during recovery."),
            WorkoutItem(id: UUID(), exercise: exercises[4], sets: 3, reps: "12-15", reason: "Pull that works away from your injured left knee."),
        ]
        return state
    }
    #endif

    private func updateFilteredExercises() {
        let tolerance = InjuryToleranceBuilder.build(from: selectedInjuries)
        let result = ExerciseFilterService().filterWithSubstitutions(
            exercises: allExercises,
            selectedMuscles: selectedMuscles,
            selectedInjuries: selectedInjuries,
            contraindications: contraindicationsByExercise,
            modifications: exerciseModifications,
            injuryTolerance: tolerance
        )
        filteredExercises = result.exercises
        lastSubstitutions = result.substitutions
    }
}

enum AppTab: Int, Hashable, CaseIterable {
    case home = 0
    case body = 1
    case programs = 2
    case profile = 3

    var title: String {
        switch self {
        case .home: "Home"
        case .body: "Body"
        case .programs: "Programs"
        case .profile: "You"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .body: "figure.stand"
        case .programs: "list.bullet.rectangle.portrait"
        case .profile: "person.fill"
        }
    }
}
