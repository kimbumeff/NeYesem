import AudioToolbox
import Foundation
import Observation
import os
import UserNotifications

/// One step's countdown in cooking mode.
struct CookingTimer: Identifiable, Equatable {
    /// Index of the recipe step the timer belongs to.
    let id: Int
    let total: Int
    /// Wall-clock end while running, so time spent in the background still counts.
    let endDate: Date?
    /// Seconds left while paused.
    let pausedRemaining: Int
    let isFinished: Bool

    var isRunning: Bool { endDate != nil && !isFinished }

    /// "Adım 3"
    var title: String { String(appLocalized: "Adım \(id + 1)") }

    func remaining(at now: Date) -> Int {
        if isFinished { return 0 }
        guard let endDate else { return pausedRemaining }
        return max(0, Int(endDate.timeIntervalSince(now).rounded(.up)))
    }
}

/// Several step timers that run at the same time while cooking. A local notification is
/// scheduled for every running timer so it still rings when the app is in the background
/// (iOS does not show it while the app is open; the in-app sound and haptic cover that).
/// Notification permission is asked only when the first timer starts.
@MainActor
@Observable
final class CookingTimers {
    static let identifierPrefix = "neyesem.cooking.timer."
    static let tickInterval: Duration = .milliseconds(250)

    /// In start order. Finished timers stay until reset so the user sees "Süre doldu".
    private(set) var timers: [CookingTimer] = []
    /// Refreshed by the ticker while a timer runs; views read remaining time against it.
    private(set) var now = Date()
    /// Bumped whenever a timer finishes (drives haptics).
    private(set) var finishedCount = 0

    /// False in UI tests: UNUserNotificationCenter is never touched (no permission prompt).
    let notificationsEnabled: Bool
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var askedForPermission = false
    private let logger = Logger(subsystem: "com.neyesem.app", category: "CookingTimers")

    init(notificationsEnabled: Bool = !ProcessInfo.processInfo.arguments.contains("-uiTesting")) {
        self.notificationsEnabled = notificationsEnabled
    }

    private var center: UNUserNotificationCenter? {
        notificationsEnabled ? UNUserNotificationCenter.current() : nil
    }

    var hasRunning: Bool { timers.contains(where: \.isRunning) }

    func timer(for step: Int) -> CookingTimer? {
        timers.first { $0.id == step }
    }

    /// Seconds left for a step, or its full time when it has no timer yet.
    func remaining(for step: Int, total: Int) -> Int {
        timer(for: step)?.remaining(at: now) ?? total
    }

    // MARK: Controls

    /// Starts the step's timer, or resumes it from where it was paused.
    func start(step: Int, total: Int, recipeTitle: String) {
        guard total > 0 else { return }
        let existing = timer(for: step)
        let seconds = existing.map { $0.isFinished ? total : $0.remaining(at: Date()) } ?? total
        guard seconds > 0 else { return }
        let started = CookingTimer(
            id: step,
            total: total,
            endDate: Date().addingTimeInterval(TimeInterval(seconds)),
            pausedRemaining: seconds,
            isFinished: false
        )
        replace(started)
        now = Date()
        startTicking()
        Task { await scheduleNotification(for: started, recipeTitle: recipeTitle) }
    }

    func pause(step: Int) {
        guard let current = timer(for: step), current.isRunning else { return }
        replace(CookingTimer(
            id: step,
            total: current.total,
            endDate: nil,
            pausedRemaining: current.remaining(at: Date()),
            isFinished: false
        ))
        cancelNotification(step: step)
    }

    /// "+1 dk": one more minute on a running or paused timer (its total grows with it).
    func addMinute(step: Int, recipeTitle: String) {
        guard let current = timer(for: step), !current.isFinished else { return }
        let extra = Self.extraMinute
        guard let endDate = current.endDate else {
            replace(CookingTimer(
                id: step,
                total: current.total + extra,
                endDate: nil,
                pausedRemaining: current.pausedRemaining + extra,
                isFinished: false
            ))
            return
        }
        let updated = CookingTimer(
            id: step,
            total: current.total + extra,
            endDate: endDate.addingTimeInterval(TimeInterval(extra)),
            pausedRemaining: current.pausedRemaining + extra,
            isFinished: false
        )
        replace(updated)
        now = Date()
        cancelNotification(step: step)
        Task { await scheduleNotification(for: updated, recipeTitle: recipeTitle) }
    }

    /// Seconds added by "+1 dk".
    static let extraMinute = 60

    /// Back to the full time, not running.
    func reset(step: Int) {
        timers = timers.filter { $0.id != step }
        cancelNotification(step: step)
    }

    /// Leaving cooking mode: every timer and its notification goes away.
    func stopAll() {
        ticker?.cancel()
        ticker = nil
        let steps = timers.map(\.id)
        timers = []
        center?.removePendingNotificationRequests(withIdentifiers: steps.map(Self.identifier))
    }

    // MARK: Ticking

    private func startTicking() {
        guard ticker == nil else { return }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                guard self.tick() else {
                    self.ticker = nil
                    return
                }
                try? await Task.sleep(for: CookingTimers.tickInterval)
            }
        }
    }

    /// Updates the clock and finishes timers that ran out. Returns whether to keep ticking.
    private func tick() -> Bool {
        let current = Date()
        now = current
        let ranOut = timers.filter { $0.isRunning && $0.remaining(at: current) == 0 }
        for timer in ranOut {
            replace(CookingTimer(id: timer.id, total: timer.total, endDate: nil, pausedRemaining: 0, isFinished: true))
        }
        if !ranOut.isEmpty {
            finishedCount += 1
            AudioServicesPlaySystemSound(SystemSoundID(1005))
        }
        return hasRunning
    }

    private func replace(_ timer: CookingTimer) {
        if timers.contains(where: { $0.id == timer.id }) {
            timers = timers.map { $0.id == timer.id ? timer : $0 }
        } else {
            timers = timers + [timer]
        }
    }

    // MARK: Notifications

    private static func identifier(_ step: Int) -> String { identifierPrefix + String(step) }

    private func scheduleNotification(for timer: CookingTimer, recipeTitle: String) async {
        guard let center, let endDate = timer.endDate else { return }
        guard await ensurePermission(center) else { return }
        // The timer may have been paused or reset while the permission prompt was up.
        guard let current = self.timer(for: timer.id), current.endDate == endDate, current.isRunning else { return }
        let interval = endDate.timeIntervalSinceNow
        guard interval >= 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = String(appLocalized: "Süre doldu")
        content.body = String(appLocalized: "\(recipeTitle): \(timer.title) için zamanlayıcı bitti.")
        content.sound = .default
        content.threadIdentifier = "cooking"
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: Self.identifier(timer.id), content: content, trigger: trigger)
        do {
            try await center.add(request)
        } catch {
            logger.error("Timer notification failed: \(String(describing: error), privacy: .private)")
        }
    }

    /// Asks once per cooking session, and only if the user never answered.
    private func ensurePermission(_ center: UNUserNotificationCenter) async -> Bool {
        let status = await center.notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            guard !askedForPermission else { return false }
            askedForPermission = true
            do {
                return try await center.requestAuthorization(options: [.alert, .sound])
            } catch {
                logger.error("Notification authorization failed: \(String(describing: error), privacy: .private)")
                return false
            }
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    private func cancelNotification(step: Int) {
        center?.removePendingNotificationRequests(withIdentifiers: [Self.identifier(step)])
    }
}
