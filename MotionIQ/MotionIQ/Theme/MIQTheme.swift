import SwiftUI

// MARK: - View Modifiers

struct MIQCardStyle: ViewModifier {
    var padding: CGFloat = MIQSpacing.lg

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                    .fill(DesignSystem.Colors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                    .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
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
    func miqCard(padding: CGFloat = MIQSpacing.lg) -> some View {
        modifier(MIQCardStyle(padding: padding))
    }

    func miqScreen() -> some View {
        modifier(MIQScreenStyle())
    }
}
