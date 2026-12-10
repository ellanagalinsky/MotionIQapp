import SwiftUI

@Observable
class ProgramViewModel {
    var showingBuilder = false

    /// Goal pre-selected when the builder opens. Set by tapping a
    /// program-option card in the Programs tab.
    var prefilledGoal: Goal?

    /// Reference to shared programs in AppState.
    private weak var appState: AppState?

    /// Maximum simultaneous active programs: one on the free app; Pro runs
    /// a few in parallel (e.g. Strength + Rehab). See `ProLimits`.
    var maxActivePrograms: Int {
        appState?.maxActivePrograms ?? ProLimits.freeActivePrograms
    }

    var programs: [Program] {
        get { appState?.programs ?? [] }
        set { appState?.programs = newValue }
    }

    func bind(to appState: AppState) {
        self.appState = appState
    }

    /// All currently active programs (up to `maxActivePrograms`).
    var activePrograms: [Program] {
        programs.filter(\.isActive)
    }

    /// Programs that are no longer active (cancelled / completed / archived).
    var pastPrograms: [Program] {
        programs.filter { !$0.isActive }
    }

    /// True if the user has already reached the active-program cap.
    var atActiveCap: Bool {
        activePrograms.count >= maxActivePrograms
    }

    /// Toggles a program's active state. Respects the cap when
    /// trying to activate a program that's currently inactive.
    func toggleActive(_ program: Program) {
        guard let idx = programs.firstIndex(where: { $0.id == program.id }) else { return }
        if programs[idx].isActive {
            programs[idx].isActive = false
        } else if !atActiveCap {
            programs[idx].isActive = true
            if programs[idx].startedAt == nil { programs[idx].startedAt = Date() }
        }
    }

    /// Adds a newly-built program via `AppState.addProgram` so the
    /// activation rules (and the active-program cap) are applied in
    /// exactly one place — never duplicated across screens.
    func addProgram(_ program: Program) {
        appState?.addProgram(program)
    }

    /// Permanently removes a program from the user's library, on the
    /// server as well for a signed-in person.
    func deleteProgram(_ program: Program) {
        appState?.deleteProgram(program)
    }

    /// Marks a program as cancelled — keeps it in history (inactive)
    /// so the user can see what they were doing without resuming it.
    func cancelProgram(_ program: Program) {
        guard let idx = programs.firstIndex(where: { $0.id == program.id }) else { return }
        programs[idx].isActive = false
    }

    // MARK: - Workout Customization

    /// Replaces the workout for a specific (program, week, day). Used by
    /// the workout-edit sheet to commit changes back to the program.
    func replaceWorkout(_ workout: Workout, in programID: UUID) {
        guard let pIdx = programs.firstIndex(where: { $0.id == programID }) else { return }
        guard let wIdx = programs[pIdx].workouts.firstIndex(where: { $0.id == workout.id })
        else { return }
        programs[pIdx].workouts[wIdx] = workout
    }

    /// Removes a workout from a program entirely.
    func removeWorkout(_ workout: Workout, from programID: UUID) {
        guard let pIdx = programs.firstIndex(where: { $0.id == programID }) else { return }
        programs[pIdx].workouts.removeAll { $0.id == workout.id }
    }

    /// Adds a custom workout to a program (e.g. for an extra training day).
    func addWorkout(_ workout: Workout, to programID: UUID) {
        guard let pIdx = programs.firstIndex(where: { $0.id == programID }) else { return }
        programs[pIdx].workouts.append(workout)
    }
}
