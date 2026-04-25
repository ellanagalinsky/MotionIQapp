import SwiftUI

struct MIQCard<Content: View>: View {
    let content: Content
    var padding: CGFloat
    
    init(padding: CGFloat = MIQSpacing.md, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }
    
    var body: some View {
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

#Preview {
    VStack(spacing: 16) {
        MIQCard {
            HStack {
                VStack(alignment: .leading) {
                    Text("Card Title")
                        .font(MIQTypography.headline)
                    Text("Card description text")
                        .font(MIQTypography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.secondary)
            }
        }
        
        MIQCard(padding: MIQSpacing.lg) {
            Text("Larger padding card")
                .font(MIQTypography.body)
        }
    }
    .padding()
}
