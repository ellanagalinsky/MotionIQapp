import SwiftUI

struct MIQProgressBar: View {
    let progress: Double
    var height: CGFloat = 4
    var backgroundColor: Color = DesignSystem.Colors.surface
    var foregroundColor: Color = DesignSystem.Colors.accent

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(backgroundColor)

                RoundedRectangle(cornerRadius: height / 2)
                    .fill(foregroundColor)
                    .frame(width: geometry.size.width * min(max(progress, 0), 1))
                    .animation(DesignSystem.Animation.smooth, value: progress)
            }
        }
        .frame(height: height)
    }
}

#Preview {
    VStack(spacing: MIQSpacing.xl) {
        MIQProgressBar(progress: 0.3)
        MIQProgressBar(progress: 0.7)
        MIQProgressBar(progress: 1.0, height: 6)
    }
    .padding()
    .background(DesignSystem.Colors.background)
}
