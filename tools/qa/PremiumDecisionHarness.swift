// Test-only stand-ins. No StoreKit calls or application target membership.
// The runner inserts the production methods below, including verification guards.
import Foundation

enum Signed<T> { case verified(T), unverified }
enum State { case subscribed, expired, revoked, inBillingRetryPeriod, inGracePeriod }
struct Renewal { var willAutoRenew = true; var gracePeriodExpirationDate: Date? }
struct Status {
    var state: State
    var transaction: Signed<Transaction>
    var renewalInfo: Signed<Renewal>
}
struct Offer { enum Mode { case freeTrial }; var paymentMode: Mode }
enum PremiumConfig { static let productIDs = ["annual", "monthly"] }
enum StoreKitError: Error { case userCancelled }
enum AppStore { static func sync() async throws {} }
enum TrialEndReminder { static func update(trialEnd: Date?) async {} }
extension String { init(appLocalized: String) { self = appLocalized } }

@MainActor final class Transaction {
    static var records: [Signed<Transaction>] = []
    static var currentEntitlements: AsyncStream<Signed<Transaction>> {
        let snapshot = records
        return AsyncStream { (stream: AsyncStream<Signed<Transaction>>.Continuation) in
            for item in snapshot { stream.yield(item) }
            stream.finish()
        }
    }
    let id: Int
    let productID: String
    var expirationDate: Date?
    var revocationDate: Date?
    var isUpgraded = false
    var offer: Offer?
    var state: State = .subscribed
    var renewal = Renewal()
    var signedRenewal = true
    var signedStatus = true
    var linked: Transaction?
    var onRead: (@MainActor () async -> Void)?
    var subscriptionStatus: Status? {
        get async {
            let snapshot = Status(state: state,
                                  transaction: signedStatus ? .verified(linked ?? self) : .unverified,
                                  renewalInfo: signedRenewal ? .verified(renewal) : .unverified)
            if let work = onRead { onRead = nil; await work() }
            return snapshot
        }
    }
    init(_ id: Int, _ product: String, _ end: Date) {
        self.id = id; productID = product; expirationDate = end
    }
    func finish() async {}
}

@MainActor final class Store {
    var entitlementRevision = 0
    var isEnabled = true, isPurchasing = false, isRestoring = false
    var activeProductID: String?
    var currentPeriodEnd: Date?
    var willAutoRenew: Bool?
    var isFreeTrial = false, inGracePeriod = false
    var grants = 0
    var isPremium = false { didSet { if isPremium && !oldValue { grants += 1 } } }
    var benefitsTask: Task<Void, Never>?
    var expirationTask: Task<Void, Never>?
    var scheduled: Date?
    var now = Date(timeIntervalSince1970: 2_000_000_000)
    func logUnverified(_ value: Signed<Transaction>) {}
    func scheduleRefresh(at date: Date?) { scheduled = date }
    func refreshTrialEligibility() async {}
    // INSERT_PRODUCTION

    func purchase(_ t: Transaction) async {
        let ok = await deliver(t)
        precondition(ok)
        await benefitsTask?.value
    }
}

@main struct PremiumDecisionTests {
    @MainActor static func main() async {
        var failed = [String]()
        var total = 0
        func check(_ name: String, _ value: Bool) {
            total += 1
            if !value { failed.append(name) }
            print(value ? "PASS" : "FAIL", name)
        }
        let s = Store()
        let origin = s.now
        let annual = Transaction(1, "annual", origin + 500)
        let monthly = Transaction(2, "monthly", origin + 50)
        Transaction.records = [.verified(annual)]
        await s.purchase(annual)
        check("verified-delivery", s.isPremium && s.activeProductID == "annual")
        let result = await s.restorePurchases()
        check("same-restore", result == "Premium aboneliğin geri yüklendi." && s.isPremium)
        annual.renewal.willAutoRenew = false
        await s.refreshEntitlements()
        check("cancel-retains-paid-period", s.isPremium && s.willAutoRenew == false)
        annual.state = .expired
        await s.refreshEntitlements()
        check("signed-expired-beats-stale-period", !s.isPremium)
        let priorGrants = s.grants
        _ = await s.restorePurchases()
        check("no-transient-expired-grant", !s.isPremium && s.grants == priorGrants)
        Transaction.records = [.verified(monthly), .verified(annual)]
        _ = await s.restorePurchases()
        check("expired-does-not-mask-monthly", s.activeProductID == "monthly")
        annual.state = .inBillingRetryPeriod
        await s.refreshEntitlements()
        check("retry-does-not-mask-monthly", s.activeProductID == "monthly")
        Transaction.records = [.verified(annual)]
        await s.refreshEntitlements()
        check("retry-alone", !s.isPremium)
        annual.state = .revoked
        await s.refreshEntitlements()
        check("revoked", !s.isPremium)
        annual.state = .subscribed
        s.now = origin + 500
        await s.refreshEntitlements()
        check("exact-deadline", !s.isPremium)
        annual.state = .inGracePeriod
        annual.renewal.gracePeriodExpirationDate = origin + 550
        await s.refreshEntitlements()
        check("verified-grace", s.isPremium && s.inGracePeriod && s.scheduled == origin + 550)
        annual.signedRenewal = false
        await s.refreshEntitlements()
        check("unsigned-grace", !s.isPremium)
        annual.signedRenewal = true
        annual.signedStatus = false
        await s.refreshEntitlements()
        check("unsigned-status-cannot-extend", !s.isPremium)
        annual.signedStatus = true
        annual.linked = monthly
        await s.refreshEntitlements()
        check("different-id-cannot-extend", !s.isPremium)
        annual.linked = nil
        s.now = origin + 550
        await s.refreshEntitlements()
        check("grace-deadline", !s.isPremium)
        s.now = origin
        annual.state = .subscribed
        annual.linked = Transaction(1, "annual", origin - 1)
        await s.refreshEntitlements()
        check("newer-signed-end", !s.isPremium)
        annual.linked = nil
        annual.onRead = { s.now = origin + 501 }
        await s.refreshEntitlements()
        check("clock-crossed-in-flight", !s.isPremium)
        s.now = origin
        Transaction.records = [.unverified, .verified(Transaction(9, "other", origin + 900))]
        await s.refreshEntitlements()
        check("unverified-and-unknown", !s.isPremium)
        annual.isUpgraded = true
        Transaction.records = [.verified(annual)]
        await s.refreshEntitlements()
        check("upgraded", !s.isPremium)
        annual.isUpgraded = false
        annual.onRead = {
            Transaction.records = []
            await s.refreshEntitlements()
        }
        _ = await s.restorePurchases()
        check("late-restore-after-expiry", !s.isPremium && s.activeProductID == nil)
        Transaction.records = [.verified(annual)]
        annual.onRead = { await s.purchase(monthly) }
        await s.refreshEntitlements()
        check("late-refresh-after-new-purchase", s.activeProductID == "monthly")
        Transaction.records = []
        await s.refreshEntitlements()
        check("empty-store", !s.isPremium)
        print("Decision cases: \(total), failures: \(failed.count)")
        if CommandLine.arguments.contains("--baseline") {
            precondition(failed.contains("expired-does-not-mask-monthly"))
        } else {
            precondition(failed.isEmpty)
        }
    }
}
