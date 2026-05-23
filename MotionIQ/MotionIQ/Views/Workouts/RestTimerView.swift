import SwiftUI

struct RestTimerView: View {
    let seconds: Int
    let onComplete: () -> Void
    
    @State private var remainingSeconds: Int
    @State private var isRunning = true
    
    init(seconds: Int, onComplete: @escaping () -> Void) {
        self.seconds = seconds
        self.onComplete = onComplete
        _remainingSeconds = State(initialValue: seconds)
    }
    
    var body: some View {
        MIQCard {
            VStack(spacing: DesignSystem.Spacing.small) {
                Text("Rest")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textSecondary)
                
                Text(timeString)
                    .font(MIQTypography.timer)
                    .foregroundStyle(remainingSeconds <= 10 ? DesignSystem.Colors.warning : DesignSystem.Colors.textPrimary)
                
                MIQProgressBar(
                    progress: Double(seconds - remainingSeconds) / Double(seconds),
                    foregroundColor: remainingSeconds <= 10 ? DesignSystem.Colors.warning : DesignSystem.Colors.accent
                )
                
                HStack(spacing: DesignSystem.Spacing.medium) {
                    Button {
                        remainingSeconds = max(0, remainingSeconds - 15)
                    } label: {
                        Text("-15s")
                            .font(DesignSystem.Typography.caption)
                            .padding(.horizontal, DesignSystem.Spacing.small)
                            .padding(.vertical, DesignSystem.Spacing.xxs)
                            .background(DesignSystem.Colors.surface)
                            .clipShape(Capsule())
                    }
                    
                    Button {
                        onComplete()
                    } label: {
                        Text("Skip")
                            .font(DesignSystem.Typography.headline)
                            .foregroundStyle(DesignSystem.Colors.accent)
                    }
                    
                    Button {
                        remainingSeconds += 15
                    } label: {
                        Text("+15s")
                            .font(DesignSystem.Typography.caption)
                            .padding(.horizontal, DesignSystem.Spacing.small)
                            .padding(.vertical, DesignSystem.Spacing.xxs)
                            .background(DesignSystem.Colors.surface)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .task {
            while remainingSeconds > 0 && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                remainingSeconds -= 1
            }
            if remainingSeconds <= 0 {
                onComplete()
            }
        }
    }
    
    private var timeString: String {
        let mins = remainingSeconds / 60
        let secs = remainingSeconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
