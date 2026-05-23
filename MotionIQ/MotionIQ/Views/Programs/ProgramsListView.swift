import SwiftUI

struct ProgramsListView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = ProgramViewModel()

    var body: some View {
        AppLayout {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Create program button
                    PrimaryButton(title: "Create New Program", icon: "plus") {
                        viewModel.showingBuilder = true
                    }

                    // Active program
                    if let active = viewModel.activeProgram {
                        VStack(alignment: .leading, spacing: 12) {
                            MIQSectionHeader(title: "Active Program")

                            NavigationLink(value: active) {
                                ActiveProgramCard(program: active)
                            }
                            .buttonStyle(.plain)
                            .transition(.opacity)
                        }
                    }

                    // Past programs
                    if !viewModel.pastPrograms.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            MIQSectionHeader(title: "Past Programs")

                            ForEach(viewModel.pastPrograms) { program in
                                NavigationLink(value: program) {
                                    ProgramRowView(program: program)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Empty state
                    if viewModel.programs.isEmpty {
                        VStack(spacing: MIQSpacing.lg) {
                            Image(systemName: "calendar.badge.plus")
                                .font(.system(size: 28, weight: .light))
                                .foregroundStyle(DesignSystem.Colors.textTertiary)

                            Text("No Programs Yet")
                                .font(DesignSystem.Typography.headline)
                                .foregroundStyle(DesignSystem.Colors.textPrimary)

                            Text("Create your first personalized training program")
                                .font(DesignSystem.Typography.body)
                                .foregroundStyle(DesignSystem.Colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, MIQSpacing.xl)
                        .background(
                            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                                .fill(DesignSystem.Colors.card)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                                .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                        )
                    }
                }
                .padding(.vertical, MIQSpacing.lg)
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
            viewModel.bind(to: appState)
        }
    }
}

private struct ProgramRowView: View {
    let program: Program

    var body: some View {
        HStack(spacing: MIQSpacing.md) {
            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                Text(program.name)
                    .font(DesignSystem.Typography.body)
                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                HStack(spacing: MIQSpacing.sm) {
                    Text(program.goal.displayName)
                    Text("·")
                    Text(program.lengthWeeks.displayName)
                }
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textSecondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
        }
        .padding(MIQSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
        )
    }
}

#Preview {
    NavigationStack {
        ProgramsListView()
    }
    .environment(AppState())
}
