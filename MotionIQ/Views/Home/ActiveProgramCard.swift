import SwiftUI

struct ActiveProgramCard: View {
    let program: Program
    
    var body: some View {
        MIQCard {
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                HStack {
                    VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                        Text(program.name)
                            .font(MIQTypography.headline)
                        
                        HStack(spacing: MIQSpacing.xs) {
                            Label(program.goal.displayName, systemImage: program.goal.icon)
                            Text("--")
                            Text(program.lengthWeeks.displayName)
                        }
                        .font(MIQTypography.caption)
                        .foregroundStyle(MIQColors.secondaryText)
                    }
                    
                    Spacer()
                    
                    // Week indicator
                    VStack(spacing: 2) {
                        Text("Week")
                            .font(MIQTypography.caption)
                            .foregroundStyle(MIQColors.secondaryText)
                        Text("\(program.currentWeek)")
                            .font(MIQTypography.metric)
                            .foregroundStyle(MIQColors.accent)
                        Text("of \(program.lengthWeeks.rawValue)")
                            .font(MIQTypography.caption2)
                            .foregroundStyle(MIQColors.tertiaryText)
                    }
                }
                
                // Progress bar
                VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                    MIQProgressBar(progress: program.completionPercentage)
                    
                    Text("\(Int(program.completionPercentage * 100))% complete")
                        .font(MIQTypography.caption2)
                        .foregroundStyle(MIQColors.tertiaryText)
                }
            }
        }
    }
}
