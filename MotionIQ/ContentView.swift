import SwiftUI

/// Root view kept for backwards compatibility.
/// The app entry point is now in MotionIQApp, which routes
/// directly to OnboardingContainerView or MainTabView.
struct ContentView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        if appState.needsOnboarding {
            OnboardingContainerView()
        } else {
            MainTabView()
        }
    }
}

#Preview {
    ContentView()
        .environment(AppState())
}
