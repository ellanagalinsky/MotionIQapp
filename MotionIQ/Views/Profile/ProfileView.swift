import SwiftUI

struct ProfileView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = ProfileViewModel()

    var body: some View {
        AppLayout {
            ScrollView {
                VStack(spacing: DesignSystem.Spacing.large) {
                    // User info
                    if let user = appState.currentUser {
                        UserInfoSection(user: user) {
                            viewModel.beginEditing(user: user)
                        }

                        InjuryListSection(injuries: user.injuries)

                        EquipmentSection(equipment: user.equipment)
                    }

                    SettingsSection {
                        appState.signOut()
                    }
                }
                .padding(.vertical, DesignSystem.Spacing.medium)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Profile")
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .sheet(isPresented: $viewModel.isEditingProfile) {
            EditProfileSheet(viewModel: viewModel) {
                if let user = appState.currentUser {
                    appState.currentUser = viewModel.buildUpdatedUser(from: user)
                }
                viewModel.finishEditing()
            }
        }
    }
}

#Preview {
    NavigationStack {
        ProfileView()
    }
    .environment({
        let state = AppState()
        state.currentUser = User(
            name: "Ellana",
            experienceLevel: .intermediate,
            goals: [.strength, .hypertrophy],
            injuries: [
                Injury(bodyPart: .lowerBack, severity: .moderate, notes: "Herniated disc L4-L5")
            ],
            equipment: [.bodyweight, .barbell, .dumbbell, .bench, .rack]
        )
        return state
    }())
}
