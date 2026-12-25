import Foundation
import NeYesemCore
import Observation
import os
import UIKit
import UserNotifications

/// Notification permission as the reminder UI needs it.
enum ReminderPermission: Equatable {
    /// Not checked yet, or the scheduler is disabled (UI tests).
    case unknown
    case notDetermined
    case allowed
    /// The user said no (or revoked it): only Settings can turn it back on.
    case denied
}

/// Turns `ReminderPlanner` output into local notifications. Never asks for permission on its own:
/// only when the user enables a reminder. Only touches requests with our identifier prefix.
@MainActor
@Observable
final class ReminderScheduler {
    private(set) var settings: ReminderSettings
    /// "Son kullanma hatırlatmaları": 09:00 the day before pantry items expire. Off by default.
    private(set) var expiryRemindersEnabled: Bool
    private(set) var permission: ReminderPermission = .unknown
    /// False in UI tests: UNUserNotificationCenter is never touched and nothing is persisted.
    let isEnabled: Bool

    static let settingsKey = "reminders.settings.v1"
    static let expiryEnabledKey = "reminders.expiry.enabled.v1"
    static let fingerprintKey = "neyesemFingerprint"
    static let debounce: Duration = .seconds(1)

    /// Where the "Ayarlar'dan izin ver" button goes.
    static var settingsURL: URL? { URL(string: UIApplication.openSettingsURLString) }

    private struct Inputs {
        let inventory: [InventoryItem]
        let shopping: [ShoppingItem]
        let cookableNow: [RecipeMatch]
    }

    private let defaults: UserDefaults
    private let now: () -> Date
    private let logger = Logger(subsystem: "com.neyesem.app", category: "ReminderScheduler")
    @ObservationIgnored private var inputs: Inputs?
    @ObservationIgnored private var pendingWork: Task<Void, Never>?

    init(isEnabled: Bool, defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.isEnabled = isEnabled
        self.defaults = defaults
        self.now = now
        self.settings = isEnabled ? Self.loadSettings(from: defaults) : .default
        self.expiryRemindersEnabled = isEnabled ? defaults.bool(forKey: Self.expiryEnabledKey) : false
    }

    /// Production scheduler, or an inert one under `-uiTesting`.
    static func makeDefault() -> ReminderScheduler {
        ReminderScheduler(isEnabled: !ProcessInfo.processInfo.arguments.contains("-uiTesting"))
    }

    private var center: UNUserNotificationCenter? {
        isEnabled ? UNUserNotificationCenter.current() : nil
    }

    // MARK: Inputs from the app

    /// Call whenever inventory, shopping or cookable recipes change (and once at launch).
    /// Work is debounced, so calling it often is cheap.
    func refresh(inventory: [InventoryItem], shopping: [ShoppingItem], cookableNow: [RecipeMatch]) {
        inputs = Inputs(inventory: inventory, shopping: shopping, cookableNow: cookableNow)
        scheduleApply()
    }

    /// Call when the app becomes active: permission may have changed in Settings and the
    /// "Bunları bitirelim" days roll forward with time.
    func appBecameActive() async {
        await refreshAuthorizationStatus()
        scheduleApply()
    }

    // MARK: Permission

    func refreshAuthorizationStatus() async {
        guard let center else { return }
        let status = await center.notificationSettings().authorizationStatus
        permission = Self.permission(for: status)
    }

    /// Shows the system prompt if the user has never answered. Returns whether reminders can be delivered.
    @discardableResult
    func requestAuthorization() async -> Bool {
        guard let center else { return false }
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            logger.error("Notification authorization failed: \(String(describing: error), privacy: .private)")
        }
        await refreshAuthorizationStatus()
        return permission == .allowed
    }

    static func permission(for status: UNAuthorizationStatus) -> ReminderPermission {
        switch status {
        case .authorized, .provisional, .ephemeral: return .allowed
        case .denied: return .denied
        case .notDetermined: return .notDetermined
        @unknown default: return .denied
        }
    }

    // MARK: Settings

    /// Turning a reminder on asks for permission first; if it is refused the toggle goes back off
    /// and `permission == .denied` lets the UI point to Settings.
    func setEnabled(_ kind: ReminderKind, _ enabled: Bool) async {
        update(settings.enabling(kind, enabled))
        guard enabled, isEnabled else { return }
        await refreshAuthorizationStatus()
        if permission == .notDetermined {
            await requestAuthorization()
        }
        if permission != .allowed {
            update(settings.enabling(kind, false))
        }
    }

    /// Same permission flow as `setEnabled`: asks on first use, falls back to off when refused.
    func setExpiryRemindersEnabled(_ enabled: Bool) async {
        updateExpiry(enabled)
        guard enabled, isEnabled else { return }
        await refreshAuthorizationStatus()
        if permission == .notDetermined {
            await requestAuthorization()
        }
        if permission != .allowed {
            updateExpiry(false)
        }
    }

    private func updateExpiry(_ enabled: Bool) {
        guard enabled != expiryRemindersEnabled else { return }
        expiryRemindersEnabled = enabled
        guard isEnabled else { return }
        defaults.set(enabled, forKey: Self.expiryEnabledKey)
        scheduleApply()
    }

    func setTime(_ time: ReminderTime, for kind: ReminderKind) {
        guard settings.time(for: kind) != time else { return }
        update(settings.withTime(time, for: kind))
    }

    func setShoppingWeekday(_ weekday: Int) {
        guard settings.shoppingWeekday != weekday else { return }
        update(settings.withShoppingWeekday(weekday))
    }

    private func update(_ newSettings: ReminderSettings) {
        guard newSettings != settings else { return }
        settings = newSettings
        guard isEnabled else { return }
        persist(newSettings)
        scheduleApply()
    }

    private func persist(_ value: ReminderSettings) {
        do {
            defaults.set(try JSONEncoder().encode(value), forKey: Self.settingsKey)
        } catch {
            logger.error("Reminder settings save failed: \(String(describing: error), privacy: .private)")
        }
    }

    private static func loadSettings(from defaults: UserDefaults) -> ReminderSettings {
        guard let data = defaults.data(forKey: settingsKey) else { return .default }
        do {
            return try JSONDecoder().decode(ReminderSettings.self, from: data)
        } catch {
            Logger(subsystem: "com.neyesem.app", category: "ReminderScheduler")
                .error("Reminder settings unreadable, using defaults: \(String(describing: error), privacy: .private)")
            return .default
        }
    }

    // MARK: Scheduling

    private func scheduleApply() {
        guard isEnabled else { return }
        pendingWork?.cancel()
        pendingWork = Task { [weak self] in
            try? await Task.sleep(for: ReminderScheduler.debounce)
            guard !Task.isCancelled else { return }
            await self?.apply()
        }
    }

    /// Makes pending requests (ours only) match the current plan: removes what is no longer
    /// relevant, adds or replaces what changed, leaves identical requests alone.
    private func apply() async {
        guard let center else { return }
        await refreshAuthorizationStatus()
        let pending = await center.pendingNotificationRequests()
            .filter { $0.identifier.hasPrefix(ReminderPlanner.identifierPrefix) }

        guard let inputs else {
            // No kitchen data yet: only drop reminders the user has switched off.
            let disabledPrefixes = ReminderKind.allCases
                .filter { !settings.isEnabled($0) }
                .map { ReminderPlanner.identifierPrefix + $0.rawValue }
                + (expiryRemindersEnabled ? [] : [ExpiryReminderPlanner.identifierStem])
            let stale = pending.map(\.identifier).filter { id in disabledPrefixes.contains { id.hasPrefix($0) } }
            if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: stale) }
            return
        }

        let currentTime = now()
        let routine = permission == .allowed
            ? ReminderPlanner(calendar: .current, perishableCategories: KitchenStore.perishableCategories).plan(
                settings: settings,
                inventory: inputs.inventory,
                shopping: inputs.shopping,
                cookableNow: inputs.cookableNow,
                now: currentTime
            )
            : []
        // Expiry reminders share the prefix, so the diff below also removes stale ones.
        let expiry = permission == .allowed && expiryRemindersEnabled
            ? ExpiryReminderPlanner(calendar: .current).plan(inventory: inputs.inventory, now: currentTime)
            : []
        let planned = routine + expiry
        let fingerprints = Dictionary(
            pending.map { ($0.identifier, $0.content.userInfo[Self.fingerprintKey] as? String ?? "") },
            uniquingKeysWith: { first, _ in first }
        )
        let diff = ReminderDiff(planned: planned, pendingFingerprints: fingerprints)
        guard !diff.isEmpty else { return }

        if !diff.toRemove.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: diff.toRemove)
        }
        for reminder in diff.toSchedule {
            do {
                try await center.add(Self.request(for: reminder))
            } catch {
                logger.error("Scheduling \(reminder.id, privacy: .private) failed: \(String(describing: error), privacy: .private)")
            }
        }
    }

    private static func request(for reminder: PlannedReminder) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        content.threadIdentifier = reminder.kind.rawValue
        content.userInfo = [fingerprintKey: reminder.fingerprint, "kind": reminder.kind.rawValue]
        let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.trigger, repeats: reminder.repeats)
        return UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
    }
}
