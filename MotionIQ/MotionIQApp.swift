import SwiftUI

@main
struct MotionIQApp: App {
    @State private var appState = AppState()
    
    var body: some Scene {
        WindowGroup {
            Group {
                if appState.needsOnboarding {
                    OnboardingContainerView()
                } else {
                    MainTabView()
                }
            }
            .environment(appState)
            .preferredColorScheme(.dark)
            .task {
                await ExerciseRepository.shared.refresh()
            }
        }
    }
}
