import Foundation
import NeYesemCore
import Observation
import os

/// `AIUsageGate` backed by a monthly `UsageQuota` in UserDefaults.
///
/// This is a soft, per-device gate (reinstalling or changing the device date resets it).
/// The hard protection for the Gemini quota is App Check + Firebase per-user rate limits;
/// server-side quota enforcement needs Cloud Functions (Blaze plan).
@MainActor
@Observable
final class UsageTracker: AIUsageGate {
    static let storageKey = "com.neyesem.premium.usageQuota.v1"
    private static let uiTestingSuiteName = "com.neyesem.premium.uitesting"

    private(set) var quota: UsageQuota

    @ObservationIgnored private let subscriptions: SubscriptionStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored let limits: UsageLimits
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let logger = Logger(subsystem: "com.neyesem.app", category: "Usage")

    init(
        subscriptions: SubscriptionStore,
        defaults: UserDefaults = .standard,
        limits: UsageLimits = .standard,
        calendar: Calendar = UsageQuota.calendar(timeZone: .autoupdatingCurrent),
        now: @escaping () -> Date = { Date() }
    ) {
        self.subscriptions = subscriptions
        self.defaults = defaults
        self.limits = limits
        self.calendar = calendar
        self.now = now
        self.quota = Self.load(from: defaults)
    }

    /// Fresh, isolated storage for `-uiTesting` runs so every run starts with the full free allowance.
    static func makeForUITesting(subscriptions: SubscriptionStore) -> UsageTracker {
        let defaults = UserDefaults(suiteName: uiTestingSuiteName) ?? .standard
        defaults.removePersistentDomain(forName: uiTestingSuiteName)
        return UsageTracker(subscriptions: subscriptions, defaults: defaults)
    }

    var tier: UsageTier { subscriptions.isPremium ? .premium : .free }

    // MARK: AIUsageGate

    func canUse(_ feature: AIFeature) -> Bool {
        quota.canUse(feature, tier: tier, limits: limits, at: now(), calendar: calendar)
    }

    func recordUse(_ feature: AIFeature) {
        quota = quota.recording(feature, at: now(), calendar: calendar)
        persist()
    }

    /// `nil` for premium: the fair-use cap is not shown as a countdown.
    func remainingUses(_ feature: AIFeature) -> Int? {
        guard tier == .free else { return nil }
        return quota.remaining(feature, tier: .free, limits: limits, at: now(), calendar: calendar)
    }

    // MARK: Persistence

    private func persist() {
        do {
            defaults.set(try JSONEncoder().encode(quota), forKey: Self.storageKey)
        } catch {
            logger.error("Saving usage quota failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func load(from defaults: UserDefaults) -> UsageQuota {
        guard let data = defaults.data(forKey: storageKey) else { return UsageQuota() }
        do {
            return try JSONDecoder().decode(UsageQuota.self, from: data)
        } catch {
            Logger(subsystem: "com.neyesem.app", category: "Usage")
                .error("Stored usage quota unreadable, starting fresh: \(error.localizedDescription, privacy: .public)")
            return UsageQuota()
        }
    }
}
