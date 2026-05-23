import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = HomeViewModel()
    @State private var showProgramBuilder = false
    @State private var showQuickWorkout = false
    @State private var quickGoal: Goal = .strength
    @State private var quickDuration: ProgramLength = .eightWeeks
    @State private var quickLevel: ExperienceLevel = .intermediate
    @State private var quickSeverity: Severity = .mild

    private var userName: String {
        appState.currentUser?.name ?? "Athlete"
    }

    private var activeInjuryCount: Int {
        appState.currentUser?.injuries.filter(\.isActive).count ?? 0
    }

    /// Day-based workout suggestion based on common training splits.
    private var todaySuggestion: (title: String, goal: TrainingGoal, icon: String) {
        let weekday = Calendar.current.component(.weekday, from: Date())
        switch weekday {
        case 2: return ("UPPER BODY STRENGTH", .strength, "figure.arms.open")
        case 3: return ("LOWER BODY HYPERTROPHY", .hypertrophy, "figure.run")
        case 4: return ("ACTIVE RECOVERY", .rehab, "figure.cooldown")
        case 5: return ("PUSH DAY", .hypertrophy, "figure.strengthtraining.traditional")
        case 6: return ("PULL DAY", .strength, "figure.rowing")
        case 7: return ("CONDITIONING", .conditioning, "bolt.heart.fill")
        default: return ("FULL BODY SESSION", .hypertrophy, "figure.mixed.cardio")
        }
    }

    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // Hero greeting
                    greetingSection
                        .padding(.top, MIQSpacing.xl)
                        .padding(.bottom, MIQSpacing.xxl)

                    // Today's suggested workout — NTC hero card
                    todayWorkoutCard
                        .padding(.bottom, MIQSpacing.xl)

                    // Quick actions
                    quickActions
                        .padding(.bottom, MIQSpacing.xl)

                    // Active program or create new
                    programArea
                        .padding(.bottom, MIQSpacing.xl)

                    // Injury status
                    if activeInjuryCount > 0 {
                        injuryStatusCard
                            .padding(.bottom, MIQSpacing.xl)
                    }

                    // Stats
                    statsRow
                        .padding(.bottom, MIQSpacing.xxxl)
                }
                .padding(.horizontal, MIQSpacing.lg)
            }
        }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        #endif
        .onAppear {
            viewModel.loadData(for: appState.currentUser, programs: appState.programs)
            quickLevel = appState.currentUser?.experienceLevel ?? .intermediate
        }
        .sheet(isPresented: $showProgramBuilder) {
            ProgramBuilderView(
                initialGoal: quickGoal,
                initialDuration: quickDuration
            ) { program in
                appState.programs.append(program)
                viewModel.loadData(for: appState.currentUser, programs: appState.programs)
            }
            .environment(appState)
        }
        .navigationDestination(isPresented: $showQuickWorkout) {
            GeneratedWorkoutView()
        }
    }

    // MARK: - Greeting

    private var greetingSection: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
            Text(timeGreeting.uppercased())
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(2)

            Text(userName)
                .font(.system(size: 36, weight: .black))
                .foregroundStyle(DesignSystem.Colors.textPrimary)
        }
    }

    private var timeGreeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "Good morning" }
        if hour < 17 { return "Good afternoon" }
        return "Good evening"
    }

    // MARK: - Today's Workout Card (NTC Hero Style)

    private var todayWorkoutCard: some View {
        let suggestion = todaySuggestion

        return Button {
            appState.activeTrainingGoal = suggestion.goal
            appState.generateWorkout()
            showQuickWorkout = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Top icon area
                HStack {
                    Spacer()
                    Image(systemName: suggestion.icon)
                        .font(.system(size: 44, weight: .ultraLight))
                        .foregroundStyle(DesignSystem.Colors.accent.opacity(0.3))
                }
                .padding(.bottom, MIQSpacing.xl)

                // Label
                Text("TODAY'S WORKOUT")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(DesignSystem.Colors.accent)
                    .tracking(2)
                    .padding(.bottom, MIQSpacing.sm)

                // Title
                Text(suggestion.title)
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .padding(.bottom, MIQSpacing.sm)

                // CTA
                Text("TAP TO START")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(1.5)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(MIQSpacing.xl)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                    .fill(DesignSystem.Colors.card)
            )
        }
        .buttonStyle(ScaleButtonStyle())
    }

    // MARK: - Quick Actions

    private var quickActions: some View {
        HStack(spacing: MIQSpacing.md) {
            quickActionTile(
                icon: "bolt.fill",
                title: "TRAIN",
                subtitle: "Body map"
            ) {
                appState.selectedTab = .body
            }

            quickActionTile(
                icon: "figure.stand",
                title: "INJURIES",
                subtitle: activeInjuryCount > 0 ? "\(activeInjuryCount) active" : "None"
            ) {
                appState.selectedTab = .profile
            }
        }
    }

    private func quickActionTile(
        icon: String,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: MIQSpacing.md) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(DesignSystem.Colors.accent)

                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .tracking(1)

                Text(subtitle)
                    .font(DesignSystem.Typography.caption2)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(MIQSpacing.lg)
            .background(
                RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                    .fill(DesignSystem.Colors.card)
            )
        }
        .buttonStyle(ScaleButtonStyle())
    }

    // MARK: - Program Area

    private var programArea: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            Text("PROGRAMS")
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(2)

            if let program = viewModel.activeProgram {
                ActiveProgramCard(program: program)

                Button {
                    showProgramBuilder = true
                } label: {
                    HStack(spacing: MIQSpacing.sm) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.accent)
                        Text("NEW PROGRAM")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.textSecondary)
                            .tracking(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, MIQSpacing.md)
                }
                .buttonStyle(ScaleButtonStyle())
            }

            newProgramCard
        }
    }

    // MARK: - New Program Card

    private var newProgramCard: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.lg) {
            Text("NEW PROGRAM")
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(DesignSystem.Colors.textPrimary)
                .tracking(1)

            // Goal
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                Text("GOAL")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(1.5)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: MIQSpacing.sm) {
                        ForEach(Goal.allCases) { goal in
                            selectionChip(
                                label: goal.displayName.uppercased(),
                                icon: goal.icon,
                                isSelected: quickGoal == goal
                            ) {
                                quickGoal = goal
                            }
                        }
                    }
                }
            }

            // Duration
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                Text("DURATION")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(1.5)

                HStack(spacing: MIQSpacing.sm) {
                    ForEach(ProgramLength.allCases) { length in
                        selectionChip(
                            label: "\(length.rawValue)W",
                            isSelected: quickDuration == length
                        ) {
                            quickDuration = length
                        }
                    }
                }
            }

            // Level
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                Text("LEVEL")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                    .tracking(1.5)

                HStack(spacing: MIQSpacing.sm) {
                    ForEach(ExperienceLevel.allCases) { level in
                        selectionChip(
                            label: level.displayName.uppercased(),
                            isSelected: quickLevel == level
                        ) {
                            quickLevel = level
                        }
                    }
                }
            }

            // Injury severity — only if user has active injuries
            if activeInjuryCount > 0 {
                VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                    Text("INJURY SEVERITY")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                        .tracking(1.5)

                    HStack(spacing: MIQSpacing.sm) {
                        ForEach(Severity.allCases) { severity in
                            selectionChip(
                                label: severity.displayName.uppercased(),
                                isSelected: quickSeverity == severity,
                                selectedColor: severity.color
                            ) {
                                quickSeverity = severity
                            }
                        }
                    }

                    Text("\(activeInjuryCount) active injur\(activeInjuryCount == 1 ? "y" : "ies") — workouts adapted")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                }
            }

            // Generate
            Button {
                applyQuickSelections()
                showProgramBuilder = true
            } label: {
                HStack(spacing: MIQSpacing.sm) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("GENERATE PROGRAM")
                        .font(.system(size: 13, weight: .black))
                        .tracking(1)
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                        .fill(DesignSystem.Colors.accent)
                )
            }
            .buttonStyle(ScaleButtonStyle())
        }
        .padding(MIQSpacing.xl)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
    }

    private func selectionChip(
        label: String,
        icon: String? = nil,
        isSelected: Bool,
        selectedColor: Color = DesignSystem.Colors.accent,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10, weight: .bold))
                }
                Text(label)
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .foregroundStyle(isSelected ? .black : DesignSystem.Colors.textSecondary)
            .background(
                Capsule()
                    .fill(isSelected ? selectedColor : DesignSystem.Colors.surface)
            )
        }
        .buttonStyle(.plain)
    }

    private func applyQuickSelections() {
        appState.currentUser?.experienceLevel = quickLevel
        if activeInjuryCount > 0 {
            for i in appState.selectedInjuries.indices {
                appState.selectedInjuries[i].severity = quickSeverity
            }
            appState.currentUser?.injuries = appState.selectedInjuries
        }
    }

    // MARK: - Injury Status

    private var injuryStatusCard: some View {
        let injuries = appState.currentUser?.injuries.filter(\.isActive) ?? []
        let names = injuries.prefix(2).map { $0.bodyPart.displayName }
        let text = names.joined(separator: ", ") + (injuries.count > 2 ? " +\(injuries.count - 2)" : "")
        let worstSeverity = injuries.map(\.severity).max(by: { $0.sortOrder < $1.sortOrder })

        let accentColor: Color = {
            switch worstSeverity {
            case .severe: return DesignSystem.Colors.error
            case .moderate: return DesignSystem.Colors.warning
            default: return DesignSystem.Colors.success
            }
        }()

        return HStack(spacing: MIQSpacing.md) {
            Circle()
                .fill(accentColor.opacity(0.15))
                .frame(width: 36, height: 36)
                .overlay(
                    Image(systemName: "cross.circle")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(accentColor)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text("\(injuries.count) ACTIVE INJUR\(injuries.count == 1 ? "Y" : "IES")")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(DesignSystem.Colors.textPrimary)
                    .tracking(0.5)

                Text(text)
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }

            Spacer()

            Text("ADAPTED")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(accentColor)
                .tracking(1)
        }
        .padding(MIQSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(accentColor.opacity(0.08))
        )
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: MIQSpacing.md) {
            statPill(value: "\(viewModel.totalWorkoutsCompleted)", label: "WORKOUTS", icon: "dumbbell.fill")
            statPill(value: "\(viewModel.currentStreak)", label: "STREAK", icon: "flame.fill")
            statPill(value: "\(appState.programs.count)", label: "PROGRAMS", icon: "calendar")
        }
    }

    private func statPill(value: String, label: String, icon: String) -> some View {
        VStack(spacing: MIQSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(DesignSystem.Colors.textTertiary)

            Text(value)
                .font(DesignSystem.Typography.metricSmall)
                .foregroundStyle(DesignSystem.Colors.textPrimary)

            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MIQSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                .fill(DesignSystem.Colors.card)
        )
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
