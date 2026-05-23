import SwiftUI

struct FloatingActionButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 56, height: 56)
                .background(
                    Circle()
                        .fill(DesignSystem.Colors.accent)
                )
                .shadow(color: DesignSystem.Colors.accent.opacity(0.3), radius: 16, y: 6)
        }
        .buttonStyle(ScaleButtonStyle())
    }
}
