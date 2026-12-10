import Testing
import Foundation
import StoreKit
import StoreKitTest
@testable import MotionIQ

/// The paid version: what the free app includes, and buying Pro through
/// Apple's test store (`MotionIQPro.storekit`, in this folder). No real
/// purchase is made and nothing reaches the App Store.
@MainActor
@Suite(.serialized)
struct ProTests {

    /// Settings that belong to one test and nothing else.
    private func scratchDefaults() -> UserDefaults {
        let name = "miq-pro-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    // MARK: What the free app includes

    @Test("The free app builds two programs anyone can start, up to eight weeks; everything else needs Pro")
    func whatTheFreeAppBuilds() {
        let free = Goal.programOptions.filter { ProLimits.isFree($0) }
        #expect(Set(free) == [.strength, .returnToWorkout])

        // The free app must never be empty: a beginner with no injury and no
        // equipment can start every free program
        let beginner = User(name: "New", experienceLevel: .beginner, equipment: [.bodyweight])
        for goal in free {
            #expect(goal.isAvailable(forUser: beginner, hasActiveInjury: false), "\(goal.displayName) is free but cannot be started")
        }

        #expect(ProgramLength.allCases.filter { ProLimits.isFree($0) } == [.fourWeeks, .eightWeeks])

        for goal in Goal.programOptions {
            for length in ProgramLength.allCases {
                #expect(ProLimits.lock(goal: goal, length: length, isPro: true) == nil)
                let lock = ProLimits.lock(goal: goal, length: length, isPro: false)
                #expect((lock == nil) == (ProLimits.isFree(goal) && ProLimits.isFree(length)))
            }
        }
        #expect(ProLimits.lock(goal: .rehabilitation, length: .sixteenWeeks, isPro: false) == .programTypes)
        #expect(ProLimits.lock(goal: .strength, length: .twelveWeeks, isPro: false) == .longPrograms)
        #expect(ProLimits.lock(goal: .strength, length: .eightWeeks, isPro: false) == nil)

        // The purchase screen names what it sells
        let programs = ProFeature.programTypes.detail
        for goal in Goal.programOptions where !ProLimits.isFree(goal) {
            #expect(programs.contains(goal.displayName))
        }
        #expect(ProFeature.longPrograms.detail.contains("12 and 16 weeks"))
    }

    @Test("The builder's questions stop at a Pro choice until the person has Pro")
    func builderStopsAtProChoices() {
        let builder = ProgramBuilderViewModel()
        builder.builderStep = .duration
        builder.selectedDuration = .sixteenWeeks
        #expect(!builder.canAdvance)
        builder.selectedDuration = .eightWeeks
        #expect(builder.canAdvance)

        builder.builderStep = .goal
        builder.selectedGoal = .rehabilitation
        #expect(!builder.canAdvance)
        builder.selectedGoal = .strength
        #expect(builder.canAdvance)

        builder.isPro = true
        builder.selectedGoal = .hyroxConditioning
        builder.selectedDuration = .sixteenWeeks
        #expect(builder.canAdvance)
    }

    @Test("On the free app a load is shown when it holds or drops, never when it goes up")
    func loadsOnTheFreeApp() {
        // Pro: whatever the planner recommends
        #expect(ProLimits.visibleLoad(recommended: 140, lastLogged: 135, isPro: true) == 140)
        #expect(ProLimits.visibleLoad(recommended: 140, lastLogged: nil, isPro: true) == 140)
        // Free: a drop and a hold are safety, and are shown
        #expect(ProLimits.visibleLoad(recommended: 120, lastLogged: 135, isPro: false) == 120)
        #expect(ProLimits.visibleLoad(recommended: 135, lastLogged: 135, isPro: false) == 135)
        // Free: an increase and a first estimate are coaching, and are not
        #expect(ProLimits.visibleLoad(recommended: 140, lastLogged: 135, isPro: false) == nil)
        #expect(ProLimits.visibleLoad(recommended: 140, lastLogged: nil, isPro: false) == nil)
        #expect(ProLimits.visibleLoad(recommended: nil, lastLogged: 135, isPro: false) == nil)

        // Whatever the free app starts the set tracker on (the load shown, or
        // failing that the last one logged) is never more than the planner's
        for (recommended, last) in [(120.0, 135.0), (135.0, 135.0), (140.0, 135.0), (95.0, 45.0)] {
            let shown = ProLimits.visibleLoad(recommended: recommended, lastLogged: last, isPro: false)
            #expect((shown ?? last) <= recommended)
        }
    }

    @Test("The free app runs one program at a time and Pro four; a program already running is never switched off")
    func programCap() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("miq-pro-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let app = AppState()
        // Whoever is signed in on this device, nothing here reaches a server
        app.programBackend = ProgramBackend(fetch: { _ in [] }, save: { _, _ in }, delete: { _, _ in })
        app.programStoreRoot = root
        app.pro = ProStore(defaults: scratchDefaults())
        #expect(!app.isPro && app.maxActivePrograms == 1)

        app.addProgram(Program(name: "First", goal: .strength))
        app.addProgram(Program(name: "Second", goal: .strength))
        // Newest first: the second one waits, the first keeps running
        #expect(app.programs.map(\.isActive) == [false, true])

        app.pro.apply(entitled: true)
        #expect(app.isPro && app.maxActivePrograms == 4)
        app.addProgram(Program(name: "Third", lengthWeeks: .sixteenWeeks, goal: .rehabilitation))
        #expect(app.programs.first?.isActive == true)
        #expect(app.programs.filter(\.isActive).count == 2)

        // Pro ends: what is running keeps running, and nothing more starts
        app.pro.apply(entitled: false)
        #expect(app.programs.filter(\.isActive).count == 2)
        app.addProgram(Program(name: "Fourth", goal: .strength))
        #expect(app.programs.first?.isActive == false)
        #expect(app.programs.filter(\.isActive).count == 2)
    }

    // MARK: Buying

    /// Apple's test store with nothing bought yet. It sells what
    /// `MotionIQPro.storekit` lists and never asks anyone to confirm.
    private func testStore() throws -> SKTestSession {
        let url = try #require(
            Bundle(for: BundleToken.self).url(forResource: "MotionIQPro", withExtension: "storekit"),
            "MotionIQPro.storekit is missing from the test bundle"
        )
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        return session
    }

    @Test(
        "Buying Pro in Apple's test store switches it on and keeps it over a relaunch; when it runs out, Pro goes",
        .needsAppleTestStore
    )
    func buyingPro() async throws {
        let session = try testStore()
        defer { session.clearTransactions() }

        let defaults = scratchDefaults()
        let store = ProStore(defaults: defaults)

        // What the app does at launch: listen for changes, ask Apple, load
        // the plans. The plans and prices come from the store, in the order
        // offered
        await store.start()
        #expect(!store.isPro)
        #expect(store.loadState == .ready)
        #expect(!store.isShowingSamples, "the test store's plans did not load, so the samples were shown")
        #expect(store.plans.map(\.id) == ProStore.productIDs)
        let monthly = try #require(store.plans.first)
        #expect(monthly.title == "Monthly" && monthly.priceLine == "$39.99 a month" && monthly.monthlyPrice == nil)
        let yearly = try #require(store.plans.last)
        #expect(yearly.title == "Yearly" && yearly.priceLine == "$399.99 a year" && yearly.monthlyPrice == "$33.33")
        #expect(monthly.freeTrial == nil && yearly.freeTrial == nil)

        // Buying switches Pro on, and the purchase carries the person's id
        let account = UUID()
        let outcome = try await store.purchase(monthly.id, accountToken: account)
        #expect(outcome == .purchased)
        #expect(store.isPro)
        var tokens: [UUID?] = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result { tokens.append(transaction.appAccountToken) }
        }
        #expect(tokens == [account])

        // The next launch: Pro at once from what was kept, then confirmed by Apple
        let relaunched = ProStore(defaults: defaults)
        #expect(relaunched.isPro)
        await relaunched.refreshEntitlement()
        #expect(relaunched.isPro)

        // A reinstall knows nothing until Restore Purchases asks Apple
        let reinstalled = ProStore(defaults: scratchDefaults())
        #expect(!reinstalled.isPro)
        try await reinstalled.restore()
        #expect(reinstalled.isPro)

        // The subscription runs out. Apple sends no message for that; the
        // app asks again, as Restore Purchases does, and Pro goes, here and
        // on the next launch
        try session.expireSubscription(productIdentifier: monthly.id)
        try await store.restore()
        #expect(!store.isPro, "Pro stayed on after the subscription ran out")
        #expect(!ProStore(defaults: defaults).isPro)
    }

    @Test("A refund switches Pro off without anyone asking", .needsAppleTestStore)
    func refund() async throws {
        let session = try testStore()
        defer { session.clearTransactions() }

        // A guest buys the yearly plan
        let defaults = scratchDefaults()
        let store = ProStore(defaults: defaults)
        await store.start()
        #expect(try await store.purchase(ProStore.productIDs[1], accountToken: nil) == .purchased)
        #expect(store.isPro)

        // Apple takes the purchase back. Nothing is called here: the store
        // hears of it by itself, as it does while the app is open
        let bought = try #require(session.allTransactions().last)
        try session.refundTransaction(identifier: bought.identifier)
        for _ in 0..<40 where store.isPro {
            try await Task.sleep(for: .milliseconds(250))
        }
        #expect(!store.isPro, "Pro stayed on after the purchase was refunded")
        #expect(!ProStore(defaults: defaults).isPro)
    }

    @Test("A plan the store does not have cannot be bought, and nothing is switched on")
    func unknownPlan() async {
        let store = ProStore(defaults: scratchDefaults())
        await #expect(throws: ProStore.PurchaseError.self) {
            _ = try await store.purchase("motioniq.pro.missing", accountToken: nil)
        }
        #expect(!store.isPro)
    }
}

private final class BundleToken {}

private extension Trait where Self == ConditionTrait {
    /// Apple's test store turns the app away on a simulator older than the
    /// Xcode that built it. Seen 2026-12-10 with Xcode 27: the iOS 26.3
    /// simulator logs "not installed for development" and sells nothing,
    /// the iOS 27.0 simulator works. So the tests that buy need an iOS 27
    /// simulator, and are skipped (not failed) on an older one.
    nonisolated static var needsAppleTestStore: Self {
        .enabled(
            if: ProcessInfo.processInfo.isOperatingSystemAtLeast(
                OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0)
            ),
            "Apple's test store needs an iOS 27 simulator with this Xcode"
        )
    }
}
