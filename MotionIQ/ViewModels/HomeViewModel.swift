import SwiftUI

@Observable
class HomeViewModel {
    var activeProgram: Program?
    var todayWorkout: Workout?
    var weekProgress: Double = 0
    var totalWorkoutsCompleted: Int = 0
    var currentStreak: Int = 0
    
    func loadData(for user: User?) {
        // In the future, fetch from API. For now, use mock data.
        activeProgram = ExerciseRepository.activeProgram()
        if let program = activeProgram {
            let weekWorkouts = program.workouts(forWeek: program.currentWeek)
            // Find today's workout (first incomplete one)
            todayWorkout = weekWorkouts.first { !$0.isCompleted }
            weekProgress = program.completionPercentage
        }
        totalWorkoutsCompleted = 12
        currentStreak = 5
    }
}
