import Foundation
import os
import UserNotifications

/// Roadmap #88: a gentle local reminder two days before a free trial turns into a paid
/// subscription. Only scheduled when notifications are already allowed (never asks for
/// permission itself) and only while the active entitlement is an introductory trial.
enum TrialEndReminder {
    static let identifier = "com.neyesem.premium.trialEnd"
    private static let log = Logger(subsystem: "com.neyesem.app", category: "TrialEndReminder")
    /// How long before the trial ends the reminder arrives.
    static let lead: TimeInterval = 2 * 24 * 60 * 60

    /// Replaces any earlier reminder; `trialEnd == nil` (no trial) just removes it.
    static func update(trialEnd: Date?, now: Date = Date()) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard let trialEnd else { return }
        let fireDate = trialEnd.addingTimeInterval(-lead)
        guard fireDate > now else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let content = UNMutableNotificationContent()
        content.title = String(appLocalized: "Premium denemen 2 gün sonra bitiyor")
        content.body = String(appLocalized: "Devam etmek istersen bir şey yapmana gerek yok. İstemezsen Ayarlar > Apple Hesabı > Abonelikler'den iptal edebilirsin.")
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        )
        do {
            try await center.add(request)
        } catch {
            log.error("Trial-end reminder not scheduled: \(error.localizedDescription, privacy: .private)")
        }
    }
}
