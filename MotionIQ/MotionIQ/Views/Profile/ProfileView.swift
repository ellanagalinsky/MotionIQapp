import SwiftUI

struct ProfileView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = ProfileViewModel()
    @State private var editingInjury: Injury?
    @State private var isCreatingAccount = false
    @State private var isConfirmingDelete = false
    @State private var isDeleting = false
    @State private var deleteError: String?

    var body: some View {
        AppLayout {
            ScrollView {
                VStack(spacing: DesignSystem.Spacing.large) {
                    // User info
                    if let user = appState.currentUser {
                        UserInfoSection(
                            user: user,
                            isGuest: appState.isGuest,
                            onEdit: { viewModel.beginEditing(user: user) },
                            onCreateAccount: { isCreatingAccount = true }
                        )

                        InjuryListSection(
                            injuries: user.injuries,
                            onEdit: { injury in
                                editingInjury = injury
                            },
                            onRemove: { injury in
                                appState.currentUser?.injuries.removeAll { $0.id == injury.id }
                                appState.selectedInjuries.removeAll { $0.id == injury.id }
                            },
                            onCheckIn: { updated in
                                appState.selectedInjuries = appState.selectedInjuries.map {
                                    $0.id == updated.id ? updated : $0
                                }
                                // Read, then write. Assigning through the optional
                                // chain while the right-hand side reads the same
                                // property is an overlapping access, and the app
                                // stopped on it every time a check-in was saved.
                                if var user = appState.currentUser {
                                    user.injuries = user.injuries.map { $0.id == updated.id ? updated : $0 }
                                    appState.currentUser = user
                                }
                            }
                        )

                        EquipmentSection(equipment: user.equipment)
                    }

                    SavedExercisesSection()

                    SettingsSection(
                        weightUnit: appState.weightUnit,
                        onToggleUnits: { appState.toggleWeightUnit() },
                        onSignOut: { appState.signOut() },
                        onDeleteAccount: appState.isGuest ? nil : { isConfirmingDelete = true }
                    )
                }
                .padding(.top, DesignSystem.Spacing.medium)
                .padding(.bottom, 96)  // clears the floating tab bar so Sign Out can be reached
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
        .onChange(of: editingInjury) { _, newInjury in
            // Replace the sheet with the root-level draggable overlay.
            // When editingInjury is set, open the floating panel at the
            // MainTabView root so it can be dragged anywhere on screen.
            if let injury = newInjury {
                appState.injuryPanelBodyPart = injury.bodyPart
                editingInjury = nil
            }
        }
        // A confirmation link can finish the account from outside the sheet
        .onChange(of: appState.isGuest) { _, isGuest in
            if !isGuest { isCreatingAccount = false }
        }
        .sheet(isPresented: $isCreatingAccount) {
            AccountStepView(
                showGuestOption: false,
                onAuthenticated: { auth, _ in
                    appState.convertGuest(to: auth)
                    isCreatingAccount = false
                },
                onGuest: nil
            )
            .padding(.top, MIQSpacing.md)
            .background(Color.miqBackground.ignoresSafeArea())
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $viewModel.isEditingProfile) {
            EditProfileSheet(viewModel: viewModel) {
                if let user = appState.currentUser {
                    appState.currentUser = viewModel.buildUpdatedUser(from: user)
                }
                viewModel.finishEditing()
            }
        }
        // Apple requires in-app account deletion for any app with sign-up
        .alert("Delete your account?", isPresented: $isConfirmingDelete) {
            Button("Delete", role: .destructive) { deleteAccount() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes your programs, injuries and check-ins from MotionIQ for good. It can't be undone.")
        }
        .alert("Couldn't delete your account", isPresented: Binding(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteError ?? "")
        }
        .overlay {
            if isDeleting {
                ZStack {
                    Color.miqBackground.opacity(0.85).ignoresSafeArea()
                    VStack(spacing: MIQSpacing.md) {
                        ProgressView().tint(Color.miqAccent)
                        Text("Deleting your account…")
                            .font(.miqBodyMed)
                            .foregroundStyle(Color.miqTextSecondary)
                    }
                }
            }
        }
    }

    private func deleteAccount() {
        isDeleting = true
        Task {
            do {
                try await appState.deleteAccount()
            } catch {
                deleteError = error.localizedDescription
            }
            isDeleting = false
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
