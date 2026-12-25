import Foundation
import NeYesemCore
import os
import UserNotifications

/// Schedules `EngagementNotificationPlanner` output as local notifications (identifiers start
/// with "engage."). Re-plans when the app goes to the background and clears pending ones when
/// it comes back, so nothing fires on a day the user already opened the app.
/// Never asks for permission on its own except from the settings toggle. Inert under `-uiTesting`.
@MainActor
final class EngagementNotifications {
    static let shared = EngagementNotifications(
        isEnabled: !ProcessInfo.processInfo.arguments.contains("-uiTesting")
    )
    /// User toggle. Unset = "on only if notification permission is already granted".
    static let settingKey = "settings.engagementNotifications"

    let isEnabled: Bool
    private let defaults: UserDefaults
    private let logger = Logger(subsystem: "com.neyesem.app", category: "EngagementNotifications")

    init(isEnabled: Bool, defaults: UserDefaults = .standard) {
        self.isEnabled = isEnabled
        self.defaults = defaults
    }

    private var center: UNUserNotificationCenter? {
        isEnabled ? UNUserNotificationCenter.current() : nil
    }

    // MARK: Preference

    func authorizationStatus() async -> UNAuthorizationStatus {
        guard let center else { return .notDetermined }
        return await center.notificationSettings().authorizationStatus
    }

    private static func isAllowed(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral: return true
        case .denied, .notDetermined: return false
        @unknown default: return false
        }
    }

    /// The stored toggle, or (never set) whether permission is already granted.
    func resolvedPreference() async -> Bool {
        guard isEnabled else { return false }
        if defaults.object(forKey: Self.settingKey) != nil {
            return defaults.bool(forKey: Self.settingKey)
        }
        return Self.isAllowed(await authorizationStatus())
    }

    /// Turning on asks for permission if never asked. Returns the effective value
    /// (false when permission is refused). Turning off removes pending engagement notifications.
    @discardableResult
    func setPreference(_ enabled: Bool) async -> Bool {
        guard let center else { return false }
        guard enabled else {
            defaults.set(false, forKey: Self.settingKey)
            await removePending()
            return false
        }
        var status = await authorizationStatus()
        if status == .notDetermined {
            do {
                _ = try await center.requestAuthorization(options: [.alert, .sound])
            } catch {
                logger.error("Notification authorization failed: \(String(describing: error), privacy: .private)")
            }
            status = await authorizationStatus()
        }
        let allowed = Self.isAllowed(status)
        defaults.set(allowed, forKey: Self.settingKey)
        return allowed
    }

    // MARK: App lifecycle

    /// The user is here: nothing should nag them today.
    func appBecameActive() async {
        await removePending()
    }

    /// Plans the next days assuming the user was last here now.
    /// - Parameters:
    ///   - cookableRecipeTitle: e.g. `store.cookableNow.first?.recipe.title`.
    ///   - dinnerReminderEnabled: the user's own dinner reminder (`ReminderScheduler`) already covers dinner.
    func appEnteredBackground(cookableRecipeTitle: String?, dinnerReminderEnabled: Bool) async {
        guard let center else { return }
        await removePending()
        guard await resolvedPreference(), Self.isAllowed(await authorizationStatus()) else { return }

        let now = Date()
        let plan = EngagementNotificationPlanner(calendar: .current).plan(
            now: now,
            lastOpenedAt: now,
            cookableRecipeTitle: cookableRecipeTitle,
            includeDinnerIdea: !dinnerReminderEnabled
        )
        for item in plan {
            do {
                try await center.add(Self.request(for: item))
            } catch {
                logger.error("Scheduling \(item.id, privacy: .private) failed: \(String(describing: error), privacy: .private)")
            }
        }
    }

    private func removePending() async {
        guard let center else { return }
        let ours = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(EngagementNotificationPlanner.identifierPrefix) }
        if !ours.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ours)
        }
    }

    private static func request(for item: EngagementNotification) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        content.sound = .default
        content.threadIdentifier = "engage"
        content.userInfo = ["kind": item.kind.rawValue]
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
    }
}
