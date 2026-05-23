import SwiftUI

struct ProgramGeneratingView: View {
    @State private var dotCount = 0
    
    var body: some View {
        VStack(spacing: MIQSpacing.xl) {
            Spacer()
            
            ProgressView()
                .controlSize(.large)
                .tint(MIQColors.accent)
            
            VStack(spacing: MIQSpacing.sm) {
                Text("Building Your Program")
                    .font(MIQTypography.title)
                
                Text("Our AI is creating a personalized training plan based on your goals, experience, and limitations\(String(repeating: ".", count: dotCount))")
                    .font(MIQTypography.callout)
                    .foregroundStyle(MIQColors.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, MIQSpacing.xl)
            }
            
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                GeneratingStepRow(icon: "shield.checkered", text: "Filtering exercises for safety", isDone: true)
                GeneratingStepRow(icon: "brain.head.profile", text: "Optimizing workout splits", isDone: dotCount > 1)
                GeneratingStepRow(icon: "chart.line.uptrend.xyaxis", text: "Planning progressive overload", isDone: dotCount > 2)
            }
            .padding(MIQSpacing.md)
            
            Spacer()
        }
        .background(DesignSystem.Colors.background.ignoresSafeArea())
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                dotCount = (dotCount + 1) % 4
            }
        }
    }
}

private struct GeneratingStepRow: View {
    let icon: String
    let text: String
    let isDone: Bool
    
    var body: some View {
        HStack(spacing: MIQSpacing.sm) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle.dotted")
                .foregroundStyle(isDone ? MIQColors.accent : MIQColors.tertiaryText)
            
            Text(text)
                .font(MIQTypography.callout)
                .foregroundStyle(isDone ? MIQColors.primaryText : MIQColors.tertiaryText)
        }
    }
}

#Preview {
    ProgramGeneratingView()
}
