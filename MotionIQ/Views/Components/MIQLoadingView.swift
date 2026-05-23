import SwiftUI

struct MIQLoadingView: View {
    var message: String = "Loading..."
    
    var body: some View {
        VStack(spacing: MIQSpacing.md) {
            ProgressView()
                .controlSize(.large)
                .tint(MIQColors.accent)
            
            Text(message)
                .font(MIQTypography.callout)
                .foregroundStyle(MIQColors.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    MIQLoadingView(message: "Generating your program...")
}
