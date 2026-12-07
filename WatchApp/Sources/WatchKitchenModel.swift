import Foundation
import Observation
import os
import UserNotifications
import WatchConnectivity
import WatchKit

/// Pending shopping items of one supermarket aisle.
struct WatchAisleGroup: Identifiable {
    let id: Int
    let title: String
    let items: [WatchShoppingItem]
}

/// Everything the watch shows: the phone's shopping list and timers, plus quick watch timers.
/// Check-offs are optimistic: the row flips at once and the request is sent to the phone; the
/// override is dropped when a snapshot confirms it (or after `pendingLifetime`).
@MainActor
@Observable
final class WatchKitchenModel {
    static let quickMinutes = [5, 10, 15, 20]
    private static let cacheKey = "neyesem.watch.lastSnapshot"
    private static let pendingLifetime: TimeInterval = 120
    private static let tickInterval: Duration = .seconds(1)
    /// A timer that ran out longer ago than this (app was in the background) gets no late buzz.
    private static let lateHapticLimit: TimeInterval = 10

    private(set) var items: [WatchShoppingItem] = []
    private(set) var phoneTimers: [WatchTimerInfo] = []
    private(set) var quickTimers: [WatchTimerInfo] = []
    /// When the phone built the snapshot on screen; nil before the first sync.
    private(set) var lastSync: Date?
    private(set) var isPhoneReachable = false
    /// Refreshed every second while a timer runs; views read remaining time against it.
    private(set) var now = Date()
    /// Check-offs not yet confirmed by the phone, keyed by item id.
    private(set) var pendingChecks: [UUID: WatchCheckRequest] = [:]

    @ObservationIgnored private var relay: WatchSessionRelay?
    @ObservationIgnored private var isActivated = false
    /// Requests made before the session finished activating.
    @ObservationIgnored private var unsent: [WatchCheckRequest] = []
    /// Phone timers already buzzed for ("id@endDate"), so each run buzzes once.
    @ObservationIgnored private var announcedPhoneTimers: Set<String> = []
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var askedNotificationPermission = false
    private let defaults: UserDefaults
    private let logger = Logger(subsystem: "com.neyesem.app.watchkitapp", category: "WatchKitchenModel")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: Lifecycle

    func start() {
        guard relay == nil else { return }
        loadCache()
        guard WCSession.isSupported() else { return }
        let relay = WatchSessionRelay(
            onSnapshot: { [weak self] snapshot in
                guard let self else { return }
                Task { @MainActor in self.apply(snapshot) }
            },
            onState: { [weak self] state in
                guard let self else { return }
                Task { @MainActor in self.sessionStateChanged(state) }
            }
        )
        self.relay = relay
        relay.activate()
    }

    /// Back from the background: catch up the clock (and buzz for timers that just ended).
    func becameActive() {
        now = Date()
        refreshTicker()
    }

    // MARK: Shopping

    func isChecked(_ item: WatchShoppingItem) -> Bool {
        pendingChecks[item.id]?.isChecked ?? item.isChecked
    }

    /// Items still to buy, grouped by aisle in walking order (items keep the phone's order).
    var pendingGroups: [WatchAisleGroup] {
        let pending = items.filter { !isChecked($0) }
        let ranks = Set(pending.map(\.aisleRank)).sorted()
        return ranks.map { rank in
            let group = pending.filter { $0.aisleRank == rank }
            return WatchAisleGroup(id: rank, title: group.first?.aisleTitle ?? "Diğer", items: group)
        }
    }

    var checkedItems: [WatchShoppingItem] {
        items.filter { isChecked($0) }
    }

    var hasUnconfirmedChecks: Bool { !pendingChecks.isEmpty }

    func toggle(_ item: WatchShoppingItem) {
        let request = WatchCheckRequest(itemID: item.id, isChecked: !isChecked(item), requestedAt: Date())
        pendingChecks = pendingChecks.merging([item.id: request]) { _, new in new }
        WKInterfaceDevice.current().play(request.isChecked ? .success : .click)
        deliver(request)
    }

    private func deliver(_ request: WatchCheckRequest) {
        guard let relay, isActivated else {
            unsent = unsent + [request]
            return
        }
        relay.send(request)
    }

    // MARK: Timers

    var hasRunningTimers: Bool {
        phoneTimers.contains(where: \.isRunning) || quickTimers.contains(where: \.isRunning)
    }

    func startQuickTimer(minutes: Int) {
        let seconds = minutes * 60
        guard seconds > 0 else { return }
        let timer = WatchTimerInfo(
            id: "quick-" + UUID().uuidString,
            title: "\(minutes) dk zamanlayıcı",
            total: seconds,
            endDate: Date().addingTimeInterval(TimeInterval(seconds)),
            pausedRemaining: seconds,
            isFinished: false
        )
        quickTimers = quickTimers + [timer]
        now = Date()
        WKInterfaceDevice.current().play(.start)
        refreshTicker()
        Task { await scheduleNotification(for: timer) }
    }

    func removeQuickTimer(_ timer: WatchTimerInfo) {
        quickTimers = quickTimers.filter { $0.id != timer.id }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [timer.id])
    }

    // MARK: Sync

    private func sessionStateChanged(_ state: WatchSessionRelay.State) {
        isActivated = state.isActivated
        isPhoneReachable = state.isReachable
        guard isActivated, let relay, !unsent.isEmpty else { return }
        let queued = unsent
        unsent = []
        queued.forEach { relay.send($0) }
    }

    private func apply(_ snapshot: WatchSnapshot) {
        // Cached or replayed contexts can be older than what is on screen.
        if let lastSync, snapshot.sentAt < lastSync { return }
        show(snapshot)
        saveCache(snapshot)
    }

    private func show(_ snapshot: WatchSnapshot) {
        items = snapshot.shopping
        phoneTimers = snapshot.timers
        lastSync = snapshot.sentAt
        reconcilePendingChecks()
        now = Date()
        refreshTicker()
    }

    /// Drops overrides the phone has confirmed, items that are gone, and stale requests.
    private func reconcilePendingChecks() {
        let cutoff = Date().addingTimeInterval(-Self.pendingLifetime)
        pendingChecks = pendingChecks.filter { entry in
            guard entry.value.requestedAt > cutoff,
                  let item = items.first(where: { $0.id == entry.key }) else { return false }
            return item.isChecked != entry.value.isChecked
        }
    }

    private func loadCache() {
        guard let data = defaults.data(forKey: Self.cacheKey),
              let snapshot = WatchMessageCodec.decodeSnapshot(data) else { return }
        show(snapshot)
    }

    private func saveCache(_ snapshot: WatchSnapshot) {
        guard let data = WatchMessageCodec.encode(snapshot) else {
            logger.error("Watch snapshot cache could not be encoded")
            return
        }
        defaults.set(data, forKey: Self.cacheKey)
    }

    // MARK: Ticking

    private func refreshTicker() {
        guard ticker == nil, hasRunningTimers else { return }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                guard self.tick() else {
                    self.ticker = nil
                    return
                }
                try? await Task.sleep(for: WatchKitchenModel.tickInterval)
            }
        }
    }

    /// Updates the clock, finishes quick timers that ran out and buzzes once per finished timer.
    /// Returns whether to keep ticking.
    private func tick() -> Bool {
        let current = Date()
        now = current

        let endedQuick = quickTimers.filter { $0.isRunning && $0.remaining(at: current) == 0 }
        let endedQuickIDs = Set(endedQuick.map(\.id))
        if !endedQuickIDs.isEmpty {
            quickTimers = quickTimers.map { endedQuickIDs.contains($0.id) ? $0.finished() : $0 }
        }

        let endedPhone = phoneTimers.filter { timer in
            timer.isRunning && timer.remaining(at: current) == 0
                && !announcedPhoneTimers.contains(Self.announcementKey(timer))
        }
        announcedPhoneTimers = announcedPhoneTimers.union(endedPhone.map { Self.announcementKey($0) })

        let justEnded = (endedQuick + endedPhone).contains { timer in
            guard let endDate = timer.endDate else { return false }
            return current.timeIntervalSince(endDate) < Self.lateHapticLimit
        }
        if justEnded {
            WKInterfaceDevice.current().play(.notification)
        }
        // Keep ticking only while something can still run out.
        return quickTimers.contains(where: \.isRunning)
            || phoneTimers.contains { $0.isRunning && $0.remaining(at: current) > 0 }
    }

    private static func announcementKey(_ timer: WatchTimerInfo) -> String {
        "\(timer.id)@\(timer.endDate?.timeIntervalSince1970 ?? 0)"
    }

    // MARK: Notifications (quick timers ring even when the app is in the background)

    private func scheduleNotification(for timer: WatchTimerInfo) async {
        guard let endDate = timer.endDate else { return }
        let center = UNUserNotificationCenter.current()
        guard await ensurePermission(center) else { return }
        // The timer may have been removed while the permission prompt was up.
        guard quickTimers.contains(where: { $0.id == timer.id && $0.isRunning }) else { return }
        let interval = endDate.timeIntervalSinceNow
        guard interval >= 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Süre doldu"
        content.body = "\(timer.title) bitti. Ocağa bir göz at!"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: timer.id, content: content, trigger: trigger)
        do {
            try await center.add(request)
        } catch {
            logger.error("Quick timer notification failed: \(String(describing: error), privacy: .public)")
        }
    }

    private func ensurePermission(_ center: UNUserNotificationCenter) async -> Bool {
        let status = await center.notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional:
            return true
        case .notDetermined:
            guard !askedNotificationPermission else { return false }
            askedNotificationPermission = true
            do {
                return try await center.requestAuthorization(options: [.alert, .sound])
            } catch {
                logger.error("Notification authorization failed: \(String(describing: error), privacy: .public)")
                return false
            }
        case .denied:
            return false
        @unknown default:
            return false
        }
    }
}
