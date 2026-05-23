import SwiftUI

struct SetTrackerView: View {
    let workoutExercise: WorkoutExercise
    @State private var completedSets: Set<Int> = []
    
    var body: some View {
        MIQCard {
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                Text("Set Tracker")
                    .font(MIQTypography.headline)
                
                ForEach(1...workoutExercise.sets, id: \.self) { setNumber in
                    HStack {
                        Button {
                            if completedSets.contains(setNumber) {
                                completedSets.remove(setNumber)
                            } else {
                                completedSets.insert(setNumber)
                            }
                        } label: {
                            Image(systemName: completedSets.contains(setNumber) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(completedSets.contains(setNumber) ? MIQColors.accent : MIQColors.tertiaryText)
                                .font(.title3)
                        }
                        
                        Text("Set \(setNumber)")
                            .font(MIQTypography.body)
                            .foregroundStyle(completedSets.contains(setNumber) ? MIQColors.secondaryText : MIQColors.primaryText)
                            .strikethrough(completedSets.contains(setNumber))
                        
                        Spacer()
                        
                        Text(workoutExercise.reps)
                            .font(MIQTypography.callout)
                            .foregroundStyle(MIQColors.secondaryText)
                    }
                    .padding(.vertical, MIQSpacing.xxs)
                    
                    if setNumber < workoutExercise.sets {
                        Divider()
                    }
                }
            }
        }
    }
}
