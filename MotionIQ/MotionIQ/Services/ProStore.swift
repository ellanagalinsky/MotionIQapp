import Foundation
import Observation
import StoreKit

/// MotionIQ Pro: what can be bought, and whether this person has it.
///
/// The subscriptions are sold through Apple (StoreKit 2). Apple is the
/// record of who has paid: the app asks it at launch and whenever a
/// transaction changes (a renewal, a refund, a purchase on another device),
/// and keeps the last answer so Pro does not switch off for a moment each
/// time the app opens.
///
/// A purchase belongs to the Apple account, not to the MotionIQ account, so
/// a guest can subscribe and nothing is lost by signing in or out.
///
/// What Pro unlocks is not decided here; see `ProFeature.swift`.
@Observable
final class ProStore {

    /// The subscriptions that unlock Pro, in the order they are offered.
    /// They have to exist under exactly these ids in App Store Connect, in
    /// one subscription group. An id that does not exist there is left out
    /// of the purchase screen, so the yearly plan can be added later
    /// without an app update.
    static let productIDs = ["motioniq.pro.monthly", "motioniq.pro.yearly"]

    enum LoadState: Equatable {
        case idle, loading, ready
        /// The App Store could not be reached, or it has none of the plans.
        case unavailable
    }

    enum Outcome: Equatable {
        case purchased
        /// Waiting on someone else: Ask to Buy, or the bank.
        case pending
        case cancelled
    }

    enum PurchaseError: Error {
        case planUnavailable
        /// Apple's receipt for the purchase could not be checked.
        case unverified
        /// Apple answered with a receipt that is refunded or already over,
        /// so no subscription started.
        case notActive
    }

    /// A subscription as the purchase screen shows it.
    struct Plan: Identifiable, Equatable {
        let id: String
        /// "Monthly"
        let title: String
        /// "$39.99", in the person's own currency.
        let price: String
        /// "month"
        let period: String
        /// What a longer plan costs per month, "$33.33".
        let monthlyPrice: String?
        /// "7 days", when the plan starts with a free trial the person can
        /// still have.
        let freeTrial: String?

        /// "$39.99 a month"
        var priceLine: String { "\(price) a \(period)" }
    }

    /// The plans on sale. Empty until `loadPlans` has reached the App Store.
    private(set) var plans: [Plan] = []
    private(set) var loadState: LoadState = .idle
    private(set) var isPurchasing = false

    /// What Apple last said about this person's subscription.
    private(set) var isEntitled: Bool

    /// Debug builds can switch Pro on and off by hand to look at both
    /// versions of the app. Always nil in a release build.
    private(set) var override: Bool?

    /// True when the plans on screen are samples, not Apple's. Debug builds
    /// only, when the real plans cannot be loaded.
    private(set) var isShowingSamples = false

    /// Whether this person has Pro.
    var isPro: Bool { override ?? isEntitled }

    @ObservationIgnored private var products: [String: Product] = [:]
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private let defaults: UserDefaults

    private static let cacheKey = "pro.isEntitled"
    private static let debugKey = "debugPro"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEntitled = defaults.bool(forKey: Self.cacheKey)
        #if DEBUG
        // Also settable for one launch: `-debugPro YES` on the command line
        if defaults.object(forKey: Self.debugKey) != nil {
            override = defaults.bool(forKey: Self.debugKey)
        }
        #endif
    }

    /// Starts listening for changes and asks Apple where things stand.
    /// Called once, when the app launches; the store then lives as long as
    /// the app does.
    func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await update in Transaction.updates {
                    if case .verified(let transaction) = update { await transaction.finish() }
                    await self?.refreshEntitlement()
                }
            }
        }
        await refreshEntitlement()
        await loadPlans()
    }

    /// Asks Apple again each time the app comes back to the front. A
    /// subscription that runs out while the app is away ends without a
    /// message, so nothing else would notice before the next launch.
    func appBecameActive() async {
        // Not started yet: `start` is about to ask anyway
        guard updates != nil else { return }
        await refreshEntitlement()
    }

    // MARK: Entitlement

    /// Asks Apple whether this person has an active Pro subscription. Works
    /// without a connection: the device keeps Apple's signed record.
    func refreshEntitlement() async {
        var entitled = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if Self.productIDs.contains(transaction.productID), transaction.revocationDate == nil {
                entitled = true
            }
        }
        apply(entitled: entitled)
    }

    /// Records what Apple said. Internal so the tests can stand in for it.
    func apply(entitled: Bool) {
        if isEntitled != entitled { isEntitled = entitled }
        defaults.set(entitled, forKey: Self.cacheKey)
    }

    // MARK: Plans

    /// Loads the plans and their prices from the App Store.
    func loadPlans() async {
        guard loadState != .loading else { return }
        guard plans.isEmpty || isShowingSamples else { return }
        loadState = .loading
        var loaded: [Plan] = []
        var found: [String: Product] = [:]
        if let fetched = try? await Product.products(for: Self.productIDs) {
            for id in Self.productIDs {
                guard let product = fetched.first(where: { $0.id == id }),
                      let plan = await Plan(product) else { continue }
                loaded.append(plan)
                found[id] = product
            }
        }
        products = found
        plans = loaded
        isShowingSamples = false
        loadState = loaded.isEmpty ? .unavailable : .ready
        #if DEBUG
        // Nothing to sell yet (the plans are not in App Store Connect, or
        // the app was not started with a StoreKit test file): show a sample
        // so the screen and the two versions of the app can still be tried
        if loaded.isEmpty {
            plans = Self.samplePlans
            isShowingSamples = true
            loadState = .ready
        }
        #endif
    }

    // MARK: Buying

    /// Buys a plan. `accountToken` is the signed-in person's MotionIQ id;
    /// Apple attaches it to the purchase, so the server can later tell
    /// whose subscription it is (needed for video form checks).
    func purchase(_ planID: String, accountToken: UUID?) async throws -> Outcome {
        #if DEBUG
        if isShowingSamples {
            setDebugOverride(true)
            return .purchased
        }
        #endif
        guard let product = products[planID] else { throw PurchaseError.planUnavailable }
        isPurchasing = true
        defer { isPurchasing = false }

        var options: Set<Product.PurchaseOption> = []
        if let accountToken { options.insert(.appAccountToken(accountToken)) }

        switch try await product.purchase(options: options) {
        case .success(let verification):
            guard case .verified(let transaction) = verification else { throw PurchaseError.unverified }
            await transaction.finish()
            await refreshEntitlement()
            // Apple's list of what this person has can trail the purchase by
            // a moment; the receipt just handed over is proof enough
            if !isEntitled, Self.isActive(transaction) { apply(entitled: true) }
            // Never report a purchase that left the person without Pro
            guard isEntitled else { throw PurchaseError.notActive }
            return .purchased
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    /// Whether a receipt is for Pro and still good: not refunded, and not
    /// past its end date.
    private static func isActive(_ transaction: Transaction) -> Bool {
        guard productIDs.contains(transaction.productID), transaction.revocationDate == nil else { return false }
        if let end = transaction.expirationDate { return end > Date() }
        return true
    }

    /// Brings back a subscription bought earlier, on this or another
    /// device. Apple asks for the account password, so this runs only when
    /// the person taps Restore Purchases.
    func restore() async throws {
        try await AppStore.sync()
        await refreshEntitlement()
    }

    // MARK: Debug builds

    #if DEBUG
    /// True while the app is only running to host its unit tests. Xcode
    /// starts the app with `XCTest…` settings in its environment then.
    static var isHostingTests: Bool {
        ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("XCTest") }
    }

    static let samplePlans = [
        Plan(id: productIDs[0], title: "Monthly", price: "$39.99", period: "month", monthlyPrice: nil, freeTrial: nil)
    ]

    /// Switches Pro on or off by hand, or back to what Apple says (nil).
    func setDebugOverride(_ value: Bool?) {
        override = value
        if let value {
            defaults.set(value, forKey: Self.debugKey)
        } else {
            defaults.removeObject(forKey: Self.debugKey)
        }
    }
    #endif
}

extension ProStore.Plan {

    /// Reads a plan from Apple's description of the subscription. Nil for a
    /// product that is not a subscription.
    init?(_ product: Product) async {
        guard let subscription = product.subscription else { return nil }
        let length = subscription.subscriptionPeriod
        id = product.id
        price = product.displayPrice
        title = Self.title(for: length)
        period = Self.name(for: length)

        // A plan longer than a month also says what it comes to per month
        let months: Int? = switch length.unit {
        case .year:  12 * length.value
        case .month: length.value
        default:     nil
        }
        if let months, months > 1 {
            monthlyPrice = (product.price / Decimal(months)).formatted(product.priceFormatStyle)
        } else {
            monthlyPrice = nil
        }

        if let offer = subscription.introductoryOffer, offer.paymentMode == .freeTrial,
           await subscription.isEligibleForIntroOffer {
            freeTrial = Self.name(for: offer.period, counted: true)
        } else {
            freeTrial = nil
        }
    }

    private static func title(for period: Product.SubscriptionPeriod) -> String {
        switch (period.unit, period.value) {
        case (.week, 1):  "Weekly"
        case (.month, 1): "Monthly"
        case (.month, 3): "Every 3 months"
        case (.month, 6): "Every 6 months"
        case (.year, 1):  "Yearly"
        default:          "Every \(name(for: period, counted: true))"
        }
    }

    /// "month", or "3 months". With `counted`, a single unit keeps its
    /// number: "1 month", "7 days".
    private static func name(for period: Product.SubscriptionPeriod, counted: Bool = false) -> String {
        let unit = switch period.unit {
        case .day:   "day"
        case .week:  "week"
        case .month: "month"
        case .year:  "year"
        @unknown default: "period"
        }
        if period.value == 1 { return counted ? "1 \(unit)" : unit }
        return "\(period.value) \(unit)s"
    }
}
