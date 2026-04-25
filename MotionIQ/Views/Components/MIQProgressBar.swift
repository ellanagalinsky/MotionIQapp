import SwiftUI

struct MIQProgressBar: View {
    let progress: Double
    var height: CGFloat = 6
    var backgroundColor: Color = Color.white.opacity(0.1)
    var foregroundColor: Color = MIQColors.accent
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(backgroundColor)
                
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(foregroundColor)
                    .frame(width: geometry.size.width * min(max(progress, 0), 1))
                    .animation(.easeInOut(duration: 0.3), value: progress)
            }
        }
        .frame(height: height)
    }
}

#Preview {
    VStack(spacing: 20) {
        MIQProgressBar(progress: 0.3)
        MIQProgressBar(progress: 0.7, foregroundColor: MIQColors.accentBlue)
        MIQProgressBar(progress: 1.0, height: 10)
    }
    .padding()
}
