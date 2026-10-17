import SwiftUI

struct UserInfoSection: View {
    let user: User
    var isGuest = false
    let onEdit: () -> Void
    var onCreateAccount: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.lg) {
            HStack(spacing: MIQSpacing.md) {
                Text(user.name.prefix(1).uppercased())
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: "06110E"))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Color.miqAccent))

                VStack(alignment: .leading, spacing: 3) {
                    Text(user.name)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.miqTextPrimary)
                    Text(isGuest ? "Guest · nothing is saved" : (user.email.isEmpty ? user.experienceLevel.displayName : user.email))
                        .font(.miqBodySm)
                        .foregroundStyle(Color.miqTextSecondary)
                        .lineLimit(1)
                }

                Spacer()

                MIQRoundButton(systemImage: "pencil", action: onEdit)
            }

            if isGuest, let onCreateAccount {
                Button(action: onCreateAccount) {
                    HStack(spacing: MIQSpacing.sm) {
                        Image(systemName: "icloud.and.arrow.up")
                            .font(.system(size: 16, weight: .bold))
                        Text("Create an account to save your programs")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(Color(hex: "06110E"))
                    .padding(.horizontal, MIQSpacing.md)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.miqAccent))
                }
                .buttonStyle(ScaleButtonStyle())
            } else if !user.goals.isEmpty {
                MIQChipFlow {
                    ForEach(user.goals) { goal in
                        Text(goal.displayName)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.miqTextSecondary)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(Capsule().fill(Color.miqSurfaceOverlay))
                    }
                }
            }
        }
        .padding(MIQSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.miqSurfaceElevated)
        )
    }
}
