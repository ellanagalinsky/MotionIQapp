import SwiftUI

struct ProfileView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = ProfileViewModel()
    @State private var editingInjury: Injury?

    var body: some View {
        AppLayout {
            ScrollView {
                VStack(spacing: DesignSystem.Spacing.large) {
                    // User info
                    if let user = appState.currentUser {
                        UserInfoSection(user: user) {
                            viewModel.beginEditing(user: user)
                        }

                        InjuryListSection(
                            injuries: user.injuries,
                            onEdit: { injury in
                                editingInjury = injury
                            },
                            onRemove: { injury in
                                appState.currentUser?.injuries.removeAll { $0.id == injury.id }
                                appState.selectedInjuries.removeAll { $0.id == injury.id }
                            }
                        )

                        EquipmentSection(equipment: user.equipment)
                    }

                    SavedExercisesSection()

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
        .navigationDestination(for: Exercise.self) { exercise in
            ExerciseDetailView(exercise: exercise)
        }
        .sheet(item: $editingInjury) { injury in
            InjuryDetailSheet(
                bodyPart: injury.bodyPart,
                existingInjury: injury,
                onSave: { updated in
                    if let idx = appState.currentUser?.injuries.firstIndex(where: { $0.id == updated.id }) {
                        appState.currentUser?.injuries[idx] = updated
                    }
                    if let idx = appState.selectedInjuries.firstIndex(where: { $0.id == updated.id }) {
                        appState.selectedInjuries[idx] = updated
                    }
                },
                onRemove: {
                    appState.currentUser?.injuries.removeAll { $0.id == injury.id }
                    appState.selectedInjuries.removeAll { $0.id == injury.id }
                }
            )
            .environment(appState)
        }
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
