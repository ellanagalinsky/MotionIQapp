import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MainTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.scenePhase) private var scenePhase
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

        }
        // Describing an injury: the Body tab asks for this sheet after a
        // region is tapped. It used to be a floating panel sized for a
        // desktop window; on a phone its Save and Cancel sat off-screen.
        .sheet(item: $appState.injuryPanelBodyPart, onDismiss: {
            appState.pendingInjuryCatalogId = nil
        }) { part in
            let side = sideFromHint(appState.injuryPanelBodySide)
            let existing = existingInjury(for: part, side: side)
            InjuryEntrySheet(
                bodyPart: part,
                side: existing?.side ?? side,
                existing: existing,
                suggestedCatalogId: appState.pendingInjuryCatalogId,
                onSave: { appState.saveInjury($0) },
                onRemove: { if let existing { appState.removeInjury(existing) } }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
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
                Task {
                    await appState.replanProgramsIfInjuriesChanged()
                    // Anything that could not be sent earlier (no signal)
                    await appState.syncProgramsNow()
                }
            } else {
                // Leaving the app: save programme changes now
                appState.flushProgramSync()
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

    /// The injury already recorded at a tapped spot, if any. A body part that
    /// is itself one side (the left knee) holds one injury whatever side label
    /// it was saved with. The chest and back are one body part for both
    /// sides, so there the side has to match: a right pec is not the left pec.
    private func existingInjury(for part: BodyPart, side: Side) -> Injury? {
        if let exact = appState.selectedInjuries.first(where: {
            $0.bodyPart == part && $0.side == side
        }) { return exact }
        let name = part.displayName
        guard name.hasPrefix("Left ") || name.hasPrefix("Right ") else { return nil }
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
