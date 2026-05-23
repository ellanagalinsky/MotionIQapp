import SwiftUI

@Observable
class HomeViewModel {
    var activeProgram: Program?
    var todayWorkout: Workout?
    var weekProgress: Double = 0
    var totalWorkoutsCompleted: Int = 0
    var currentStreak: Int = 0

    func loadData(for user: User?, programs: [Program]) {
        activeProgram = programs.first(where: \.isActive)
        if let program = activeProgram {
            let weekWorkouts = program.workouts(forWeek: program.currentWeek)
            todayWorkout = weekWorkouts.first { !$0.isCompleted }
            weekProgress = program.completionPercentage
        } else {
            todayWorkout = nil
            weekProgress = 0
        }
    }
}
