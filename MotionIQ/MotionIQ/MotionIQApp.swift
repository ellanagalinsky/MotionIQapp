import SwiftUI

@main
struct MotionIQApp: App {
    @State private var appState = AppState()
    @State private var themeManager = MIQThemeManager()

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
            .environment(themeManager)
            .preferredColorScheme(themeManager.preferredColorScheme)
            .task {
                await appState.restoreSession()
                await appState.loadExercises()
                await appState.loadPrograms()
                await appState.strengthProfile.loadFromSupabase()
            }
            // Email links (confirm address, reset password) open the app as motioniq://…
            .onOpenURL { url in
                Task { await appState.handleAuthLink(url) }
            }
            // A reset link signed the person in; now they choose the new password
            .sheet(item: $appState.passwordResetUser) { user in
                ResetPasswordView(
                    email: user.email,
                    onDone: { appState.finishPasswordReset() },
                    onCancel: { appState.cancelPasswordReset() }
                )
                .interactiveDismissDisabled()
            }
        }
    }
}
