import SwiftUI

struct ProgramsListView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = ProgramViewModel()
    @State private var confirmCancel: Program?
    @State private var paywall: ProFeature?

    /// On the free app, one program at a time. Pro raises it, so there the
    /// cap is a way in to Pro and not a dead end.
    private var freeCapReached: Bool { !appState.isPro && viewModel.atActiveCap }

    private let optionColumns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        AppLayout {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Program option grid — primary entry point
                    programOptionsSection

                    // Active programs (1–4 simultaneously)
                    if !viewModel.activePrograms.isEmpty {
                        activeProgramsSection
                    }

                    // Past / cancelled programs
                    if !viewModel.pastPrograms.isEmpty {
                        pastProgramsSection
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
        // Program → workout → exercise card → exercise detail. Declared at
        // the stack root (see HomeView for why).
        .navigationDestination(for: Exercise.self) { exercise in
            ExerciseDetailView(exercise: exercise)
        }
        .sheet(isPresented: $viewModel.showingBuilder) {
            ProgramBuilderView(
                initialGoal: viewModel.prefilledGoal,
                initialDuration: .eightWeeks
            ) { program in
                viewModel.addProgram(program)
                viewModel.prefilledGoal = nil
            }
            .environment(appState)
        }
        .proPaywall($paywall)
        .alert(
            "Cancel program?",
            isPresented: Binding(
                get: { confirmCancel != nil },
                set: { if !$0 { confirmCancel = nil } }
            ),
            presenting: confirmCancel
        ) { program in
            Button("Cancel program", role: .destructive) {
                viewModel.cancelProgram(program)
                confirmCancel = nil
            }
            Button("Delete forever", role: .destructive) {
                viewModel.deleteProgram(program)
                confirmCancel = nil
            }
            Button("Keep", role: .cancel) { confirmCancel = nil }
        } message: { program in
            Text("\"\(program.name)\" will be moved to past programs.")
        }
        .onAppear {
            viewModel.bind(to: appState)
            // Heal any programs built before the split-aware filter
            // landed — strips out leaked upper-body exercises from
            // Lower Body sessions etc. Idempotent, runs once on view.
            appState.repairStaleSplitWorkouts()
        }
    }

    // MARK: - Program Options Grid

    private var programOptionsSection: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            HStack {
                MIQSectionHeader(title: "Start a new program")
                Spacer()
                Text("\(viewModel.activePrograms.count)/\(viewModel.maxActivePrograms) ACTIVE")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(1.5)
            }

            LazyVGrid(columns: optionColumns, spacing: MIQSpacing.md) {
                ForEach(Goal.programOptions) { goal in
                    let available = goal.isAvailable(
                        forUser: appState.currentUser,
                        hasActiveInjury: !appState.selectedInjuries.isEmpty
                    )
                    let needsPro = ProLimits.lock(goal: goal, length: nil, isPro: appState.isPro) != nil
                    // With Pro the cap is final. Without it, a tap at the cap
                    // (or on a Pro program) opens the purchase screen.
                    let atFinalCap = viewModel.atActiveCap && !freeCapReached

                    Button {
                        if freeCapReached {
                            paywall = .morePrograms
                        } else if needsPro {
                            paywall = .programTypes
                        } else {
                            viewModel.prefilledGoal = goal
                            viewModel.showingBuilder = true
                        }
                    } label: {
                        programOptionCard(goal: goal, available: available, needsPro: available && needsPro)
                    }
                    .buttonStyle(.plain)
                    .disabled(!available || atFinalCap)
                    .opacity((available && !viewModel.atActiveCap) ? 1.0 : 0.45)
                }
            }

            if freeCapReached {
                Button {
                    paywall = .morePrograms
                } label: {
                    Text("The free app runs one program at a time. Cancel it to start another, or \(Text("get Pro").foregroundStyle(DesignSystem.Colors.accent).fontWeight(.semibold)) to run up to \(ProLimits.proActivePrograms).")
                        .font(DesignSystem.Typography.caption)
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            } else if viewModel.atActiveCap {
                Text("You're at the \(viewModel.maxActivePrograms)-program cap. Cancel one to start another.")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
        }
    }

    private func programOptionCard(goal: Goal, available: Bool, needsPro: Bool) -> some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            HStack {
                Image(systemName: goal.icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(DesignSystem.Colors.accent)
                Spacer()
                if !available {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                } else if needsPro {
                    ProTag()
                }
            }

            Text(goal.displayName.uppercased())
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .tracking(1)
                .multilineTextAlignment(.leading)

            Text(goal.description)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .padding(MIQSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }

    // MARK: - Active Programs

    private var activeProgramsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            MIQSectionHeader(title: "Active (\(viewModel.activePrograms.count))")

            ForEach(viewModel.activePrograms) { program in
                HStack(spacing: 0) {
                    NavigationLink(value: program) {
                        ActiveProgramCard(program: program)
                    }
                    .buttonStyle(.plain)

                    Menu {
                        Button {
                            viewModel.toggleActive(program)
                        } label: {
                            Label("Pause", systemImage: "pause.circle")
                        }
                        Button(role: .destructive) {
                            confirmCancel = program
                        } label: {
                            Label("Cancel program", systemImage: "xmark.circle")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 18))
                            .foregroundStyle(DesignSystem.Colors.textSecondary)
                            .padding(.leading, MIQSpacing.sm)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 36)
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - Past Programs

    private var pastProgramsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            MIQSectionHeader(title: "Past")

            ForEach(viewModel.pastPrograms) { program in
                HStack(spacing: 0) {
                    NavigationLink(value: program) {
                        ProgramRowView(program: program)
                    }
                    .buttonStyle(.plain)

                    Menu {
                        Button {
                            viewModel.toggleActive(program)
                        } label: {
                            Label("Resume", systemImage: "play.circle")
                        }
                        .disabled(viewModel.atActiveCap)

                        Button(role: .destructive) {
                            viewModel.deleteProgram(program)
                        } label: {
                            Label("Delete forever", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 18))
                            .foregroundStyle(DesignSystem.Colors.textSecondary)
                            .padding(.leading, MIQSpacing.sm)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 36)
                }
            }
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
