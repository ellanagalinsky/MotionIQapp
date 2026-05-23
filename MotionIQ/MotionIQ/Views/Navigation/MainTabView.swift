import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MainTabView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState

        TabView(selection: $appState.selectedTab) {
            Tab("Home", systemImage: "house.fill", value: .home) {
                NavigationStack {
                    HomeView()
                }
            }

            Tab("Body", systemImage: "figure.stand", value: .body) {
                NavigationStack {
                    BodySelectionView()
                }
            }

            Tab("Programs", systemImage: "list.bullet.rectangle.portrait", value: .programs) {
                NavigationStack {
                    ProgramsListView()
                }
            }

            Tab("You", systemImage: "person.fill", value: .profile) {
                NavigationStack {
                    ProfileView()
                }
            }
        }
        .tint(DesignSystem.Colors.accent)
        .onAppear {
            #if canImport(UIKit)
            let bg = UIColor(DesignSystem.Colors.background)
            let textColor = UIColor(DesignSystem.Colors.textPrimary)

            let tabBarAppearance = UITabBarAppearance()
            tabBarAppearance.configureWithOpaqueBackground()
            tabBarAppearance.backgroundColor = bg
            tabBarAppearance.shadowColor = .clear
            UITabBar.appearance().standardAppearance = tabBarAppearance
            UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance

            let navBarAppearance = UINavigationBarAppearance()
            navBarAppearance.configureWithTransparentBackground()
            navBarAppearance.titleTextAttributes = [.foregroundColor: textColor]
            navBarAppearance.largeTitleTextAttributes = [.foregroundColor: textColor]
            UINavigationBar.appearance().standardAppearance = navBarAppearance
            UINavigationBar.appearance().scrollEdgeAppearance = navBarAppearance
            #endif
        }
    }
}

#Preview {
    MainTabView()
        .environment(AppState())
}
