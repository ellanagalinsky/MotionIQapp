import SwiftUI

struct AppLayout<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()

            content
                .padding(.horizontal, MIQSpacing.lg)
        }
    }
}
