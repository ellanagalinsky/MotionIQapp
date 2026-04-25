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
            VStack(spacing: MIQSpacing.sm) {
                Text("Rest")
                    .font(MIQTypography.caption)
                    .foregroundStyle(MIQColors.secondaryText)
                
                Text(timeString)
                    .font(MIQTypography.timer)
                    .foregroundStyle(remainingSeconds <= 10 ? MIQColors.warning : MIQColors.primaryText)
                
                MIQProgressBar(
                    progress: Double(seconds - remainingSeconds) / Double(seconds),
                    foregroundColor: remainingSeconds <= 10 ? MIQColors.warning : MIQColors.accent
                )
                
                HStack(spacing: MIQSpacing.md) {
                    Button {
                        remainingSeconds = max(0, remainingSeconds - 15)
                    } label: {
                        Text("-15s")
                            .font(MIQTypography.caption)
                            .padding(.horizontal, MIQSpacing.sm)
                            .padding(.vertical, MIQSpacing.xxs)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Capsule())
                    }
                    
                    Button {
                        onComplete()
                    } label: {
                        Text("Skip")
                            .font(MIQTypography.headline)
                            .foregroundStyle(MIQColors.accent)
                    }
                    
                    Button {
                        remainingSeconds += 15
                    } label: {
                        Text("+15s")
                            .font(MIQTypography.caption)
                            .padding(.horizontal, MIQSpacing.sm)
                            .padding(.vertical, MIQSpacing.xxs)
                            .background(Color.white.opacity(0.08))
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
