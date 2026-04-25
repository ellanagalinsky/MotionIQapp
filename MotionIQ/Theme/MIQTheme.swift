import SwiftUI

// MARK: - View Modifiers

struct MIQCardStyle: ViewModifier {
    var padding: CGFloat = MIQSpacing.md
    
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                    .background(
                        RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
    }
}

struct MIQScreenStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(DesignSystem.Colors.background.ignoresSafeArea())
    }
}

extension View {
    func miqCard(padding: CGFloat = MIQSpacing.md) -> some View {
        modifier(MIQCardStyle(padding: padding))
    }
    
    func miqScreen() -> some View {
        modifier(MIQScreenStyle())
    }
}
