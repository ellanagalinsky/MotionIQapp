import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A selected muscle paired with its body side.
/// Two selections with the same muscle but different sides are distinct.
struct MuscleSelection: Equatable, Hashable, Identifiable {
    let muscle: MuscleGroup
    let side: BodySide

    var id: String { "\(muscle.rawValue)-\(side.rawValue)" }

    var displayName: String {
        switch side {
        case .both:  muscle.displayName
        case .left:  "L \(muscle.displayName)"
        case .right: "R \(muscle.displayName)"
        }
    }
}

@Observable
class AppState {
    var isAuthenticated = false
    var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding") }
    }
    /// Using the app without an account. Everything works, nothing reaches Supabase.
    var isGuest: Bool {
        didSet { UserDefaults.standard.set(isGuest, forKey: "isGuest") }
    }
    /// Set when setup finishes so the first program is built as soon as the main screen appears.
    var pendingProgramRequest: ProgramRequest?
    /// Daily check-ins, oldest first. Cached locally; signed-in people also sync to Supabase.
    /// Pounds or kilograms on screen. Loads are stored in pounds regardless.
    var weightUnit: WeightUnit = .pounds {
        didSet { UserDefaults.standard.set(weightUnit.rawValue, forKey: "weightUnit") }
    }

    func toggleWeightUnit() {
        weightUnit = weightUnit.other
    }

    /// Flare-ups reported at the end of workouts. Active ones keep their
    /// exercise, its primary muscles and the injury's contraindications out
    /// of the next two weeks.
    var flareUps: [FlareUp] = [] {
        didSet { persistFlareUps() }
    }

    var activeFlareUps: [FlareUp] { flareUps.filter(\.isActive) }

    /// The rules the active flare-ups impose on exercise choice.
    var flareGuard: FlareGuard {
        FlareGuard(
            flares: activeFlareUps,
            injuries: selectedInjuries,
            contraindications: contraindicationsByExercise,
            ruleIndex: InjuryRuleIndex(injuries: selectedInjuries, catalog: injuryCatalog)
        )
    }

    /// Everything that must stay out of new workouts: pain-paused exercises
    /// plus whatever the active flare-ups exclude.
    var excludedExerciseIDs: Set<UUID> {
        suppressedExerciseIDs.union(flareGuard.excludedIDs(in: allExercises))
    }

    var checkIns: [DailyCheckIn] = [] {
        didSet { persistCheckIns() }
    }
    private var checkInSkippedOn: Date? {
        didSet { UserDefaults.standard.set(checkInSkippedOn, forKey: "checkInSkippedOn") }
    }

    /// The id Supabase rows belong to. Nil for guests, so nothing is written for them.
    var cloudUserID: String? {
        isGuest ? nil : currentUser?.id.uuidString
    }
    var currentUser: User? {
        didSet {
            persistUser()
            syncInjuriesFromUser()
        }
    }
    var selectedTab: AppTab = .home
    /// Full-screen flows (active workout) own the bottom edge and hide the custom tab bar.
    var isTabBarHidden = false
    /// Legacy catalog property. Supabase is now the source of truth for
    /// injuries — kept empty so any straggler caller stays in bounds.
    let allInjuries: [Injury] = []

    // MARK: - Exercise Data (Supabase-backed)

    /// All exercises fetched from Supabase. This is the single source of truth.
    private(set) var allExercises: [Exercise] = []

    /// Structured contraindication rows from Supabase, keyed by exercise ID string.
    private(set) var contraindicationsByExercise: [String: [ContraindicationRow]] = [:]

    /// Modification rules mapping contraindicated exercises to safer alternatives.
    /// Populated from Supabase or local configuration.
    private(set) var exerciseModifications: [ExerciseModification] = []

    /// Raw `SupabaseModification` rows kept alongside the app-model
    /// `exerciseModifications`. The classifier and prehab/progression
    /// services use the raw shape (mod_id, side, load_change, etc.)
    /// that the app-model conversion drops.

    /// 255-row clinical injury catalog from Supabase. Used to enrich
    /// body-map taps with `load_tolerance`, `restricted_movements`,
    /// and `clinical_notes` rather than guessing.
    private(set) var injuryCatalog: [SupabaseInjury] = []

    /// 500-row exercise progression ladder. Maps base exercises to
    /// harder ("progression") or easier ("regression") variants. Used
    /// by the generator to dial difficulty up/down based on injury
    /// severity or user feedback.
    private(set) var progressionCatalog: [SupabaseProgression] = []

    /// Prehab / activation exercise catalog. The generator inserts 2–3
    /// of these as Block A at the start of every session, matched to
    /// the user's injuries via `linked_injury_ids`.
    private(set) var prehabCatalog: [SupabasePrehabExercise] = []

    /// Diagnosis-specific therapeutic exercises from the dedicated
    /// `rehab_exercises` table. Separate from the strength/prehab catalog.
    /// Only loaded when the user has active injuries.
    private(set) var rehabCatalog: [SupabaseRehabExercise] = []

    /// Clinical rehab protocols (diagnosis × phase → exercises and doses).
    /// The program builder opens rehab days and hybrid days with these when
    /// the person's injury is linked to a diagnosis.
    private(set) var rehabProtocols: [SupabaseRehabProtocol] = []

    /// Clinical contraindication mapping from Supabase.
    /// Maps each BodyPart to the set of MuscleGroups that are clinically
    /// unsafe to load. Empty until Supabase data is fetched — WorkoutGenerator
    /// falls back to built-in rules when empty.
    private(set) var clinicalContraindicationMap: [BodyPart: Set<MuscleGroup>] = [:]

    /// Substitution metadata from the last filter pass.
    /// Keyed by the substitute exercise's UUID.
    private(set) var lastSubstitutions: [UUID: Substitution] = [:]

    /// Whether exercises are currently loading from Supabase.
    private(set) var isLoadingExercises = false

    /// Last error from exercise loading, if any.
    private(set) var exerciseLoadError: String?

    /// Side-aware muscle selections — the source of truth.
    var selectedMuscleSelections: [MuscleSelection] = [] {
        didSet { updateFilteredExercises() }
    }

    /// Unique muscle groups derived from selections.
    var selectedMuscles: [MuscleGroup] {
        Array(Set(selectedMuscleSelections.map(\.muscle)))
    }

    var selectedInjuries: [Injury] = [] {
        didSet {
            updateFilteredExercises()
            persistInjuries()
            syncInjuriesToSupabase(old: oldInjuriesSnapshot, new: selectedInjuries)
            oldInjuriesSnapshot = selectedInjuries
            // Refresh the rehab catalog whenever injuries change so new
            // injury regions are covered. Only re-fetches if the set of
            // active regions actually changed (avoids redundant network calls).
            // The whole rehab catalog is a few hundred rows; keep all of it so
            // region matching (including the "general" rows) happens on device.
            if rehabCatalog.isEmpty, !selectedInjuries.filter(\.isActive).isEmpty {
                Task { [weak self] in
                    guard let self else { return }
                    if let updated = try? await SupabaseService.fetchRehabExercises() {
                        await MainActor.run { self.rehabCatalog = updated }
                    }
                }
            }
            // The contraindication rows on hand are specific to the injuries
            Task { [weak self] in await self?.refreshContraindications() }
            // A programme is planned around the injuries; when they change
            // (phase, severity, a new or resolved injury) so do the sessions
            // not yet done. Returns at once when nothing it reads changed.
            Task { [weak self] in await self?.replanProgramsIfInjuriesChanged() }
        }
    }

    /// Clinical injury ids the contraindication rows on hand were fetched for.
    private var loadedContraindicationIDs: Set<String> = []

    /// Loads the contraindication rows for the person's current injuries,
    /// resolved through the injury catalog (none when they have no injuries).
    /// Skips the network when the resolved set has not changed.
    func refreshContraindications(force: Bool = false) async {
        let ids = InjuryRuleIndex(injuries: selectedInjuries, catalog: injuryCatalog).allInjuryIDs
        guard force || ids != loadedContraindicationIDs else { return }
        do {
            let rows = try await SupabaseService.fetchContraindications(injuryIDs: Array(ids))
            contraindicationsByExercise = Dictionary(grouping: rows, by: \.exerciseId)
            loadedContraindicationIDs = ids
            print("AppState: loaded \(rows.count) contraindication rows for \(ids.count) clinical injuries")
        } catch {
            print("AppState: contraindications failed — keeping what is loaded. \(error.localizedDescription)")
        }
    }

    // Shadow copy used to diff old vs new in the didSet — avoids comparing
    // against the already-mutated array which would always show no removals.
    private var oldInjuriesSnapshot: [Injury] = []

    // MARK: - Injury sheet (presented from the app root)

    /// When non-nil, `MainTabView` presents the injury sheet for this body
    /// part. The Body tab sets it after a region is tapped.
    var injuryPanelBodyPart: BodyPart? = nil

    /// Side hint captured when the user taps a region (e.g. Right Pec).
    /// Threaded into the saved Injury so the persistent marker can land
    /// on the correct side for body parts that collapse left/right into
    /// a single `BodyPart` (notably `.chest`).
    var injuryPanelBodySide: BodySide? = nil

    /// Catalog ID suggested by InjuryTypePickerSheet from the chosen injury
    /// type and body region. The injury sheet starts on it; cleared when the
    /// sheet closes.
    var pendingInjuryCatalogId: String? = nil

    /// The active training goal — drives workout generation style.
    /// When injuries are present and no goal is explicitly set, defaults to .rehab.
    var activeTrainingGoal: TrainingGoal = .hypertrophy

    private(set) var filteredExercises: [Exercise] = []
    private(set) var generatedWorkout: [WorkoutItem] = []

    // MARK: - Program Data

    /// User's saved programs. Managed via ProgramViewModel.
    ///
    /// For a signed-in person every change is written to the device and
    /// sent to the server a moment later (see "Saving programmes" below).
    /// A guest's programmes live here and nowhere else.
    var programs: [Program] = [] {
        didSet { scheduleProgramSync() }
    }

    /// Backing storage for `strengthProfile` — lives outside @Observable's
    /// macro transformation so it can be lazily set up on first access.
    @ObservationIgnored
    private var _strengthProfile: UserStrengthProfileService?

    /// Per-user strength memory across programs. Drives the workout
    /// view's progression-trend arrows and the ProgressiveOverloadService.
    var strengthProfile: UserStrengthProfileService {
        if let existing = _strengthProfile { return existing }
        let id = currentUser?.id.uuidString ?? "anonymous"
        let service = UserStrengthProfileService(userID: id)
        _strengthProfile = service
        return service
    }

    // MARK: - MotionIQ Pro

    /// Whether this person has Pro, and the plans on sale. What Pro adds is
    /// defined in `ProFeature.swift`. A `var` so the tests can put a store
    /// with its own settings here.
    @ObservationIgnored var pro = ProStore()

    var isPro: Bool { pro.isPro }

    /// How many programmes can run at once: one on the free app, four on Pro.
    /// Someone whose Pro has ended keeps the programmes they are running.
    var maxActivePrograms: Int { ProLimits.maxActivePrograms(isPro: isPro) }

    /// The recommended load to show for an exercise, in pounds. The free
    /// app shows a hold or a drop and keeps increases for Pro (see
    /// `ProLimits.visibleLoad`).
    func visibleLoad(for item: WorkoutExercise) -> Double? {
        ProLimits.visibleLoad(
            recommended: item.prescribedWeightLbs,
            lastLogged: strengthProfile.lastWeight(for: item.exercise.id),
            isPro: isPro
        )
    }

    /// Adds a newly-generated program and activates it if there's room
    /// under the active-program cap. Single source of truth for program
    /// insertion — used by both HomeView and ProgramsListView so the
    /// two screens never disagree on what's active.
    func addProgram(_ program: Program) {
        let activeCount = programs.filter(\.isActive).count
        var newProgram = program
        newProgram.isActive = activeCount < maxActivePrograms
        if newProgram.isActive, newProgram.startedAt == nil { newProgram.startedAt = Date() }
        // Saved for a signed-in person by the change itself (`programs.didSet`)
        programs.insert(newProgram, at: 0)
    }

    /// Removes a programme for good: from the device at once, from the
    /// server as soon as it can be reached.
    func deleteProgram(_ program: Program) {
        if let userID = cloudUserID {
            loadProgramStoreIfNeeded(userID)
            pendingProgramDeletes.insert(program.id)
            unsentProgramIDs.remove(program.id)
            syncedPrograms[program.id] = nil
            storedPrograms[program.id] = nil
            ProgramStore(userID: userID, root: programStoreRoot).remove(program.id)
        }
        programs.removeAll { $0.id == program.id }
    }

    // MARK: - Saving programmes (signed-in accounts)
    //
    // `user_programs.payload` on the server is the copy the app reads back.
    // It was written once, when a programme was created, so completed
    // workouts, logged loads, re-plans and deletes were gone on the next
    // launch. Now a change to `programs` is written to the device
    // (`ProgramStore`) and upserted to the server half a second later, at
    // once when the app is left, and again on the next launch if it could
    // not be sent (no signal in the gym).

    /// Where the server's copies are read and written. Supabase in the app;
    /// the tests put a stand-in here to play out offline and relaunch.
    @ObservationIgnored var programBackend = ProgramBackend.supabase
    /// Where the device's copies are kept; nil is the app's own folder.
    @ObservationIgnored var programStoreRoot: URL?

    /// The account the fields below describe.
    @ObservationIgnored private var programStoreUserID: String?
    /// The server's copy of each programme, as far as this session knows.
    @ObservationIgnored private var syncedPrograms: [UUID: Program] = [:]
    /// True once the server's copies have been fetched this session.
    @ObservationIgnored private var hasServerCopy = false
    /// The device's copy of each programme.
    @ObservationIgnored private var storedPrograms: [UUID: Program] = [:]
    /// Programmes changed on this device that the server does not have yet.
    @ObservationIgnored private var unsentProgramIDs: Set<UUID> = []
    /// Deletes the server has not been told about yet.
    @ObservationIgnored private var pendingProgramDeletes: Set<UUID> = []
    /// The pause before a save (`scheduleProgramSync`).
    @ObservationIgnored private var programSyncTask: Task<Void, Never>?
    /// The save that is on its way, if one is.
    @ObservationIgnored private var programSendTask: Task<Void, Never>?

    /// Reads the device's copy for `userID` the first time it is needed (and
    /// again after a change of account). Returns the programmes it read then,
    /// nil when it was already loaded.
    @discardableResult
    private func loadProgramStoreIfNeeded(_ userID: String) -> [Program]? {
        guard programStoreUserID != userID else { return nil }
        programStoreUserID = userID
        let cached = ProgramStore(userID: userID, root: programStoreRoot).load()
        storedPrograms = Dictionary(cached.programs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        unsentProgramIDs = cached.state.unsent
        pendingProgramDeletes = cached.state.deletes
        syncedPrograms = [:]
        hasServerCopy = false
        return cached.programs
    }

    private func resetProgramSyncState() {
        programSyncTask?.cancel()
        programSyncTask = nil
        programStoreUserID = nil
        syncedPrograms = [:]
        storedPrograms = [:]
        unsentProgramIDs = []
        pendingProgramDeletes = []
        hasServerCopy = false
    }

    /// Programmes whose device copy is ahead of the server's: known to be
    /// unsent, or different from the server's copy (from the device's copy
    /// while the server's has not been fetched yet).
    private func programsOwed() -> [Program] {
        programs.filter { program in
            if unsentProgramIDs.contains(program.id) { return true }
            let baseline = hasServerCopy ? syncedPrograms[program.id] : storedPrograms[program.id]
            return baseline != program
        }
    }

    /// Saves shortly after a change. A burst of changes (finishing a workout
    /// touches the programme several times) becomes one save.
    private func scheduleProgramSync() {
        guard cloudUserID != nil else { return }
        programSyncTask?.cancel()
        programSyncTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, let self else { return }
            // From here a new change starts its own timer instead of
            // cancelling a save that is already on its way
            self.programSyncTask = nil
            await self.syncProgramsNow()
        }
    }

    /// Writes changed programmes to the device, then sends them and any
    /// deletes still owed to the server. Does nothing for a guest, and
    /// nothing over the network when nothing is owed.
    ///
    /// One save at a time: a call made while another is on its way waits
    /// for it, then sends whatever is still owed (usually nothing).
    func syncProgramsNow() async {
        let previous = programSendTask
        let task = Task { [weak self] in
            await previous?.value
            await self?.sendOwedPrograms()
        }
        programSendTask = task
        await task.value
    }

    private func sendOwedPrograms() async {
        guard let userID = cloudUserID else { return }
        loadProgramStoreIfNeeded(userID)
        let store = ProgramStore(userID: userID, root: programStoreRoot)
        let current = programs
        let owed = programsOwed()

        // The device's copy first: it is what survives a failed send
        for program in current where storedPrograms[program.id] != program {
            store.save(program)
            storedPrograms[program.id] = program
        }
        let currentIDs = Set(current.map(\.id))
        unsentProgramIDs.formUnion(owed.map(\.id))
        unsentProgramIDs.formIntersection(currentIDs)
        store.save(ProgramStore.State(order: current.map(\.id), unsent: unsentProgramIDs, deletes: pendingProgramDeletes))

        for program in owed {
            do {
                try await programBackend.save(program, userID)
            } catch {
                print("[AppState] Program '\(program.name)' not saved to the server yet: \(error)")
                continue
            }
            // Signed out or switched account while the save was in the air
            guard cloudUserID == userID else { return }
            syncedPrograms[program.id] = program
            // Changed again meanwhile: the newer version is still owed
            if programs.first(where: { $0.id == program.id }) == program {
                unsentProgramIDs.remove(program.id)
            }
        }
        for id in Array(pendingProgramDeletes) {
            do {
                try await programBackend.delete(id, userID)
            } catch {
                print("[AppState] Program \(id) not deleted on the server yet: \(error)")
                continue
            }
            guard cloudUserID == userID else { return }
            pendingProgramDeletes.remove(id)
        }
        guard cloudUserID == userID else { return }
        store.save(ProgramStore.State(order: programs.map(\.id), unsent: unsentProgramIDs, deletes: pendingProgramDeletes))
    }

    /// Saves now, without the usual pause. Called when the app is left,
    /// which is when an unsent change is most at risk.
    func flushProgramSync() {
        guard cloudUserID != nil else { return }
        programSyncTask?.cancel()
        programSyncTask = nil
        #if canImport(UIKit)
        // Keeps the app running for the few seconds the save needs
        let background = BackgroundTask(named: "Save programs")
        Task {
            await syncProgramsNow()
            background.end()
        }
        #else
        Task { await syncProgramsNow() }
        #endif
    }

    /// Scans every workout in every program and removes exercises that
    /// don't belong to the workout's split focus. Heals programs built
    /// before the split-aware filter was enforced — without this, users
    /// who created a program before the fix continue to see leaked
    /// upper-body exercises in Lower Body sessions until they manually
    /// regenerate.
    ///
    /// Safe to call repeatedly — idempotent. Programs whose workouts are
    /// already clean are untouched.
    /// Moves each active program's week forward with the calendar, counted
    /// from the day it was started, so a missed session never freezes the
    /// program. Weeks only move forward; finishing a week early still
    /// advances it (see `completeWorkout`).
    func syncProgramWeeks(now: Date = Date()) {
        for i in programs.indices where programs[i].isActive {
            if programs[i].startedAt == nil {
                programs[i].startedAt = now
                continue
            }
            if let week = programs[i].calendarWeek(on: now), week > programs[i].currentWeek {
                programs[i].currentWeek = week
            }
        }
    }

    // MARK: - Re-planning around injury changes

    /// One line for Home after sessions were re-planned around an injury
    /// change ("Left knee is now in the Return to Function phase…").
    var programUpdateNotice: String?

    @ObservationIgnored private var isReplanning = false
    @ObservationIgnored private var replanRequestedAgain = false
    /// True once the exercise catalog and the clinical tables a plan reads
    /// (injuries, prehab, rehab, protocols) have all loaded from the server.
    @ObservationIgnored private var clinicalCatalogsReady = false

    /// Re-plans the sessions not yet done in every active programme when the
    /// injuries it was planned around have changed: a new rehab phase after
    /// a check-in or with time, a severity edit, a new injury, or one that
    /// is no longer active. Sessions already done, logged loads and the
    /// person's own notes are kept (see `ProgramReplanner`).
    ///
    /// Cheap to call: it compares a short signature and returns when nothing
    /// changed. Called whenever the injuries change, when the app comes to
    /// the foreground (phases also move with time) and once the catalogs
    /// have loaded.
    func replanProgramsIfInjuriesChanged() async {
        // A plan from a half-loaded catalog would strip the sessions: wait
        // until everything a plan reads is in (also keeps this off while offline)
        guard clinicalCatalogsReady else { return }
        if isReplanning {
            replanRequestedAgain = true
            return
        }
        isReplanning = true
        defer { isReplanning = false }

        repeat {
            replanRequestedAgain = false
            let signature = ProgramReplanner.signature(for: selectedInjuries)
            let hasActiveInjury = selectedInjuries.contains(where: \.isActive)

            for program in programs where program.isActive && program.isPlanned {
                guard let planned = program.injurySignature else {
                    // Planned before signatures existed: today is its baseline
                    if let index = programs.firstIndex(where: { $0.id == program.id }) {
                        programs[index].injurySignature = signature
                    }
                    continue
                }
                guard planned != signature else { continue }
                // A rehab programme with nothing left to rehab has finished
                // its job; rebuilding it around no injury would empty it
                if program.goal.requiresActiveInjury && !hasActiveInjury { continue }

                // The rule rows for the injuries as they are now
                await refreshContraindications()

                let builder = ProgramBuilderViewModel()
                builder.configure(from: self)
                // Pauses from pain reports and flare-ups are temporary: plan
                // the full programme, then rest what the active flare-ups
                // rest in the weeks they cover (below), as when one is reported
                builder.suppressedExerciseIDs = []
                builder.exclusionRule = nil
                builder.experienceOverride = program.experienceLevel
                let suggested = TrainingSchedule.suggested(for: program.experienceLevel)
                builder.selectedDaysPerWeek = program.daysPerWeek ?? suggested.daysPerWeek
                builder.selectedSessionMinutes = program.sessionMinutes ?? suggested.sessionMinutes
                let fresh = await builder.buildProgram(
                    exercises: allExercises,
                    duration: program.lengthWeeks,
                    goal: program.goal,
                    injuries: selectedInjuries,
                    programID: program.id
                )

                guard let index = programs.firstIndex(where: { $0.id == program.id }) else { continue }
                let outcome = ProgramReplanner.merge(current: programs[index], fresh: fresh)
                var updated = outcome.program
                updated.injurySignature = signature
                programs[index] = updated
                guard !outcome.changedWorkouts.isEmpty else { continue }

                print("[AppState] Re-planned \(outcome.changedWorkouts.count) upcoming workouts of '\(program.name)' after an injury change")
                programUpdateNotice = ProgramReplanner.summary(before: planned, after: signature, injuries: selectedInjuries)
                applyFlareGuardToPrograms()
            }
        } while replanRequestedAgain
    }

    func repairStaleSplitWorkouts() {
        var didMutate = false
        for pIdx in programs.indices where !programs[pIdx].isPlanned {
            for wIdx in programs[pIdx].workouts.indices {
                let workout = programs[pIdx].workouts[wIdx]
                let focus = SplitFocus.fromWorkoutName(workout.name)
                guard focus != .general else { continue }

                let cleaned = workout.exercises.filter { we in
                    WorkoutGenerator.matchesSplitFocus(we.exercise, focus: focus)
                }
                if cleaned.count != workout.exercises.count {
                    programs[pIdx].workouts[wIdx].exercises = cleaned
                    didMutate = true
                }
            }
        }
        if didMutate {
            print("[AppState] Repaired stale split workouts in user's programs")
        }
    }

    /// User-saved/favorited workouts (independent of programs).
    var savedWorkouts: [Workout] = [] {
        didSet { persistSavedWorkouts() }
    }

    /// User-saved/bookmarked individual exercises.
    var savedExercises: [Exercise] = [] {
        didSet { persistSavedExercises() }
    }

    var needsOnboarding: Bool {
        !hasCompletedOnboarding
    }

    init() {
        // One-time reset so the user sees the redesigned onboarding flow.
        // Uses a versioned key — bump the suffix to force another reset.
        let redesignKey = "hasSeenRedesign_v5"
        if !UserDefaults.standard.bool(forKey: redesignKey) {
            UserDefaults.standard.set(true, forKey: redesignKey)
            UserDefaults.standard.set(false, forKey: "hasCompletedOnboarding")
        }

        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        self.isGuest = UserDefaults.standard.bool(forKey: "isGuest")
        self.checkIns = Self.loadCheckIns()
        self.flareUps = Self.loadFlareUps()
        self.weightUnit = WeightUnit(rawValue: UserDefaults.standard.string(forKey: "weightUnit") ?? "") ?? .pounds
        self.checkInSkippedOn = UserDefaults.standard.object(forKey: "checkInSkippedOn") as? Date
        self.currentUser = Self.loadUser()
        self.savedWorkouts = Self.loadSavedWorkouts()
        self.savedExercises = Self.loadSavedExercises()
        self.selectedInjuries = Self.loadInjuries()
        if hasCompletedOnboarding && currentUser != nil {
            isAuthenticated = true
        }
        if selectedInjuries.isEmpty {
            syncInjuriesFromUser()
            // Nothing on the device: the account may still have some
            loadInjuriesFromSupabase()
        }
    }

    // MARK: - Load Programs from Supabase

    /// Brings a signed-in person's programmes up to date: the device's copy
    /// is shown at once (it is all there is without a connection), then the
    /// server's copies are fetched and the two are reconciled. A programme
    /// with changes the server has not received keeps the device's version
    /// and is sent; every other programme takes the server's. Safe to call
    /// on every launch.
    func loadPrograms() async {
        guard let userID = cloudUserID else { return }
        if let cached = loadProgramStoreIfNeeded(userID), programs.isEmpty, !cached.isEmpty {
            programs = cached
            repairStaleSplitWorkouts()
        }
        let store = ProgramStore(userID: userID, root: programStoreRoot)
        do {
            let remote = try await programBackend.fetch(userID)
            // Signed out or switched account while the fetch was in the air
            guard cloudUserID == userID else { return }
            let owed = Set(programsOwed().map(\.id))
            let plan = ProgramSync.reconcile(local: programs, unsent: owed, deletes: pendingProgramDeletes, remote: remote)
            syncedPrograms = Dictionary(remote.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            hasServerCopy = true
            unsentProgramIDs = plan.send
            // Programmes that are gone from the server are gone from the device
            let kept = Set(plan.programs.map(\.id))
            for id in storedPrograms.keys where !kept.contains(id) {
                store.remove(id)
                storedPrograms[id] = nil
            }
            programs = plan.programs
            repairStaleSplitWorkouts()
            print("[AppState] Loaded \(remote.count) program(s) from Supabase; \(plan.send.count) to send, \(plan.delete.count) to delete")
        } catch {
            print("[AppState] Could not load programs from Supabase: \(error). Showing the \(programs.count) on this device")
        }
        // The week moves with the calendar; the main screen checked before
        // the programmes were in
        syncProgramWeeks()
    }

    // MARK: - Load Exercises from Supabase

    /// Fetches exercises, contraindications, and modifications from
    /// Supabase. Supabase is the sole source of truth — there is no
    /// bundled-JSON fallback. Each table is fetched independently so a
    /// partial Supabase outage (e.g. a single bad row in contraindications)
    /// doesn't zero out the exercise list. Transient connectivity failures
    /// auto-retry with a short backoff.
    func loadExercises() async {
        isLoadingExercises = true
        exerciseLoadError = nil
        defer { isLoadingExercises = false }

        // Last good catalog first: the app is usable at once, and offline
        let cached = ExerciseCache.load() ?? []
        if allExercises.isEmpty, !cached.isEmpty {
            allExercises = cached
            isLoadingExercises = false
            print("AppState: showing \(cached.count) cached exercises while refreshing")
        }

        // Single-shot connectivity probe up front. Hits the same Supabase
        // endpoint as the real fetch but on a fresh URLSession with a 6-second
        // timeout. The result lands in the Xcode console as `[Probe] ...`
        // — useful when the simulator says "offline mode" so we can tell
        // at a glance whether DNS, TLS, auth, or the request itself failed.
        let probe = await SupabaseService.probeConnectivity()
        print("[AppState] Probe result before load: succeeded=\(probe.succeeded), detail=\(probe.detail)")

        // Fire all three primary fetches concurrently so total wait is
        // bounded by the slowest fetch, not the sum. Each fetch handles
        // its own errors so a contras/mods failure can't zero out exercises.
        // Hard time bound: ~16 s for exercises (2 attempts × 8 s timeout),
        // ~8 s each for contras/mods (1 attempt). Running concurrently
        // means the whole load returns in ≤ 16 s worst case.
        async let exercisesAttempt: Result<[Exercise], Error> = Self.attempt(
            maxAttempts: 2
        ) { try await SupabaseService.fetchExercises() }

        async let modsAttempt: Result<[SupabaseModification], Error> = Self.attempt(
            maxAttempts: 1
        ) { try await SupabaseService.fetchModifications() }

        async let injuriesAttempt: Result<[SupabaseInjury], Error> = Self.attempt(
            maxAttempts: 1
        ) { try await SupabaseService.fetchInjuries() }

        async let progressionsAttempt: Result<[SupabaseProgression], Error> = Self.attempt(
            maxAttempts: 1
        ) { try await SupabaseService.fetchProgressions() }

        async let prehabAttempt: Result<[SupabasePrehabExercise], Error> = Self.attempt(
            maxAttempts: 1
        ) { try await SupabaseService.fetchPrehabExercises() }

        // Rehab catalog — only fetch regions the user actually has injuries in.
        // All rehab rows (a few hundred); region matching happens on device so
        // the "general" rows and prevention-focused rows are never left out.
        async let rehabAttempt: Result<[SupabaseRehabExercise], Error> = Self.attempt(
            maxAttempts: 1
        ) { try await SupabaseService.fetchRehabExercises() }

        async let protocolsAttempt: Result<[SupabaseRehabProtocol], Error> = Self.attempt(
            maxAttempts: 1
        ) { try await SupabaseService.fetchRehabProtocols() }

        // Exercises — critical. On failure populate the offline seed.
        switch await exercisesAttempt {
        case .success(let exercises):
            allExercises = exercises
            ExerciseCache.save(exercises)
            print("AppState: loaded \(exercises.count) exercises from Supabase ✓")
        case .failure(let error):
            let detail = Self.shortErrorDetail(for: error)
            if !cached.isEmpty {
                // The cached catalog is already showing; no need to alarm anyone
                print("AppState: Supabase unreachable — keeping \(cached.count) cached exercises. Reason: \(detail)")
            } else {
                let seed = OfflineExerciseSeed.all
                allExercises = seed
                exerciseLoadError = "Offline mode • \(seed.count) exercises • \(detail) — tap retry"
                print("AppState: Supabase unreachable — using offline seed of \(seed.count) exercises. Reason: \(detail) (full: \(error.localizedDescription))")
            }
        }

        // Modifications — non-critical. Empty list is a safe default.
        switch await modsAttempt {
        case .success(let mods):
            exerciseModifications = mods.map { mod in
                ExerciseModification(
                    baseExerciseId: SupabaseService.stableUUID(from: mod.baseExerciseId).uuidString.lowercased(),
                    injuryId: mod.injuryId,
                    name: mod.modificationName,
                    instruction: mod.description ?? "",
                    loadChange: mod.loadChange,
                    stabilityChange: mod.stabilityChange
                )
            }
            print("AppState: loaded \(exerciseModifications.count) modification rules from Supabase")
        case .failure(let error):
            exerciseModifications = []
            print("AppState: modifications failed — using empty set. \(error.localizedDescription)")
        }

        // Injury catalog — non-critical. Powers body-map → clinical-profile
        // matching. Empty list falls back to the InjuryFilter built-in profiles.
        switch await injuriesAttempt {
        case .success(let injuries):
            injuryCatalog = injuries
            print("AppState: loaded \(injuries.count) injury catalog rows from Supabase")
        case .failure(let error):
            injuryCatalog = []
            print("AppState: injury catalog failed — \(error.localizedDescription)")
        }

        // Contraindication rows are keyed by clinical injury ids and the table
        // is far bigger than one request can return, so only the rows for the
        // person's own injuries are fetched, resolved through the catalog above.
        await refreshContraindications()

        // Progression catalog — non-critical. Generator falls back to
        // straight prescription when this is empty.
        switch await progressionsAttempt {
        case .success(let progressions):
            progressionCatalog = progressions
            print("AppState: loaded \(progressions.count) progression rows from Supabase")
        case .failure(let error):
            progressionCatalog = []
            print("AppState: progressions failed — \(error.localizedDescription)")
        }

        // Prehab catalog — non-critical. Generator skips Block A when empty.
        switch await prehabAttempt {
        case .success(let prehab):
            prehabCatalog = prehab
            print("AppState: loaded \(prehab.count) prehab exercise rows from Supabase")
        case .failure(let error):
            prehabCatalog = []
            print("AppState: prehab catalog failed — \(error.localizedDescription)")
        }

        // Rehab catalog — non-critical. Generator falls back to prehab
        // block only when this is empty.
        switch await rehabAttempt {
        case .success(let rehab):
            rehabCatalog = rehab
            print("AppState: loaded \(rehab.count) rehab exercise rows from Supabase")
        case .failure(let error):
            rehabCatalog = []
            print("AppState: rehab catalog failed — \(error.localizedDescription)")
        }

        // Rehab protocols — non-critical. Without them rehab days fall back
        // to the generic tiers (rehab rows for the region, then prehab,
        // isometrics and mobility).
        switch await protocolsAttempt {
        case .success(let protocols):
            rehabProtocols = protocols
            print("AppState: loaded \(protocols.count) rehab protocol rows from Supabase")
        case .failure(let error):
            rehabProtocols = []
            print("AppState: rehab protocols failed — \(error.localizedDescription)")
        }

        updateFilteredExercises()
        print("AppState: filteredExercises count after load = \(filteredExercises.count)")

        // Everything a plan is built from is on hand (not the offline seed,
        // not a cached catalog with the clinical tables still missing)
        clinicalCatalogsReady = exerciseLoadError == nil && !allExercises.isEmpty && !injuryCatalog.isEmpty
            && !prehabCatalog.isEmpty && !rehabCatalog.isEmpty && !rehabProtocols.isEmpty
        Task { [weak self] in await self?.replanProgramsIfInjuriesChanged() }

        // Clinical contraindications — fire-and-forget in the background.
        // Table may not exist yet; built-in rules cover the gap. Putting
        // this in a detached Task so a hung request can't extend the
        // overall load time the user waits for.
        Task { [weak self] in
            await self?.loadClinicalContraindications()
        }
    }

    /// Background-only fetch — never blocks the loading spinner.
    private func loadClinicalContraindications() async {
        do {
            let clinicalRows = try await SupabaseService.fetchClinicalContraindications()
            var map: [BodyPart: Set<MuscleGroup>] = [:]
            for row in clinicalRows {
                if let bodyPart = BodyPart(rawValue: row.bodyRegion),
                   let muscle = MuscleGroup(rawValue: row.contraindicatedMuscle) {
                    map[bodyPart, default: []].insert(muscle)
                }
            }
            clinicalContraindicationMap = map
            print("AppState: loaded \(clinicalRows.count) clinical contraindication rules from Supabase")
        } catch {
            print("AppState: clinical contraindications not available — using built-in rules")
        }
    }

    // MARK: - Network Error Helpers

    /// Non-throwing variant of `withRetry` — returns a `Result` so the
    /// caller can run multiple operations concurrently via `async let`
    /// without one failure surfacing as a cancellation on the others.
    private static func attempt<T>(
        maxAttempts: Int = 3,
        operation: @Sendable () async throws -> T
    ) async -> Result<T, Error> {
        do {
            let value = try await withRetry(maxAttempts: maxAttempts, operation: operation)
            return .success(value)
        } catch {
            return .failure(error)
        }
    }

    /// Runs an async operation with up to 3 attempts, backing off on
    /// transient network failures only. Non-network errors throw
    /// immediately so we don't retry e.g. decoding bugs.
    private static func withRetry<T>(
        maxAttempts: Int = 3,
        operation: () async throws -> T
    ) async throws -> T {
        var lastError: Error?
        for attempt in 1...maxAttempts {
            do {
                return try await operation()
            } catch {
                lastError = error
                if attempt < maxAttempts, isTransientNetworkError(error) {
                    let backoffSeconds = Double(attempt) * 0.4
                    try? await Task.sleep(nanoseconds: UInt64(backoffSeconds * 1_000_000_000))
                    continue
                }
                throw error
            }
        }
        throw lastError ?? URLError(.unknown)
    }

    /// True for connectivity errors that are likely transient (offline,
    /// DNS unreachable, request timed out). Worth retrying once or twice.
    private static func isTransientNetworkError(_ error: Error) -> Bool {
        let urlError = error as? URLError
        guard let code = urlError?.code else { return false }
        switch code {
        case .notConnectedToInternet,
             .networkConnectionLost,
             .cannotFindHost,
             .cannotConnectToHost,
             .dnsLookupFailed,
             .timedOut:
            return true
        default:
            return false
        }
    }

    /// Short label naming the specific URLError code (e.g. "DNS failed",
    /// "TLS error"). Lets the offline banner tell us at a glance whether
    /// the simulator can't resolve, can't connect, can't TLS-handshake,
    /// or got an HTTP-level rejection.
    private static func shortErrorDetail(for error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet:     return "no internet"
            case .networkConnectionLost:      return "connection lost"
            case .cannotFindHost:             return "DNS failed (cannotFindHost)"
            case .dnsLookupFailed:            return "DNS failed (dnsLookupFailed)"
            case .cannotConnectToHost:        return "host refused"
            case .timedOut:                   return "timed out"
            case .secureConnectionFailed:     return "TLS handshake failed"
            case .serverCertificateUntrusted: return "TLS cert untrusted"
            case .badServerResponse:          return "bad server response"
            case .userAuthenticationRequired: return "auth required"
            default:                          return "URLError.\(urlError.code.rawValue)"
            }
        }
        if let svc = error as? SupabaseService.ServiceError {
            switch svc {
            case .badURL:                   return "bad URL"
            case .httpError(let code, _):   return "HTTP \(code)"
            case .emptyResponse:            return "empty response"
            case .decodingFailed:           return "decoding failed"
            case .encodingFailed:           return "encoding failed"
            }
        }
        return "error"
    }

    /// Translates the noisy `URLError` description into a short message
    /// suitable for the inline error banner.
    private static func friendlyMessage(for error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet:
                return "No internet connection"
            case .networkConnectionLost:
                return "Connection lost — tap retry"
            case .cannotFindHost, .dnsLookupFailed:
                return "Can't reach MotionIQ servers — check your connection"
            case .cannotConnectToHost:
                return "Can't connect to MotionIQ — check your connection"
            case .timedOut:
                return "Connection timed out — tap retry"
            default:
                return "Network error: \(urlError.localizedDescription)"
            }
        }
        return error.localizedDescription
    }

    // MARK: - Auth

    /// First-run setup is done. The first daily check-in is asked tomorrow, not today.
    func completeOnboarding(user: User, isGuest: Bool) {
        self.isGuest = isGuest
        _strengthProfile = nil
        var user = user
        if !isGuest { user.injuries = user.injuries.map(Self.withPhaseHeld) }
        currentUser = user
        selectedInjuries = user.injuries
        hasCompletedOnboarding = true
        isAuthenticated = true
        checkInSkippedOn = Date()
    }

    /// A returning account: adopt the signed-in person and pull what they saved.
    /// Returns whether they already have programs.
    @discardableResult
    func signIn(_ auth: AuthenticatedUser) async -> Bool {
        isGuest = false
        _strengthProfile = nil
        resetProgramSyncState()
        currentUser = User(id: auth.id, name: auth.name, email: auth.email, equipment: Equipment.allCases)
        isAuthenticated = true
        if let remote = try? await SupabaseService.fetchUserInjuries(userID: auth.id.uuidString) {
            selectedInjuries = remote
            currentUser?.injuries = remote
        }
        if let remote = try? await SupabaseService.fetchFlareUps(userID: auth.id.uuidString) {
            flareUps = remote
        }
        await loadPrograms()
        await strengthProfile.loadFromSupabase()
        return !programs.isEmpty
    }

    /// Picks up the session the SDK kept from last time, so the app opens signed in.
    func restoreSession() async {
        if currentUser != nil && hasCompletedOnboarding { return }
        guard let auth = await AuthService.shared.restoredUser() else { return }
        if await signIn(auth) {
            hasCompletedOnboarding = true
        }
    }

    // MARK: Email links

    /// A confirmation link opened the app and signed someone in while the
    /// first-run flow was still showing. `OnboardingContainerView` takes it from here.
    var linkSignIn: AuthenticatedUser?
    /// A link opened the app but couldn't sign anyone in; the account screen shows why.
    var authLinkNotice: String?
    /// A password-reset link opened the app; the app asks for the new password.
    var passwordResetUser: AuthenticatedUser?

    /// Handles the `motioniq://auth/…` links Supabase emails: confirm-address
    /// links sign the person in, reset links ask for a new password first.
    func handleAuthLink(_ url: URL) async {
        guard url.scheme?.lowercased() == "motioniq" else { return }
        let isPasswordReset = url.path.lowercased().contains("reset-password")
        do {
            let auth = try await AuthService.shared.session(fromLink: url, forPasswordReset: isPasswordReset)
            authLinkNotice = nil
            if isPasswordReset {
                passwordResetUser = auth
            } else {
                adopt(auth)
            }
        } catch {
            authLinkNotice = error.localizedDescription
        }
    }

    /// The new password is saved; carry on as that account.
    func finishPasswordReset() {
        guard let auth = passwordResetUser else { return }
        passwordResetUser = nil
        adopt(auth)
    }

    /// Backed out of a reset: drop the session the link created.
    func cancelPasswordReset() {
        passwordResetUser = nil
        Task { await AuthService.shared.signOut() }
    }

    /// Someone an email link just signed in. A guest keeps their local data
    /// under the new id, someone mid-setup continues as that account, and a
    /// person already signed in needs nothing.
    private func adopt(_ auth: AuthenticatedUser) {
        if hasCompletedOnboarding {
            if isGuest { convertGuest(to: auth) }
        } else {
            linkSignIn = auth
        }
    }

    /// Deletes the account on the server, then clears everything local.
    func deleteAccount() async throws {
        try await AuthService.shared.deleteAccount()
        signOut(discardingPrograms: true)
    }

    /// A guest who made an account: keep everything they built, now under their id.
    func convertGuest(to auth: AuthenticatedUser) {
        // From here the server's rules move each injury's phase
        let injuries = selectedInjuries.map(Self.withPhaseHeld)
        let savedPrograms = programs
        let previous = currentUser
        isGuest = false
        _strengthProfile = nil
        currentUser = User(
            id: auth.id,
            name: auth.name.isEmpty ? (previous?.name ?? "") : auth.name,
            email: auth.email,
            experienceLevel: previous?.experienceLevel ?? .beginner,
            goals: previous?.goals ?? [],
            injuries: injuries,
            equipment: previous?.equipment ?? Equipment.allCases,
            createdAt: previous?.createdAt ?? Date(),
            painReports: previous?.painReports ?? []
        )
        let userID = auth.id.uuidString
        Task {
            for injury in injuries { try? await SupabaseService.saveUserInjury(injury, userID: userID) }
        }
        // Everything the guest built is new to the account: all of it is owed
        resetProgramSyncState()
        loadProgramStoreIfNeeded(userID)
        unsentProgramIDs.formUnion(savedPrograms.map(\.id))
        scheduleProgramSync()
    }

    /// The hand-over of the last sign-out, so a test can wait for it.
    @ObservationIgnored private(set) var signOutTask: Task<Void, Never>?

    /// - Parameter discardingPrograms: true when the account itself is gone,
    ///   so nothing is owed to it and nothing of it stays on the device.
    func signOut(discardingPrograms: Bool = false) {
        // What this account is still owed goes out while its session is valid
        var owed: ProgramHandover?
        if let userID = cloudUserID {
            loadProgramStoreIfNeeded(userID)
            if discardingPrograms {
                ProgramStore(userID: userID, root: programStoreRoot).removeAll()
            } else {
                owed = ProgramHandover(
                    userID: userID, programs: programs, owed: programsOwed(), deletes: pendingProgramDeletes,
                    backend: programBackend, root: programStoreRoot
                )
            }
        }
        resetProgramSyncState()
        signOutTask = Task {
            if let owed { await owed.settle() }
            await AuthService.shared.signOut()
        }
        // The user goes first so the injury sync below has no account to write to
        currentUser = nil
        isAuthenticated = false
        isGuest = false
        hasCompletedOnboarding = false
        selectedInjuries = []
        programs = []
        savedWorkouts = []
        savedExercises = []
        checkIns = []
        flareUps = []
        checkInSkippedOn = nil
        pendingProgramRequest = nil
        _strengthProfile = nil
        selectedTab = .home
    }

    // MARK: - Daily check-in

    /// True once a day, after setup, until the person answers or skips.
    var needsCheckInToday: Bool {
        guard hasCompletedOnboarding, currentUser != nil, pendingProgramRequest == nil else { return false }
        let calendar = Calendar.current
        if let last = checkIns.last?.date, calendar.isDateInToday(last) { return false }
        if let skipped = checkInSkippedOn, calendar.isDateInToday(skipped) { return false }
        return true
    }

    func recordCheckIn(_ checkIn: DailyCheckIn) {
        checkIns.append(checkIn)
        // Today's pain score per injury feeds the rehab phase engine
        var injuries = selectedInjuries
        for update in checkIn.injuryUpdates {
            guard let pain = update.pain,
                  let idx = injuries.firstIndex(where: { $0.id == update.injuryId }) else { continue }
            injuries[idx].painScore = pain
        }
        selectedInjuries = injuries
        currentUser?.injuries = injuries
        if let userID = cloudUserID {
            Task {
                try? await SupabaseService.saveCheckIn(checkIn, userID: userID)
                // The rules read today's answers: a flare can regress a phase,
                // a confirmed full range of motion can unlock the next one
                await runRehabProgression()
            }
        }
    }

    // MARK: - Rehab progression (server rules)

    /// Asks the server's progression rules whether each active injury should
    /// advance, hold, regress or resolve, then adopts whatever phase they set.
    /// Guests have nothing on the server, so nothing happens for them.
    func runRehabProgression() async {
        guard let userID = cloudUserID else { return }
        var changed = false
        for injury in selectedInjuries where injury.isActive {
            guard let decision = try? await SupabaseService.applyProgression(userInjuryID: injury.id) else { continue }
            if decision.changedPhase {
                changed = true
                print("[AppState] \(injury.spokenName): \(decision.decision) → \(decision.toPhase ?? "resolved"). \(decision.reason ?? "")")
            }
        }
        // Resolved injuries drop out here: the server marked them inactive
        guard changed, let remote = try? await SupabaseService.fetchUserInjuries(userID: userID) else { return }
        selectedInjuries = remote
        currentUser?.injuries = remote
    }

    func skipCheckInToday() {
        checkInSkippedOn = Date()
    }

    private func persistCheckIns() {
        if let data = try? JSONEncoder().encode(checkIns) {
            UserDefaults.standard.set(data, forKey: "checkIns")
        }
    }

    private static func loadCheckIns() -> [DailyCheckIn] {
        guard let data = UserDefaults.standard.data(forKey: "checkIns") else { return [] }
        return (try? JSONDecoder().decode([DailyCheckIn].self, from: data)) ?? []
    }

    // MARK: - User Persistence

    private func persistUser() {
        guard let user = currentUser,
              let data = try? JSONEncoder().encode(user) else {
            UserDefaults.standard.removeObject(forKey: "currentUser")
            return
        }
        UserDefaults.standard.set(data, forKey: "currentUser")
    }

    private static func loadUser() -> User? {
        guard let data = UserDefaults.standard.data(forKey: "currentUser") else { return nil }
        return try? JSONDecoder().decode(User.self, from: data)
    }

    // MARK: - Pain Reports

    /// Exercise IDs hidden from programs because the user reported pain
    /// within the last `PainReport.suppressionDays`.
    var suppressedExerciseIDs: Set<UUID> {
        currentUser?.suppressedExerciseIDs ?? []
    }

    func activePainReport(for exerciseId: UUID) -> PainReport? {
        currentUser?.activePainReports.first { $0.exerciseId == exerciseId }
    }

    func reportPain(exercise: Exercise, level: Int, note: String?) {
        guard currentUser != nil else { return }
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let report = PainReport(
            exerciseId: exercise.id,
            exerciseName: exercise.name,
            painLevel: level,
            note: (trimmed?.isEmpty ?? true) ? nil : trimmed
        )
        currentUser?.painReports.removeAll { $0.exerciseId == exercise.id && $0.isActive }
        currentUser?.painReports.append(report)
        currentUser?.updatedAt = Date()
    }

    func clearPainReport(for exerciseId: UUID) {
        currentUser?.painReports.removeAll { $0.exerciseId == exerciseId && $0.isActive }
        currentUser?.updatedAt = Date()
    }

    /// Workout exercises minus anything currently paused by a pain report.
    /// Some rehab days build their exercises on the fly with fresh ids, so a
    /// report is matched by name as well as id.
    func visibleExercises(in workout: Workout) -> [WorkoutExercise] {
        let reports = currentUser?.activePainReports ?? []
        guard !reports.isEmpty else { return workout.exercises }
        let ids = Set(reports.map(\.exerciseId))
        let names = Set(reports.map { $0.exerciseName.lowercased() })
        return workout.exercises.filter {
            !ids.contains($0.exercise.id) && !names.contains($0.exercise.name.lowercased())
        }
    }

    /// Whether an exercise must stay out of anything built now: paused by a
    /// pain report (id or name) or excluded by an active flare-up. Used as a
    /// final pass over generated workouts, whatever pool they came from.
    func isExcludedFromNewWorkouts(_ exercise: Exercise) -> Bool {
        if suppressedExerciseIDs.contains(exercise.id) { return true }
        let name = exercise.name.lowercased()
        if currentUser?.activePainReports.contains(where: { $0.exerciseName.lowercased() == name }) == true {
            return true
        }
        return flareGuard.isExcluded(exercise)
    }

    // MARK: - Flare-ups

    /// Files the flare-ups from the end-of-workout question: one record per
    /// exercise (with the muscles it works), a pain pause on the exercise
    /// itself, and a rewrite of the next two weeks of scheduled workouts.
    func recordFlareUps(_ reports: [FlareReport], in logs: [ExerciseLog], workoutID: UUID) {
        let exercisesByID = Dictionary(
            logs.map { ($0.workoutItem.exercise.id, $0.workoutItem.exercise) },
            uniquingKeysWith: { first, _ in first }
        )
        var added: [FlareUp] = []
        for report in reports {
            guard let exercise = exercisesByID[report.exerciseId] else { continue }
            let injury = selectedInjuries.first { $0.id == report.injuryId }
            let flare = FlareUp(
                injuryId: injury?.id,
                injuryName: injury?.spokenName ?? "injury",
                exercise: exercise,
                painLevel: report.painLevel,
                workoutId: workoutID,
                note: report.note
            )
            flareUps.removeAll { $0.exerciseId == exercise.id && $0.isActive }
            flareUps.append(flare)
            added.append(flare)
            // The existing pain pause keeps the "PAUSED" pill on the exercise
            reportPain(exercise: exercise, level: max(1, report.painLevel), note: report.note)
        }
        guard !added.isEmpty else { return }

        // The session just finished is history; only what's still ahead changes
        applyFlareGuardToPrograms(excludingWorkoutID: workoutID)

        if let cloud = cloudUserID {
            Task {
                for flare in added {
                    try? await SupabaseService.saveFlareUp(
                        flare, userID: cloud, exerciseSourceID: exercisesByID[flare.exerciseId]?.sourceId
                    )
                }
            }
        }
    }

    /// Ends a flare-up's rest period early.
    func clearFlareUp(id: UUID) {
        guard let idx = flareUps.firstIndex(where: { $0.id == id }) else { return }
        flareUps[idx].clearedAt = Date()
        clearPainReport(for: flareUps[idx].exerciseId)
        if let cloud = cloudUserID {
            Task { try? await SupabaseService.clearFlareUp(id: id, userID: cloud) }
        }
    }

    /// Rewrites the next two weeks of every program so nothing the active
    /// flare-ups exclude is still scheduled: a safe stand-in where the
    /// catalog has one, otherwise the exercise is dropped.
    func applyFlareGuardToPrograms(excludingWorkoutID: UUID? = nil) {
        let rules = flareGuard
        guard !rules.isEmpty else { return }
        for p in programs.indices {
            let window = programs[p].currentWeek...(programs[p].currentWeek + 1)
            for w in programs[p].workouts.indices
            where !programs[p].workouts[w].isCompleted
                && programs[p].workouts[w].id != excludingWorkoutID
                && window.contains(programs[p].workouts[w].weekNumber) {
                if let rewritten = rules.rewrite(programs[p].workouts[w]) {
                    programs[p].workouts[w] = rewritten
                }
            }
        }
    }

    private func persistFlareUps() {
        if let data = try? JSONEncoder().encode(flareUps) {
            UserDefaults.standard.set(data, forKey: "flareUps")
        }
    }

    private static func loadFlareUps() -> [FlareUp] {
        guard let data = UserDefaults.standard.data(forKey: "flareUps") else { return [] }
        return (try? JSONDecoder().decode([FlareUp].self, from: data)) ?? []
    }

    // MARK: - Saved Workouts

    func toggleFavorite(workout: Workout) {
        if let idx = savedWorkouts.firstIndex(where: { $0.id == workout.id }) {
            savedWorkouts[idx].isFavorite.toggle()
            if !savedWorkouts[idx].isFavorite && !savedWorkouts[idx].isCustom {
                savedWorkouts.remove(at: idx)
            }
        } else {
            var saved = workout
            saved.isFavorite = true
            savedWorkouts.append(saved)
        }
    }

    func saveCustomWorkout(_ workout: Workout) {
        if let idx = savedWorkouts.firstIndex(where: { $0.id == workout.id }) {
            savedWorkouts[idx] = workout
        } else {
            savedWorkouts.append(workout)
        }
    }

    func updateExerciseNotes(workoutId: UUID, exerciseId: UUID, notes: String) {
        if let wi = savedWorkouts.firstIndex(where: { $0.id == workoutId }),
           let ei = savedWorkouts[wi].exercises.firstIndex(where: { $0.id == exerciseId }) {
            savedWorkouts[wi].exercises[ei].notes = notes.isEmpty ? nil : notes
        }
        // Also update in programs
        for pi in programs.indices {
            for wi in programs[pi].workouts.indices where programs[pi].workouts[wi].id == workoutId {
                if let ei = programs[pi].workouts[wi].exercises.firstIndex(where: { $0.id == exerciseId }) {
                    programs[pi].workouts[wi].exercises[ei].notes = notes.isEmpty ? nil : notes
                }
            }
        }
    }

    func isFavorite(workoutId: UUID) -> Bool {
        savedWorkouts.contains { $0.id == workoutId && $0.isFavorite }
    }

    var favoriteWorkouts: [Workout] {
        savedWorkouts.filter(\.isFavorite)
    }

    private func persistSavedWorkouts() {
        if let data = try? JSONEncoder().encode(savedWorkouts) {
            UserDefaults.standard.set(data, forKey: "savedWorkouts")
        }
    }

    private static func loadSavedWorkouts() -> [Workout] {
        guard let data = UserDefaults.standard.data(forKey: "savedWorkouts") else { return [] }
        return (try? JSONDecoder().decode([Workout].self, from: data)) ?? []
    }

    // MARK: - Saved Exercises

    func toggleSavedExercise(_ exercise: Exercise) {
        if let idx = savedExercises.firstIndex(where: { $0.id == exercise.id }) {
            savedExercises.remove(at: idx)
        } else {
            savedExercises.append(exercise)
        }
    }

    func isExerciseSaved(_ exercise: Exercise) -> Bool {
        savedExercises.contains { $0.id == exercise.id }
    }

    private func persistSavedExercises() {
        if let data = try? JSONEncoder().encode(savedExercises) {
            UserDefaults.standard.set(data, forKey: "savedExercises")
        }
    }

    private static func loadSavedExercises() -> [Exercise] {
        guard let data = UserDefaults.standard.data(forKey: "savedExercises") else { return [] }
        return (try? JSONDecoder().decode([Exercise].self, from: data)) ?? []
    }

    // MARK: - Injury Management

    func toggleInjury(for region: TappableBodyRegion) {
        if let index = selectedInjuries.firstIndex(where: { $0.name == region.name }) {
            selectedInjuries.remove(at: index)
        } else {
            let side: Side = switch region.bodySide {
            case .left: .left
            case .right: .right
            case .both: .both
            }
            let injury = Injury(name: region.name, bodyPart: region.bodyPart, side: side)
            selectedInjuries.append(injury)
        }
    }

    func removeInjury(_ injury: Injury) {
        selectedInjuries.removeAll { $0.id == injury.id }
        mirrorInjuriesToUser()
    }

    /// Adds an injury, or replaces the one it changes: the same id first,
    /// then the same spot on the body (one injury per region and side).
    func saveInjury(_ injury: Injury) {
        let injury = cloudUserID == nil ? injury : Self.withPhaseHeld(injury)
        var injuries = selectedInjuries
        if let index = injuries.firstIndex(where: { $0.id == injury.id })
            ?? injuries.firstIndex(where: { $0.bodyPart == injury.bodyPart && $0.side == injury.side }) {
            // A phase the person changed here (a step in the rehab check-in,
            // a restated start date) restarts the server's days-in-phase count
            if injuries[index].id == injury.id, injuries[index].currentPhase != injury.currentPhase {
                phaseEnteredIDs.insert(injury.id)
            }
            injuries[index] = injury
        } else {
            injuries.append(injury)
        }
        selectedInjuries = injuries
        mirrorInjuriesToUser()
    }

    /// Ids whose phase the person has just changed; read once by the next
    /// injury sync.
    @ObservationIgnored private var phaseEnteredIDs: Set<UUID> = []

    /// For a signed-in person the server owns the rehab phase: it starts
    /// where the injury's age and pain put it, and from there the server's
    /// rules move it (enough clean sessions, pain within limits, a flare).
    /// Holding the phase on the injury keeps the app on the server's phase
    /// instead of drifting ahead of it as the weeks pass. A guest has no
    /// server, so a guest's phase keeps following age and pain on the device.
    static func withPhaseHeld(_ injury: Injury) -> Injury {
        guard injury.phaseOverride == nil else { return injury }
        var held = injury
        held.phaseOverride = injury.currentPhase
        return held
    }

    /// The profile keeps its own copy of the injuries. Read, change, write
    /// back: assigning through `currentUser?.injuries` while reading
    /// `currentUser` on the same line is an overlapping access.
    private func mirrorInjuriesToUser() {
        guard var user = currentUser, user.injuries != selectedInjuries else { return }
        user.injuries = selectedInjuries
        currentUser = user
    }

    func isRegionInjured(_ region: TappableBodyRegion) -> Bool {
        selectedInjuries.contains { $0.name == region.name }
    }

    // MARK: - Injury Persistence

    /// Write-through cache: always save to UserDefaults for instant offline load,
    /// then sync to Supabase in the background.
    private func persistInjuries() {
        if let data = try? JSONEncoder().encode(selectedInjuries) {
            UserDefaults.standard.set(data, forKey: "selectedInjuries")
        }
    }

    private static func loadInjuries() -> [Injury] {
        guard let data = UserDefaults.standard.data(forKey: "selectedInjuries") else { return [] }
        return (try? JSONDecoder().decode([Injury].self, from: data)) ?? []
    }

    /// Diffs old vs new injury list and upserts added/modified rows,
    /// soft-deletes removed rows. Fire-and-forget — failures are logged only.
    private func syncInjuriesToSupabase(old: [Injury], new: [Injury]) {
        guard let userID = cloudUserID else { return }
        let oldIDs = Set(old.map(\.id))
        let newIDs = Set(new.map(\.id))

        let removed = old.filter { !newIDs.contains($0.id) }
        let addedOrChanged = new.filter { inj in
            !oldIDs.contains(inj.id) ||
            old.first(where: { $0.id == inj.id }) != inj
        }

        // Injuries the person has just moved into a new phase (see `saveInjury`)
        let entering = phaseEnteredIDs
        phaseEnteredIDs = []

        Task {
            for inj in addedOrChanged {
                // The phase is the app's to set when the injury is new and
                // when the person moved it. Otherwise it is the server's:
                // its rehab rules advance and regress it.
                let entered = entering.contains(inj.id)
                try? await SupabaseService.saveUserInjury(
                    inj, userID: userID, sendPhase: entered || !oldIDs.contains(inj.id), phaseEntered: entered
                )
            }
            for inj in removed {
                try? await SupabaseService.deleteUserInjury(id: inj.id, userID: userID)
            }
        }
    }

    /// On login: fetch injuries from Supabase and merge with local cache.
    /// Remote wins for any ID that exists in both — ensures the server is the
    /// source of truth while keeping offline-created injuries intact.
    func loadInjuriesFromSupabase() {
        guard let userID = cloudUserID else { return }
        Task { [weak self] in
            guard let self else { return }
            guard let remote = try? await SupabaseService.fetchUserInjuries(userID: userID),
                  !remote.isEmpty else { return }
            await MainActor.run {
                let remoteIDs = Set(remote.map(\.id))
                // Keep any local injuries that aren't on the server yet
                let localOnly = self.selectedInjuries.filter { !remoteIDs.contains($0.id) }
                self.selectedInjuries = remote + localOnly
            }
        }
    }

    /// Populates `selectedInjuries` from the user's profile injuries (legacy path).
    ///
    /// This runs every time the profile changes, and it used to fetch the
    /// server's injuries as well. An injury edit saves the injury and then
    /// updates the profile, so the fetch raced the save: when the fetch came
    /// back first it put the old injury back and sent that to the server. The
    /// server's injuries are fetched where they can change: at sign-in and
    /// after the rehab rules have run (`runRehabProgression`).
    func syncInjuriesFromUser() {
        let userInjuries = currentUser?.injuries.filter(\.isActive) ?? []
        if selectedInjuries.isEmpty && !userInjuries.isEmpty {
            selectedInjuries = userInjuries
        }
    }

    /// Updates the user's injury list and re-syncs to the filter pipeline.
    func updateUserInjuries(_ injuries: [Injury]) {
        currentUser?.injuries = injuries
        syncInjuriesFromUser()
    }

    // MARK: - Workout Generation

    // MARK: - Workout Completion

    /// Called when the user taps "Finish" in ActiveWorkoutView.
    /// Saves logged sets, marks the workout complete, then asks GPT to
    /// update the next session's prescribed weights via progressive overload.
    func completeWorkout(workout: Workout, exercises: [ExerciseLog], durationSeconds: Int, flares: [FlareReport] = []) {
        guard let user = currentUser else { return }
        let cloud = cloudUserID  // nil for guests: progress stays on the device
        let flareByExercise = Dictionary(flares.map { ($0.exerciseId, $0) }, uniquingKeysWith: { first, _ in first })

        Task {
            // 1. Roll every completed set into the local strength record. A
            //    flare-up's pain lands on that exercise's sets.
            for log in exercises {
                let completedSets = log.sets.filter(\.isCompleted)
                let pain = flareByExercise[log.workoutItem.exercise.id].map { Double($0.painLevel) }
                for (i, set) in completedSets.enumerated() {
                    strengthProfile.recordSet(ExerciseSetLog(
                        exerciseId: log.workoutItem.exercise.id,
                        workoutId: workout.id,
                        setNumber: i + 1,
                        repsCompleted: set.reps,
                        weightUsedLbs: set.weight > 0 ? set.weight : nil,
                        painDuring: pain
                    ))
                }
            }

            // 1a. Remember the flare-ups and steer the next two weeks around them
            if !flares.isEmpty {
                recordFlareUps(flares, in: exercises, workoutID: workout.id)
            }

            // 2. Mark the workout as completed in the local programs array
            guard let pIdx = programs.firstIndex(where: { $0.id == workout.programId }),
                  let wIdx = programs[pIdx].workouts.firstIndex(where: { $0.id == workout.id })
            else { return }

            programs[pIdx].workouts[wIdx].isCompleted = true
            programs[pIdx].workouts[wIdx].completedAt = Date()

            // 2b. Local double progression: recompute the recommended load for
            //     every lift logged with a weight and push it to all future
            //     occurrences in this program. Instant and offline-safe.
            var decisions: [UUID: ProgressiveOverloadService.Decision] = [:]
            for log in exercises {
                let done = log.sets.filter(\.isCompleted).map { (weight: $0.weight, reps: $0.reps) }
                let exerciseID = log.workoutItem.exercise.id
                if let d = ProgressiveOverloadService.nextLoad(
                    exercise: log.workoutItem.exercise,
                    prescribedReps: log.workoutItem.reps,
                    completedSets: done,
                    priorShortSessions: strengthProfile.shortSessionStreak(for: exerciseID),
                    // Steps and wording in the person's own unit
                    unit: weightUnit
                ) {
                    decisions[exerciseID] = d
                    // The two-strike rule: a load drops only when the rep
                    // range is missed two sessions running
                    strengthProfile.recordSessionOutcome(exerciseID: exerciseID, fellShort: d.fellShort)
                }
            }
            for i in programs[pIdx].workouts.indices where !programs[pIdx].workouts[i].isCompleted {
                for e in programs[pIdx].workouts[i].exercises.indices {
                    guard let d = decisions[programs[pIdx].workouts[i].exercises[e].exercise.id] else { continue }
                    programs[pIdx].workouts[i].exercises[e].prescribedWeightLbs = d.weight
                    // Its own field: the injury advice and the person's own
                    // note on this lift stay where they are
                    programs[pIdx].workouts[i].exercises[e].loadNote = d.note
                }
            }

            // 2c. Advance the program week once every workout in it is done
            let week = programs[pIdx].currentWeek
            let weekDone = programs[pIdx].workouts.filter { $0.weekNumber == week }.allSatisfy(\.isCompleted)
            if weekDone && week < programs[pIdx].lengthWeeks.rawValue {
                programs[pIdx].currentWeek = week + 1
            }
            // The programme itself (completion, loads, week) is saved for a
            // signed-in person by these changes (`programs.didSet`)

            // 3. Send the session's logs (one row per exercise; the rehab
            //    rules read sessions and pain from these). Last on purpose:
            //    with a weak signal these calls can take a long time, and the
            //    recommended loads and the week used to wait behind them.
            if let cloud {
                for log in exercises {
                    let done = log.sets.filter(\.isCompleted)
                    guard !done.isEmpty, let sourceID = log.workoutItem.exercise.sourceId else { continue }
                    let flare = flareByExercise[log.workoutItem.exercise.id]
                    try? await SupabaseService.logExerciseSession(
                        userID: cloud,
                        programID: workout.programId,
                        exerciseID: sourceID,
                        setsCompleted: done.count,
                        repsCompleted: done.map { String($0.reps) }.joined(separator: ","),
                        weightLbs: done.map(\.weight).max().flatMap { $0 > 0 ? $0 : nil },
                        rpe: nil,
                        painDuring: flare?.painLevel,
                        userInjuryID: flare?.injuryId
                    )
                }
                // 3a. Let the server's rehab rules react to the new session
                await runRehabProgression()
            }

            // The programme list may have changed while the logs were sent
            guard let current = programs.firstIndex(where: { $0.id == workout.programId }) else { return }

            // 4. Find the next incomplete workout in this program
            let incomplete = programs[current].workouts.filter { !$0.isCompleted }
            let nextWorkout: Workout? = incomplete.sorted { (a: Workout, b: Workout) -> Bool in
                if a.weekNumber != b.weekNumber { return a.weekNumber < b.weekNumber }
                return a.dayNumber < b.dayNumber
            }.first

            guard let next = nextWorkout else { return }

            // With AI off, the local double-progression decisions above are
            // the whole story; nothing to send to the edge function.
            guard AIFeatures.enabled else { return }

            // 5. Build the completed session summary for GPT
            let sessionSummary: [[String: Any]] = exercises.compactMap { log in
                let done = log.sets.filter(\.isCompleted)
                guard !done.isEmpty else { return nil }
                let weights = done.compactMap { $0.weight > 0 ? $0.weight : nil }
                let avgWeight = weights.isEmpty ? 0.0 : weights.reduce(0, +) / Double(weights.count)
                let avgReps = done.map(\.reps).reduce(0, +) / done.count
                return [
                    "name": log.workoutItem.exercise.name,
                    "exerciseId": log.workoutItem.exercise.id.uuidString,
                    "setsCompleted": done.count,
                    "avgWeightLbs": avgWeight,
                    "avgReps": avgReps,
                    "topSetWeightLbs": weights.max() ?? 0,
                    "maxPain": flareByExercise[log.workoutItem.exercise.id]?.painLevel ?? 0
                ]
            }

            // 6. Build strength profile snapshot for GPT context
            var profileSnapshot: [String: Any] = [:]
            for log in exercises {
                let ex = log.workoutItem.exercise
                if let record = strengthProfile.record(for: ex.id) {
                    profileSnapshot[ex.name] = [
                        "lastWeightLbs": record.lastUsedWeight,
                        "estimated1RM": record.estimated1RM as Any
                    ]
                }
            }

            // 7. Call GPT to adapt the next workout's prescriptions
            do {
                let result = try await SupabaseService.adaptNextWorkout(
                    completedSession: sessionSummary,
                    nextWorkout: next,
                    strengthProfile: profileSnapshot,
                    goal: programs[current].goal,
                    experienceLevel: user.experienceLevel,
                    weekNumber: next.weekNumber,
                    injuries: selectedInjuries
                )

                // 8. Apply the adapted prescriptions to the next workout
                guard let nIdx = programs[current].workouts.firstIndex(where: { $0.id == next.id }) else { return }
                for adapted in result.adaptedExercises {
                    if let eIdx = programs[current].workouts[nIdx].exercises.firstIndex(where: { $0.id == adapted.id }) {
                        programs[current].workouts[nIdx].exercises[eIdx].sets = adapted.sets
                        programs[current].workouts[nIdx].exercises[eIdx].reps = adapted.reps
                        // The local double-progression decision is authoritative for load;
                        // the AI only fills in lifts it couldn't be computed for.
                        let exId = programs[current].workouts[nIdx].exercises[eIdx].exercise.id
                        if decisions[exId] == nil, adapted.prescribedWeightLbs > 0 {
                            programs[current].workouts[nIdx].exercises[eIdx].prescribedWeightLbs = adapted.prescribedWeightLbs
                        }
                        if decisions[exId] == nil, let note = adapted.coachNote {
                            programs[current].workouts[nIdx].exercises[eIdx].loadNote = note
                        }
                    }
                }
            } catch {
                print("[AppState] adaptNextWorkout failed: \(error) — next workout keeps current prescriptions")
            }
        }
    }

    func generateWorkout() {
        let injuries = selectedInjuries
        let tolerance = InjuryToleranceBuilder.build(from: injuries)

        let generator = WorkoutGenerator(clinicalMapping: clinicalContraindicationMap)
        generatedWorkout = generator.generateWorkout(
            from: filteredExercises,
            goal: activeTrainingGoal,
            injuries: injuries,
            substitutions: lastSubstitutions,
            injuryTolerance: tolerance,
            excludedExerciseIDs: excludedExerciseIDs
        ).filter { !isExcludedFromNewWorkouts($0.exercise) }
    }

    func generateTodayWorkout(goal: TrainingGoal) {
        let tolerance = InjuryToleranceBuilder.build(from: selectedInjuries, catalog: injuryCatalog)
        let result = ExerciseFilterService().filterWithSubstitutions(
            exercises: allExercises,
            selectedMuscles: selectedMuscles,
            selectedInjuries: selectedInjuries,
            contraindications: contraindicationsByExercise,
            modifications: exerciseModifications,
            injuryTolerance: tolerance,
            ruleIndex: InjuryRuleIndex(injuries: selectedInjuries, catalog: injuryCatalog)
        )
        lastSubstitutions = result.substitutions
        let generator = WorkoutGenerator(clinicalMapping: clinicalContraindicationMap)
        generatedWorkout = generator.generateWorkout(
            from: result,
            goal: goal,
            injuries: selectedInjuries,
            injuryTolerance: tolerance,
            excludedExerciseIDs: excludedExerciseIDs
        ).filter { !isExcludedFromNewWorkouts($0.exercise) }
    }

    // MARK: - Private

    /// Sets the generated workout directly. Used by previews and tests.
    func setGeneratedWorkout(_ items: [WorkoutItem]) {
        generatedWorkout = items
    }

    #if DEBUG
    /// Creates an AppState populated with a sample rehab workout for previews.
    static func previewWithWorkout() -> AppState {
        let state = AppState()
        let exercises = [
            Exercise(name: "Wall Sit Isometric Hold", movementPattern: "squat", movementTags: ["isometric"], primaryMuscles: ["quadriceps"], equipment: ["Bodyweight"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low", isRehab: true),
            Exercise(name: "Banded Terminal Knee Extension", movementPattern: "rehab", primaryMuscles: ["quadriceps"], equipment: ["Resistance Band"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low", isRehab: true),
            Exercise(name: "Seated Leg Curl", movementPattern: "hinge", movementTags: ["isolation"], primaryMuscles: ["hamstrings"], equipment: ["Machine"], difficulty: "Beginner", impactLevel: "Low", spinalLoad: "Low", isPrehab: true),
            Exercise(name: "Standing Calf Raise", movementPattern: "squat", movementTags: ["isolation"], primaryMuscles: ["calves"], equipment: ["Bodyweight"], difficulty: "Beginner"),
            Exercise(name: "Lat Pulldown", movementPattern: "pull", movementTags: ["compound"], primaryMuscles: ["lats"], equipment: ["Cable Machine"], difficulty: "Intermediate"),
        ]
        state.selectedInjuries = [
            Injury(name: "Patellar Tendinitis", bodyPart: .kneeLeft, severity: .moderate)
        ]
        state.generatedWorkout = [
            WorkoutItem(id: UUID(), exercise: exercises[0], sets: 5, reps: "30-45 sec", reason: "Isometric hold — reduces pain and maintains activation around your left knee without joint movement."),
            WorkoutItem(id: UUID(), exercise: exercises[1], sets: 3, reps: "10-15", reason: "Rehab exercise targeting your left knee — controlled loading to promote tissue healing."),
            WorkoutItem(id: UUID(), exercise: exercises[2], sets: 2, reps: "12-15", reason: "Activation exercise for muscles around your left knee — light neuromuscular priming.", isSubstitution: true, modificationReason: "Safer alternative for patellar loading"),
            WorkoutItem(id: UUID(), exercise: exercises[3], sets: 3, reps: "12-15", reason: "Light strengthening away from your left knee to maintain overall fitness during recovery."),
            WorkoutItem(id: UUID(), exercise: exercises[4], sets: 3, reps: "12-15", reason: "Pull that works away from your injured left knee."),
        ]
        return state
    }
    #endif

    private func updateFilteredExercises() {
        let tolerance = InjuryToleranceBuilder.build(from: selectedInjuries, catalog: injuryCatalog)
        let result = ExerciseFilterService().filterWithSubstitutions(
            exercises: allExercises,
            selectedMuscles: selectedMuscles,
            selectedInjuries: selectedInjuries,
            contraindications: contraindicationsByExercise,
            modifications: exerciseModifications,
            injuryTolerance: tolerance,
            ruleIndex: InjuryRuleIndex(injuries: selectedInjuries, catalog: injuryCatalog)
        )
        filteredExercises = result.exercises
        lastSubstitutions = result.substitutions
    }
}

/// The program to build as soon as the main screen appears after setup.
struct ProgramRequest: Identifiable, Equatable {
    let id = UUID()
    let goal: Goal
    let length: ProgramLength
}

enum AppTab: Int, Hashable, CaseIterable {
    case home = 0
    case body = 1
    case programs = 2
    case profile = 3

    var title: String {
        switch self {
        case .home: "Home"
        case .body: "Body"
        case .programs: "Programs"
        case .profile: "You"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .body: "figure.stand"
        case .programs: "list.bullet.rectangle.portrait"
        case .profile: "person.fill"
        }
    }
}
