import SwiftUI

struct QuickStatsCard: View {
    let workoutsCompleted: Int
    let currentStreak: Int
    let activeInjuries: Int
    
    var body: some View {
        HStack(spacing: MIQSpacing.sm) {
            StatItem(
                value: "\(workoutsCompleted)",
                label: "Workouts",
                icon: "dumbbell",
                color: MIQColors.accent
            )
            
            StatItem(
                value: "\(currentStreak)",
                label: "Day Streak",
                icon: "flame",
                color: MIQColors.warning
            )
            
            StatItem(
                value: "\(activeInjuries)",
                label: "Injuries",
                icon: "bandage",
                color: activeInjuries > 0 ? MIQColors.error : MIQColors.success
            )
        }
    }
}

private struct StatItem: View {
    let value: String
    let label: String
    let icon: String
    let color: Color
    
    var body: some View {
        MIQCard {
            VStack(spacing: MIQSpacing.xxs) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(color)
                
                Text(value)
                    .font(MIQTypography.metricSmall)
                    .foregroundStyle(MIQColors.primaryText)
                
                Text(label)
                    .font(MIQTypography.caption2)
                    .foregroundStyle(MIQColors.secondaryText)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
