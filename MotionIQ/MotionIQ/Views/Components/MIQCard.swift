import SwiftUI

struct MIQCard<Content: View>: View {
    let content: Content
    var padding: CGFloat

    init(padding: CGFloat = MIQSpacing.lg, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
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
