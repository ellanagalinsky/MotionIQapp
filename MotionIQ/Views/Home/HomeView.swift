import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = HomeViewModel()

    var body: some View {
        AppLayout {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.large) {
                    // Greeting
                    Text("Hey, \(appState.currentUser?.name ?? "Athlete")!")
                        .font(DesignSystem.Typography.title)
                        .foregroundStyle(.white)

                    // Today's Workout
                    if let workout = viewModel.todayWorkout {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                            MIQSectionHeader(title: "Today's Workout")

                            TodayWorkoutCard(workout: workout)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }

                    // Active Program
                    if let program = viewModel.activeProgram {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                            MIQSectionHeader(title: "Active Program")

                            ActiveProgramCard(program: program)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }

                    // Quick Stats
                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                        MIQSectionHeader(title: "Your Stats")

                        QuickStatsCard(
                            workoutsCompleted: viewModel.totalWorkoutsCompleted,
                            currentStreak: viewModel.currentStreak,
                            activeInjuries: appState.currentUser?.injuries.filter(\.isActive).count ?? 0
                        )
                    }

                    // No program CTA
                    if viewModel.activeProgram == nil {
                        GlassCardView {
                            VStack(spacing: DesignSystem.Spacing.medium) {
                                MIQEmptyState(
                                    icon: "calendar.badge.plus",
                                    title: "No Active Program",
                                    message: "Create a personalized workout program to get started"
                                )
                                MIQButton(title: "Build Program", style: .primary) {
                                    appState.selectedTab = .programs
                                }
                            }
                        }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .padding(.vertical, DesignSystem.Spacing.medium)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Home")
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .onAppear {
            viewModel.loadData(for: appState.currentUser)
        }
    }
}

#Preview {
    NavigationStack {
        HomeView()
    }
    .environment({
        let state = AppState()
        state.currentUser = User(name: "Ellana", experienceLevel: .intermediate, goals: [.strength, .hypertrophy])
        state.hasCompletedOnboarding = true
        return state
    }())
}
