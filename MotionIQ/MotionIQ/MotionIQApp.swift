import SwiftUI

@main
struct MotionIQApp: App {
    @State private var appState = AppState()
    @State private var themeManager = MIQThemeManager()
    @Environment(\.scenePhase) private var scenePhase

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
                // Programmes first: the copy on the device is on screen at
                // once, without waiting for the exercise catalog
                await appState.loadPrograms()
                await appState.loadExercises()
                await appState.strengthProfile.loadFromSupabase()
                // Programmes just loaded may have been planned for an injury
                // state that has since moved on
                await appState.replanProgramsIfInjuriesChanged()
            }
            // Whether this person has Pro. Apple's record is on the device,
            // so this does not wait for the network or for the tasks above.
            .task {
                #if DEBUG
                // The unit tests run inside the app and bring Apple's test
                // store with them. It only takes if the app has not already
                // asked the App Store anything, so the app stays quiet then.
                if ProStore.isHostingTests { return }
                #endif
                await appState.pro.start()
            }
            // A subscription can run out while the app is in the background
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await appState.pro.appBecameActive() } }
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
