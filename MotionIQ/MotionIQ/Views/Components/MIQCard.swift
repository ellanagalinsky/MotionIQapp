import SwiftUI

struct MIQCard<Content: View>: View {
    let content: Content
    var padding: CGFloat
    var showShadow: Bool
    @Environment(\.colorScheme) private var colorScheme

    init(
        padding: CGFloat = MIQSpacing.cardPadding,
        showShadow: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.showShadow = showShadow
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                    .fill(colorScheme == .dark ? Color.miqSurface : Color.miqSurfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                    .stroke(Color.miqBorder, lineWidth: 0.5)
            )
            .shadow(
                color: (showShadow && colorScheme == .light)
                    ? Color.black.opacity(0.05)
                    : Color.clear,
                radius: 8, x: 0, y: 2
            )
    }
}

#Preview {
    VStack(spacing: 16) {
        MIQCard {
            HStack {
                VStack(alignment: .leading) {
                    Text("Card Title")
                        .font(DesignSystem.Typography.headline)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                    Text("Card description text")
                        .font(DesignSystem.Typography.caption)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
        }
    }
    .padding()
    .background(DesignSystem.Colors.background)
}
