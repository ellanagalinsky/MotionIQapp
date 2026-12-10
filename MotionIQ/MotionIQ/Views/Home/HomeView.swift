import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = HomeViewModel()
    @State private var showQuickWorkout = false
    @State private var appeared = false
    @State private var showProgramBuilder = false

    private var userName: String { appState.currentUser?.name ?? "Athlete" }
    private var userInitial: String { userName.first.map { String($0).uppercased() } ?? "A" }
    private var activeInjuryCount: Int { appState.selectedInjuries.filter(\.isActive).count }

    private var todaysWorkout: (workout: Workout, program: Program)? {
        let weekday = Calendar.current.component(.weekday, from: Date())
        let dayOfWeek = ((weekday + 5) % 7) + 1
        for program in appState.programs where program.isActive {
            if let match = program.workouts(forWeek: program.currentWeek)
                .first(where: { $0.dayNumber == dayOfWeek && !$0.isCompleted }) {
                return (match, program)
            }
        }
        return nil
    }

    private var timeGreeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        if h < 12 { return "Good morning" }
        if h < 17 { return "Good afternoon" }
        return "Good evening"
    }

    var body: some View {
        ZStack {
            Color.miqBackground.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.top, 20)
                        .padding(.horizontal, 24)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 12)
                        .animation(.spring(response: 0.5, dampingFraction: 0.82).delay(0.05), value: appeared)

                    hairline.padding(.top, 24)

                    // A flare-up reshapes the next two weeks; say so where it's seen first
                    if !appState.activeFlareUps.isEmpty {
                        FlareBanner(flares: appState.activeFlareUps) { appState.clearFlareUp(id: $0) }
                            .padding(.horizontal, 24)
                            .padding(.top, 24)
                    }

                    // Sessions were re-planned because an injury changed; say what and why
                    if let notice = appState.programUpdateNotice {
                        ProgramUpdateBanner(message: notice) {
                            withAnimation(DesignSystem.Animation.quick) { appState.programUpdateNotice = nil }
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 24)
                    }

                    heroWorkoutSection
                        .padding(.horizontal, 24)
                        .padding(.top, 28)
                        .padding(.bottom, 28)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 20)
                        .animation(.spring(response: 0.55, dampingFraction: 0.82).delay(0.12), value: appeared)

                    hairline

                    statsStrip
                        .padding(.horizontal, 24)
                        .padding(.vertical, 24)
                        .opacity(appeared ? 1 : 0)
                        .animation(.easeOut(duration: 0.4).delay(0.22), value: appeared)

                    if let program = viewModel.activeProgram {
                        hairline
                        programSection(program)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 24)
                            .opacity(appeared ? 1 : 0)
                            .animation(.easeOut(duration: 0.4).delay(0.28), value: appeared)
                    }

                    hairline

                    bodyAndInjurySection
                        .padding(.horizontal, 24)
                        .padding(.vertical, 24)
                        .opacity(appeared ? 1 : 0)
                        .animation(.easeOut(duration: 0.4).delay(0.34), value: appeared)

                    if activeInjuryCount > 0 {
                        hairline
                        injurySection
                            .padding(.horizontal, 24)
                            .padding(.vertical, 24)
                            .opacity(appeared ? 1 : 0)
                            .animation(.easeOut(duration: 0.4).delay(0.40), value: appeared)
                    }

                    Spacer(minLength: 32)
                }
            }
        }
        #if os(iOS)
        .toolbar(.hidden, for: .navigationBar)
        #endif
        .task { appeared = true }
        .onAppear {
            appState.repairStaleSplitWorkouts()
            viewModel.loadData(for: appState.currentUser, programs: appState.programs)
            // The main screen owns this moment when it is building the requested
            // program or asking for the daily check-in; otherwise offer the builder.
            if appState.programs.isEmpty && !appState.isLoadingExercises
                && appState.pendingProgramRequest == nil && !appState.needsCheckInToday {
                showProgramBuilder = true
            }
        }
        .onChange(of: appState.programs) {
            viewModel.loadData(for: appState.currentUser, programs: appState.programs)
        }
        // Today's workout is pushed by value, not with a Bool destination:
        // value-based links inside a Bool-presented screen never fire, and
        // the exercise cards on the workout screen are value links. Both
        // destinations live here at the stack root.
        .navigationDestination(for: Workout.self) { workout in
            WorkoutDetailWithNotesView(workout: workout)
        }
        .navigationDestination(for: Exercise.self) { exercise in
            ExerciseDetailView(exercise: exercise)
        }
        .navigationDestination(isPresented: $showQuickWorkout) { GeneratedWorkoutView() }
        .sheet(isPresented: $showProgramBuilder) {
            ProgramBuilderView { program in
                appState.addProgram(program)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(timeGreeting.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.miqTextTertiary)
                    .tracking(2)
                Text(userName + ".")
                    .font(.system(size: 30, weight: .black))
                    .foregroundStyle(Color.miqTextPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer()
            Button { appState.selectedTab = .profile } label: {
                Text(userInitial)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.miqBackground)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.miqAccent))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Hero Workout

    private var heroWorkoutSection: some View {
        Group {
            if let match = todaysWorkout {
                scheduledWorkoutHero(workout: match.workout, program: match.program)
            } else {
                restDayHero
            }
        }
    }

    private func scheduledWorkoutHero(workout: Workout, program: Program) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Label
            Text("TODAY")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color.miqAccent)
                .tracking(2)
                .padding(.bottom, 10)

            // Workout name — dominant hero element
            Text(workout.name.uppercased())
                .font(.system(size: 34, weight: .black))
                .foregroundStyle(Color.miqTextPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .padding(.bottom, 8)

            // Meta row
            HStack(spacing: 12) {
                Label("\(workout.estimatedDuration) MIN", systemImage: "clock")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.miqTextTertiary)
                    .tracking(0.5)

                let muscles = topMuscles(in: workout, limit: 3)
                if !muscles.isEmpty {
                    Circle().fill(Color.miqBorderStrong).frame(width: 3, height: 3)
                    Text(muscles.map(\.displayName).joined(separator: " · "))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.miqTextTertiary)
                        .lineLimit(1)
                }
            }
            .padding(.bottom, 20)

            // CTA. A value link so the workout screen's own value links
            // (exercise cards) work on top of it; the workout screen sets
            // the active training goal when it appears.
            NavigationLink(value: workout) {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("START WORKOUT")
                        .font(.system(size: 13, weight: .bold))
                        .tracking(1)
                }
                .foregroundStyle(Color.miqBackground)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color.miqAccent)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(ScaleButtonStyle())
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.miqSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.miqBorder, lineWidth: 0.5)
                )
        )
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.miqAccent)
                .frame(width: 3)
                .padding(.vertical, 16)
                .offset(x: 0)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var restDayHero: some View {
        let hasActive = appState.programs.contains(where: \.isActive)
        return Button {
            if !hasActive { appState.selectedTab = .programs }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text("TODAY")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.miqTextTertiary)
                    .tracking(2)
                Text(hasActive ? "REST DAY" : "NO PROGRAM")
                    .font(.system(size: 34, weight: .black))
                    .foregroundStyle(Color.miqTextPrimary)
                Text(hasActive ? "Recovery is part of the work." : "Create a program to get started.")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.miqTextSecondary)
                    .padding(.top, 2)
                if !hasActive {
                    HStack(spacing: 6) {
                        Text("CREATE PROGRAM")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.miqAccent)
                            .tracking(0.8)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.miqAccent)
                    }
                    .padding(.top, 8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.miqSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.miqBorder, lineWidth: 0.5)
                    )
            )
        }
        .buttonStyle(ScaleButtonStyle())
    }

    // MARK: - Stats Strip

    private var statsStrip: some View {
        HStack(spacing: 0) {
            statCell(value: "\(sessionsThisWeek)", label: "SESSIONS")
            statDivider
            statCell(value: weekDisplay, label: "WEEK")
            statDivider
            statCell(value: painDisplay, label: "AVG PAIN", valueColor: painColor)
        }
    }

    private func statCell(value: String, label: String, valueColor: Color = Color.miqTextPrimary) -> some View {
        VStack(alignment: .center, spacing: 4) {
            Text(value)
                .font(.system(size: 26, weight: .black, design: .monospaced))
                .foregroundStyle(valueColor)
                .lineLimit(1)
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color.miqTextTertiary)
                .tracking(1.2)
        }
        .frame(maxWidth: .infinity)
    }

    private var statDivider: some View {
        Rectangle()
            .fill(Color.miqBorder)
            .frame(width: 0.5)
            .frame(height: 36)
    }

    // MARK: - Program

    private func programSection(_ program: Program) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("ACTIVE PROGRAM")

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(program.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.miqTextPrimary)
                    Spacer()
                    Text("WK \(program.currentWeek) / \(program.lengthWeeks.rawValue)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.miqAccent)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.miqSurface).frame(height: 3)
                        Capsule().fill(Color.miqAccent)
                            .frame(width: max(6, geo.size.width * program.completionPercentage), height: 3)
                    }
                }
                .frame(height: 3)

                Text("\(Int(program.completionPercentage * 100))% complete · \(program.goal.displayName)")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.miqTextTertiary)
            }
        }
    }

    // MARK: - Body & Injury Status

    private var bodyAndInjurySection: some View {
        HStack(spacing: 12) {
            // Body map tap
            Button { appState.selectedTab = .body } label: {
                HStack(spacing: 10) {
                    Image(systemName: "figure.arms.open")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(Color.miqAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("BODY MAP")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.miqTextPrimary)
                            .tracking(1)
                        Text(activeInjuryCount > 0
                             ? "\(activeInjuryCount) active injur\(activeInjuryCount == 1 ? "y" : "ies")"
                             : "No active injuries")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.miqTextTertiary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.miqTextTertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.miqSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.miqBorder, lineWidth: 0.5)
                        )
                )
            }
            .buttonStyle(ScaleButtonStyle())

            // Rehab phase pill — only when injured
            if appState.selectedInjuries.contains(where: \.isActive) {
                let phase = RehabPhaseEngine.worstPhase(across: appState.selectedInjuries)
                VStack(alignment: .leading, spacing: 2) {
                    Text("PHASE")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.miqTextTertiary)
                        .tracking(1.2)
                    Text(phase.displayName)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(phaseColor(phase))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: 90)
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(phaseColor(phase).opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(phaseColor(phase).opacity(0.25), lineWidth: 0.5)
                        )
                )
            }
        }
    }

    // MARK: - Injury Severity

    private var injurySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("INJURIES")

            VStack(spacing: 12) {
                ForEach(appState.selectedInjuries.filter(\.isActive)) { injury in
                    injuryRow(for: injury)
                }
            }
        }
    }

    private func injuryRow(for injury: Injury) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(injury.severity.color)
                    .frame(width: 6, height: 6)
                Text(injury.bodyPart.displayName.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.miqTextPrimary)
                    .tracking(0.5)
                Spacer()
                Text(injury.severity.displayName.uppercased())
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(injury.severity.color)
                    .tracking(0.8)
            }

            HStack(spacing: 6) {
                ForEach(Severity.allCases) { sev in
                    Button {
                        updateSeverity(sev, for: injury)
                    } label: {
                        Text(sev.displayName)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(injury.severity == sev ? Color.miqBackground : Color.miqTextTertiary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule().fill(injury.severity == sev ? sev.color : Color.miqSurface)
                            )
                            .overlay(
                                Capsule().stroke(injury.severity == sev ? Color.clear : Color.miqBorder, lineWidth: 0.5)
                            )
                    }
                    .buttonStyle(.plain)
                    .animation(.spring(response: 0.25, dampingFraction: 0.8), value: injury.severity)
                }
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Helpers

    private var hairline: some View {
        Rectangle()
            .fill(Color.miqBorder)
            .frame(height: 0.5)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Color.miqTextTertiary)
            .tracking(1.8)
    }

    private func topMuscles(in workout: Workout, limit: Int) -> [MuscleGroup] {
        var counts: [MuscleGroup: Int] = [:]
        // The order the muscles first come up in the session settles a tie,
        // so the line reads the same every time the card is drawn
        var order: [MuscleGroup] = []
        for we in workout.exercises {
            for m in we.exercise.primaryMuscleGroups {
                if counts[m] == nil { order.append(m) }
                counts[m, default: 0] += 1
            }
        }
        return order.enumerated()
            .sorted { a, b in
                let (ca, cb) = (counts[a.element, default: 0], counts[b.element, default: 0])
                return ca != cb ? ca > cb : a.offset < b.offset
            }
            .prefix(limit)
            .map(\.element)
    }

    private func phaseColor(_ phase: RehabPhase) -> Color {
        switch phase {
        case .acute:            Color.miqDanger
        case .subacute:         Color.miqAccentWarm
        case .returnToFunction: Color.miqCaution
        case .returnToSport:    Color.miqSafe
        }
    }

    private var sessionsThisWeek: Int {
        viewModel.activeProgram.map {
            $0.workouts(forWeek: $0.currentWeek).filter(\.isCompleted).count
        } ?? 0
    }

    private var weekDisplay: String {
        guard let p = viewModel.activeProgram else { return "—" }
        return "\(p.currentWeek)/\(p.lengthWeeks.rawValue)"
    }

    private var painDisplay: String {
        let actives = appState.selectedInjuries.filter(\.isActive)
        guard !actives.isEmpty else { return "—" }
        if let avgPain = averagePainScore(of: actives) {
            return String(format: "%.1f", avgPain)
        }
        let avg = actives.reduce(0.0) { sum, i in
            sum + (i.severity == .mild ? 1 : i.severity == .moderate ? 2 : 3)
        } / Double(actives.count)
        return String(format: "%.1f", avg)
    }

    private var painColor: Color {
        let actives = appState.selectedInjuries.filter(\.isActive)
        guard !actives.isEmpty else { return Color.miqTextSecondary }
        let avg: Double
        if let p = averagePainScore(of: actives) {
            avg = p / 10.0 * 3.0
        } else {
            avg = actives.reduce(0.0) { $0 + ($1.severity == .mild ? 1 : $1.severity == .moderate ? 2 : 3) }
                 / Double(actives.count)
        }
        if avg <= 1.5 { return Color.miqSafe }
        if avg <= 2.5 { return Color.miqCaution }
        return Color.miqDanger
    }

    private func averagePainScore(of injuries: [Injury]) -> Double? {
        let scored = injuries.compactMap(\.painScore)
        guard !scored.isEmpty else { return nil }
        return Double(scored.reduce(0, +)) / Double(scored.count)
    }

    private func updateSeverity(_ severity: Severity, for injury: Injury) {
        if let i = appState.selectedInjuries.firstIndex(where: { $0.id == injury.id }) {
            appState.selectedInjuries[i].severity = severity
        }
        if var user = appState.currentUser,
           let i = user.injuries.firstIndex(where: { $0.id == injury.id }) {
            user.injuries[i].severity = severity
            appState.currentUser = user
        }
    }
}

#Preview {
    NavigationStack { HomeView() }
        .environment({
            let s = AppState()
            s.currentUser = User(name: "Ellana", experienceLevel: .intermediate, goals: [.strength])
            s.hasCompletedOnboarding = true
            return s
        }())
}
