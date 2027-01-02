import Foundation
import CryptoKit
import NeYesemCore
import Observation
import os

/// `AIUsageGate` backed by a monthly `UsageQuota` in UserDefaults, plus — for signed-in users —
/// a server counter enforced by Firestore rules (`UsageCloudCounter`), so reinstalling the app
/// does not reset the allowance.
///
/// The local quota answers instantly (`canUse`, `remainingUses`); `reserve` asks the server right
/// before an AI call and falls back to the local answer when offline or slower than ~3 s.
/// The hard protection for the Gemini quota is still App Check + Firebase AI Logic per-user rate
/// limits: a modified client could skip the reservation.
@MainActor
@Observable
final class UsageTracker: AIUsageGate {
    static let storageKey = "com.neyesem.premium.usageQuota.v1"
    private static let uiTestingSuiteName = "com.neyesem.premium.uitesting"

    private(set) var quota: UsageQuota
    private var quotaKey = UsageTracker.storageKey + ".guest"

    private static func key(for uid: String?) -> String {
        guard let uid, !uid.isEmpty else { return storageKey + ".guest" }
        let digest = SHA256.hash(data: Data(uid.utf8)).map { String(format: "%02x", $0) }.joined()
        return storageKey + "." + digest
    }

    // Legacy quota had no owner. Never give it to the next signed-in account.
    func selectAccount(_ uid: String?) {
        let next = Self.key(for: uid)
        guard next != quotaKey else { return }
        quotaKey = next
        quota = Self.load(from: defaults, key: next)
    }

    func forgetAccount(_ uid: String) {
        guard !uid.isEmpty else { return }
        let key = Self.key(for: uid)
        defaults.removeObject(forKey: key)
        if quotaKey == key { quota = UsageQuota() }
    }

    @ObservationIgnored private let subscriptions: SubscriptionStore
    @ObservationIgnored private let defaults: UserDefaults
    /// Read on every check, so Remote Config lowering applies as soon as it is fetched.
    @ObservationIgnored private let limitsProvider: @MainActor () -> UsageLimits
    var limits: UsageLimits { limitsProvider() }
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let logger = Logger(subsystem: "com.neyesem.app", category: "Usage")
    /// `nil` under UI tests or without Firebase: local quota only.
    @ObservationIgnored private let cloud: UsageCloudCounter?

    init(
        subscriptions: SubscriptionStore,
        defaults: UserDefaults = .standard,
        limits: @escaping @MainActor () -> UsageLimits = { .funded },
        calendar: Calendar = UsageQuota.calendar(timeZone: .autoupdatingCurrent),
        now: @escaping () -> Date = { Date() },
        usesCloud: Bool = true
    ) {
        self.subscriptions = subscriptions
        self.defaults = defaults
        self.limitsProvider = limits
        self.calendar = calendar
        self.now = now
        self.quota = Self.load(from: defaults, key: Self.key(for: nil))
        self.cloud = usesCloud ? UsageCloudCounter.makeIfAvailable() : nil
    }

    /// Fresh, isolated storage for `-uiTesting` runs so every run starts with the full free allowance.
    static func makeForUITesting(subscriptions: SubscriptionStore) -> UsageTracker {
        let defaults = UserDefaults(suiteName: uiTestingSuiteName) ?? .standard
        defaults.removePersistentDomain(forName: uiTestingSuiteName)
        let tracker = UsageTracker(subscriptions: subscriptions, defaults: defaults, usesCloud: false)
        #if DEBUG && targetEnvironment(simulator)
        tracker.mockCloudPlan = ProcessInfo.processInfo.arguments.contains("-mockCloudPlan")
        #endif
        return tracker
    }

    #if DEBUG && targetEnvironment(simulator)
    private var mockCloudPlan = false
    #endif
    var hasPremium: Bool {
        #if DEBUG && targetEnvironment(simulator)
        if mockCloudPlan { return true }
        #endif
        return subscriptions.isPremium
    }
    var tier: UsageTier { hasPremium ? .premium : .free }

    // MARK: AIUsageGate

    func canUse(_ feature: AIFeature) -> Bool {
        hasPremium && quota.canUse(feature, tier: tier, limits: limits, at: now(), calendar: calendar)
    }

    func recordUse(_ feature: AIFeature) {
        guard hasPremium else { return }
        quota = quota.recording(feature, at: now(), calendar: calendar)
        persist()
    }

    /// `nil` for premium: the fair-use cap is not shown as a countdown.
    func remainingUses(_ feature: AIFeature) -> Int? {
        guard tier == .free else { return nil }
        return quota.remaining(feature, tier: .free, limits: limits, at: now(), calendar: calendar)
    }

    // MARK: Server counter

    /// Call right before an AI request, after `canUse`. Signed-in users reserve the use on the
    /// server (counted even if the request then fails); `false` means the monthly limit is reached.
    /// Offline, signed out or slow (> ~3 s): the local quota decides.
    func reserve(_ feature: AIFeature) async -> Bool {
        guard canUse(feature) else { return false }
        guard let cloud, cloud.isSignedIn else { return true }
        let currentTier = tier
        let limit = limits.limit(for: feature, tier: currentTier)
        do {
            switch try await cloud.reserve(feature, limit: limit, premium: premiumClaim(for: currentTier)) {
            case let .reserved(used):
                // `recordUse` adds this use locally once the request succeeds.
                adoptServerCount(used - 1, for: feature)
                return true
            case let .limitReached(used):
                adoptServerCount(used ?? limit, for: feature)
                logger.info("Server quota reached for \(feature.rawValue, privacy: .public)")
                return false
            }
        } catch {
            logger.info("Server quota unavailable for \(feature.rawValue, privacy: .public); using the local quota")
            return true
        }
    }

    private func premiumClaim(for tier: UsageTier) -> UsageCloudCounter.PremiumClaim? {
        guard tier == .premium else { return nil }
        let fallbackEnd = now().addingTimeInterval(Self.premiumClaimFallback)
        return UsageCloudCounter.PremiumClaim(
            until: subscriptions.currentPeriodEnd ?? fallbackEnd,
            productID: subscriptions.activeProductID
        )
    }

    /// Premium without a known period end (e.g. offline entitlement check) claims this long.
    private static let premiumClaimFallback: TimeInterval = 30 * 24 * 60 * 60

    /// Raises the local count to the server's (e.g. after a reinstall) so the UI shows what is left.
    private func adoptServerCount(_ serverUsed: Int, for feature: AIFeature) {
        let date = now()
        guard serverUsed > quota.used(feature, at: date, calendar: calendar) else { return }
        var counts: [AIFeature: Int] = [:]
        for other in AIFeature.allCases {
            counts[other] = quota.used(other, at: date, calendar: calendar)
        }
        counts[feature] = serverUsed
        quota = UsageQuota(period: UsagePeriod(containing: date, calendar: calendar), counts: counts)
        persist()
    }

    // MARK: Persistence

    private func persist() {
        do {
            defaults.set(try JSONEncoder().encode(quota), forKey: quotaKey)
        } catch {
            logger.error("Saving usage quota failed: \(error.localizedDescription, privacy: .private)")
        }
    }

    private static func load(from defaults: UserDefaults, key: String) -> UsageQuota {
        guard let data = defaults.data(forKey: key) else { return UsageQuota() }
        do {
            return try JSONDecoder().decode(UsageQuota.self, from: data)
        } catch {
            Logger(subsystem: "com.neyesem.app", category: "Usage")
                .error("Stored usage quota unreadable, starting fresh: \(error.localizedDescription, privacy: .private)")
            return UsageQuota()
        }
    }
}
