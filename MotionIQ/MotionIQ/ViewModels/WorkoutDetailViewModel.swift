import SwiftUI

@Observable
class WorkoutDetailViewModel {
    var workout: Workout
    var activeExerciseIndex: Int?
    var isWorkoutActive = false
    var restTimerSeconds: Int = 0
    var isRestTimerRunning = false
    
    init(workout: Workout) {
        self.workout = workout
    }
    
    var activeExerciseId: UUID? {
        guard let index = activeExerciseIndex,
              workout.exercises.indices.contains(index) else { return nil }
        return workout.exercises[index].id
    }
    
    func startWorkout() {
        isWorkoutActive = true
        activeExerciseIndex = 0
    }
    
    func nextExercise() {
        guard let current = activeExerciseIndex else { return }
        let next = current + 1
        if next < workout.exercises.count {
            activeExerciseIndex = next
        } else {
            completeWorkout()
        }
    }
    
    func previousExercise() {
        guard let current = activeExerciseIndex, current > 0 else { return }
        activeExerciseIndex = current - 1
    }
    
    func completeWorkout() {
        workout.isCompleted = true
        workout.completedAt = Date()
        isWorkoutActive = false
        activeExerciseIndex = nil
    }
    
    func startRestTimer(seconds: Int) {
        restTimerSeconds = seconds
        isRestTimerRunning = true
    }
}
