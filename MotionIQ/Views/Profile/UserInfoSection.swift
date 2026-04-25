import SwiftUI

struct UserInfoSection: View {
    let user: User
    let onEdit: () -> Void
    
    var body: some View {
        MIQCard {
            VStack(spacing: MIQSpacing.md) {
                HStack {
                    // Avatar
                    Circle()
                        .fill(MIQColors.accent.opacity(0.2))
                        .frame(width: 60, height: 60)
                        .overlay {
                            Text(user.name.prefix(1).uppercased())
                                .font(MIQTypography.title)
                                .foregroundStyle(MIQColors.accent)
                        }
                    
                    VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                        Text(user.name)
                            .font(MIQTypography.title3)
                        
                        HStack(spacing: MIQSpacing.xs) {
                            Label(user.experienceLevel.displayName, systemImage: user.experienceLevel.icon)
                                .font(MIQTypography.caption)
                                .foregroundStyle(MIQColors.secondaryText)
                        }
                    }
                    
                    Spacer()
                    
                    Button(action: onEdit) {
                        Image(systemName: "pencil.circle")
                            .font(.title2)
                            .foregroundStyle(MIQColors.accent)
                    }
                }
                
                // Goals
                if !user.goals.isEmpty {
                    HStack(spacing: MIQSpacing.xxs) {
                        ForEach(user.goals) { goal in
                            Label(goal.displayName, systemImage: goal.icon)
                                .font(MIQTypography.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(MIQColors.accent.opacity(0.12))
                                .clipShape(Capsule())
                        }
                    }
                }
                
                HStack(spacing: MIQSpacing.md) {
                    Text("Member since \(user.createdAt.shortFormatted)")
                        .font(MIQTypography.caption2)
                        .foregroundStyle(MIQColors.tertiaryText)
                    Spacer()
                }
            }
        }
    }
}
