import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MainTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.scenePhase) private var scenePhase
    @State private var panelPosition: CGPoint = CGPoint(x: 240, y: 360)
    @State private var showCheckIn = false
    @State private var showBuilderAfterCheckIn = false

    private let tabs: [(AppTab, String, String, String)] = [
        (.home,     "house",            "house.fill",           "Home"),
        (.body,     "figure.arms.open", "figure.arms.open",     "Body"),
        (.programs, "calendar",         "calendar.fill",        "Programs"),
        (.profile,  "person",           "person.fill",          "Profile"),
    ]

    var body: some View {
        @Bindable var appState = appState

        ZStack(alignment: .bottom) {
            // Content — switch-based navigation, padded so scroll content
            // clears the custom tab bar (bar height ~82pt incl. home indicator).
            ZStack {
                switch appState.selectedTab {
                case .home:
                    NavigationStack { HomeView() }
                case .body:
                    NavigationStack { BodySelectionView() }
                case .programs:
                    NavigationStack { ProgramsListView() }
                case .profile:
                    NavigationStack { ProfileView() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: appState.isTabBarHidden ? 0 : 82)
            }

            // Custom minimal tab bar
            if !appState.isTabBarHidden {
                MIQTabBar(tabs: tabs, selection: $appState.selectedTab)
                    .zIndex(100)
                    .transition(.move(edge: .bottom))
            }

            // Floating injury panel
            if let part = appState.injuryPanelBodyPart {
                let sideHint = sideFromHint(appState.injuryPanelBodySide)
                InjuryDetailSheet(
                    bodyPart: part,
                    existingInjury: existingInjury(for: part, side: sideHint),
                    position: $panelPosition,
                    onSave: { injury in
                        let stamped = injury.with(side: sideHint)
                        let idx = appState.selectedInjuries.firstIndex {
                            $0.bodyPart == part && $0.side == sideHint
                        }
                        if let idx {
                            appState.selectedInjuries[idx] = stamped
                        } else {
                            appState.selectedInjuries.append(stamped)
                        }
                        appState.currentUser?.injuries = appState.selectedInjuries
                        appState.injuryPanelBodyPart = nil
                    },
                    onRemove: {
                        appState.selectedInjuries.removeAll {
                            $0.bodyPart == part && $0.side == sideHint
                        }
                        appState.currentUser?.injuries = appState.selectedInjuries
                        appState.injuryPanelBodyPart = nil
                    }
                )
                .position(x: panelPosition.x, y: panelPosition.y)
                .zIndex(1000)
            }
        }
        // Straight after setup: build the program the person asked for
        .sheet(item: $appState.pendingProgramRequest) { request in
            ProgramBuilderView(initialGoal: request.goal, initialDuration: request.length) { program in
                appState.addProgram(program)
            }
        }
        // Each new day: how do you feel, how are your injuries. Someone with no
        // program yet is offered the builder once the check-in is out of the way.
        .sheet(isPresented: $showCheckIn, onDismiss: {
            if appState.programs.isEmpty && appState.pendingProgramRequest == nil { showBuilderAfterCheckIn = true }
        }) {
            CheckInSheet()
        }
        .sheet(isPresented: $showBuilderAfterCheckIn) {
            ProgramBuilderView { program in
                appState.addProgram(program)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                appState.syncProgramWeeks()
                showCheckIn = appState.needsCheckInToday
                // Rehab phases also move with time (two and six weeks from
                // onset), so a day away can be enough to change the plan
                Task { await appState.replanProgramsIfInjuriesChanged() }
            }
        }
        .onChange(of: appState.pendingProgramRequest) { _, request in
            if request == nil { showCheckIn = appState.needsCheckInToday }
        }
        .onAppear {
            appState.syncProgramWeeks()
            showCheckIn = appState.needsCheckInToday
            #if canImport(UIKit)
            // Hide the system tab bar entirely — we're using our own.
            UITabBar.appearance().isHidden = true

            let navBarAppearance = UINavigationBarAppearance()
            navBarAppearance.configureWithTransparentBackground()
            let textColor = UIColor(Color.miqTextPrimary)
            navBarAppearance.titleTextAttributes = [.foregroundColor: textColor]
            navBarAppearance.largeTitleTextAttributes = [.foregroundColor: textColor]
            UINavigationBar.appearance().standardAppearance = navBarAppearance
            UINavigationBar.appearance().scrollEdgeAppearance = navBarAppearance
            #endif
        }
    }

    private func sideFromHint(_ hint: BodySide?) -> Side {
        switch hint {
        case .left: return .left
        case .right: return .right
        case .both: return .both
        case .none: return .center
        }
    }

    private func existingInjury(for part: BodyPart, side: Side) -> Injury? {
        if let exact = appState.selectedInjuries.first(where: {
            $0.bodyPart == part && $0.side == side
        }) { return exact }
        return appState.selectedInjuries.first(where: { $0.bodyPart == part })
    }
}

// MARK: - Custom Tab Bar

struct MIQTabBar: View {
    let tabs: [(AppTab, String, String, String)]
    @Binding var selection: AppTab

    var body: some View {
        VStack(spacing: 0) {
            // Full-width hairline separator
            Rectangle()
                .fill(Color.miqBorder)
                .frame(height: 0.5)

            HStack(spacing: 0) {
                ForEach(tabs, id: \.0) { tab, icon, iconFill, label in
                    tabItem(tab: tab, icon: icon, iconFill: iconFill, label: label)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 24) // extra for home indicator
            .background(Color.miqBackground)
        }
    }

    private func tabItem(tab: AppTab, icon: String, iconFill: String, label: String) -> some View {
        let isActive = selection == tab

        return Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 5) {
                // Thin teal line above active tab
                Rectangle()
                    .fill(isActive ? Color.miqAccent : Color.clear)
                    .frame(width: 24, height: 2)
                    .cornerRadius(1)
                    .padding(.bottom, 4)

                Image(systemName: isActive ? iconFill : icon)
                    .font(.system(size: 20, weight: isActive ? .semibold : .regular))
                    .foregroundStyle(isActive ? Color.miqAccent : Color.miqTextTertiary)

                Text(label)
                    .font(.system(size: 10, weight: isActive ? .semibold : .regular))
                    .foregroundStyle(isActive ? Color.miqTextPrimary : Color.miqTextTertiary)
                    .tracking(0.3)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ScaleButtonStyle(pressScale: 0.93))
    }
}

#Preview {
    MainTabView()
        .environment(AppState())
}
