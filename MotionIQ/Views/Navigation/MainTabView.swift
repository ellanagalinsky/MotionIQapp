import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MainTabView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        @Bindable var appState = appState
        
        TabView(selection: $appState.selectedTab) {
            Tab("Home", systemImage: "house", value: .home) {
                NavigationStack {
                    HomeView()
                }
            }
            
            Tab("Programs", systemImage: "calendar", value: .programs) {
                NavigationStack {
                    ProgramsListView()
                }
            }
            
            Tab("Body Map", systemImage: "figure.stand", value: .bodyMap) {
                NavigationStack {
                    BodySelectionView()
                }
            }
            
            Tab("Profile", systemImage: "person.crop.circle", value: .profile) {
                NavigationStack {
                    ProfileView()
                }
            }
        }
        .tint(MIQColors.accent)
        .background(DesignSystem.Colors.background.ignoresSafeArea())
        .onAppear {
            #if canImport(UIKit)
            let tabBarAppearance = UITabBarAppearance()
            tabBarAppearance.configureWithOpaqueBackground()
            tabBarAppearance.backgroundColor = UIColor.black
            UITabBar.appearance().standardAppearance = tabBarAppearance
            UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance

            let navBarAppearance = UINavigationBarAppearance()
            navBarAppearance.configureWithTransparentBackground()
            navBarAppearance.titleTextAttributes = [.foregroundColor: UIColor.white]
            navBarAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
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
