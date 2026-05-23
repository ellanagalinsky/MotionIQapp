import SwiftUI

struct ProgramsListView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = ProgramViewModel()

    var body: some View {
        AppLayout {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.large) {
                    // Create program button
                    MIQButton(title: "Create New Program", style: .primary) {
                        viewModel.showingBuilder = true
                    }

                    // Active program
                    if let active = viewModel.activeProgram {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                            MIQSectionHeader(title: "Active Program")

                            NavigationLink(value: active) {
                                ActiveProgramCard(program: active)
                            }
                            .buttonStyle(.plain)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }

                    // Past programs
                    if !viewModel.pastPrograms.isEmpty {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                            MIQSectionHeader(title: "Past Programs")

                            ForEach(viewModel.pastPrograms) { program in
                                NavigationLink(value: program) {
                                    ProgramRowView(program: program)
                                }
                                .buttonStyle(.plain)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                            }
                        }
                    }

                    // Empty state
                    if viewModel.programs.isEmpty {
                        GlassCardView {
                            MIQEmptyState(
                                icon: "calendar.badge.plus",
                                title: "No Programs Yet",
                                message: "Create your first personalized training program"
                            )
                        }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .padding(.vertical, DesignSystem.Spacing.medium)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Programs")
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .navigationDestination(for: Program.self) { program in
            ProgramDetailView(program: program)
        }
        .sheet(isPresented: $viewModel.showingBuilder) {
            ProgramBuilderView { program in
                viewModel.addProgram(program)
            }
        }
        .onAppear {
            viewModel.loadPrograms()
        }
    }
}

private struct ProgramRowView: View {
    let program: Program

    var body: some View {
        GlassCardView {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(program.name)
                        .font(DesignSystem.Typography.subtitle)
                        .foregroundStyle(.white)

                    HStack(spacing: DesignSystem.Spacing.small) {
                        Text(program.goal.displayName)
                        Text("·")
                        Text(program.lengthWeeks.displayName)
                    }
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(.white.opacity(0.6))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
    }
}

#Preview {
    NavigationStack {
        ProgramsListView()
    }
    .environment(AppState())
}
