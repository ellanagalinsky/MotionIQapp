import SwiftUI

/// The small mark on anything the free app does not include.
struct ProTag: View {
    var body: some View {
        Text("PRO")
            .font(.system(size: 10, weight: .heavy, design: .rounded))
            .tracking(0.8)
            .foregroundStyle(Color(hex: "06110E"))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.miqAccent))
            .accessibilityLabel("Part of Pro")
    }
}

private struct PaywallPresenter: ViewModifier {
    @Environment(AppState.self) private var appState
    @Binding var feature: ProFeature?

    func body(content: Content) -> some View {
        content.sheet(item: $feature) { feature in
            PaywallView(highlight: feature)
                .environment(appState)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }
}

private struct PaywallToggle: ViewModifier {
    @Environment(AppState.self) private var appState
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            PaywallView()
                .environment(appState)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }
}

extension View {
    /// Opens the purchase screen when `feature` is set to what the person
    /// just reached for. Attach it to the screen that sets it: a sheet has
    /// to be presented from the screen on top, so each screen that can ask
    /// for Pro carries its own.
    func proPaywall(_ feature: Binding<ProFeature?>) -> some View {
        modifier(PaywallPresenter(feature: feature))
    }

    /// Opens the purchase screen with nothing singled out.
    func proPaywall(isPresented: Binding<Bool>) -> some View {
        modifier(PaywallToggle(isPresented: isPresented))
    }
}
