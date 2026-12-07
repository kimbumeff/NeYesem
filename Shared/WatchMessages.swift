import Foundation

// Messages exchanged between the iPhone app and the Apple Watch app over WatchConnectivity.
// Compiled into BOTH targets, so it must stay Foundation-only (no NeYesemCore, no UIKit/WatchKit).
//
// Flow:
// - iPhone → Watch: the whole `WatchSnapshot` (shopping list + running cooking timers) goes out with
//   `updateApplicationContext`, so the watch always gets the latest state, even if it was asleep.
// - Watch → iPhone: a `WatchCheckRequest` per tap, via `sendMessage` when the phone is reachable,
//   otherwise `transferUserInfo` (queued and delivered later, even to a suspended phone app).
//   Requests carry the DESIRED state, so a duplicate delivery never flips an item back.

/// One shopping list row, already resolved to its supermarket aisle on the phone.
struct WatchShoppingItem: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let name: String
    /// "2 adet", "500 g"… or nil.
    let amount: String?
    /// Walking order of the aisle (lower first).
    let aisleRank: Int
    let aisleTitle: String
    let isChecked: Bool
}

/// A countdown shown on the watch: a cooking-mode step timer from the phone or a quick watch timer.
struct WatchTimerInfo: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    /// Full length in seconds (for the progress ring).
    let total: Int
    /// Wall-clock end while running; nil while paused or finished.
    let endDate: Date?
    /// Seconds left while paused.
    let pausedRemaining: Int
    let isFinished: Bool

    var isRunning: Bool { endDate != nil && !isFinished }

    func remaining(at now: Date) -> Int {
        if isFinished { return 0 }
        guard let endDate else { return max(0, pausedRemaining) }
        return max(0, Int(endDate.timeIntervalSince(now).rounded(.up)))
    }

    /// 0…1, how much of the timer has elapsed.
    func progress(at now: Date) -> Double {
        guard total > 0 else { return isFinished ? 1 : 0 }
        let elapsed = Double(total - remaining(at: now)) / Double(total)
        return min(1, max(0, elapsed))
    }

    /// Same timer, marked as finished.
    func finished() -> WatchTimerInfo {
        WatchTimerInfo(id: id, title: title, total: total, endDate: nil, pausedRemaining: 0, isFinished: true)
    }
}

/// Everything the watch shows, sent as one application context.
struct WatchSnapshot: Codable, Hashable, Sendable {
    static let currentVersion = 1

    let version: Int
    let sentAt: Date
    let shopping: [WatchShoppingItem]
    let timers: [WatchTimerInfo]

    /// True when the visible content is the same (ignores `sentAt`).
    func hasSameContent(as other: WatchSnapshot) -> Bool {
        version == other.version && shopping == other.shopping && timers == other.timers
    }
}

/// "Mark this item as bought / not bought", sent from the watch.
struct WatchCheckRequest: Codable, Hashable, Sendable {
    let itemID: UUID
    let isChecked: Bool
    let requestedAt: Date
}

/// Turns the message types into WatchConnectivity property-list dictionaries and back.
/// Each payload is JSON `Data` under one key, so the dictionary stays a valid property list.
enum WatchMessageCodec {
    static let snapshotKey = "neyesem.watch.snapshot"
    static let checkKey = "neyesem.watch.check"
    /// Keeps the application context small (WatchConnectivity payloads should stay well under 64 KB).
    static let maxShoppingItems = 150

    static func payload(for snapshot: WatchSnapshot) -> [String: Any]? {
        encode(snapshot).map { [snapshotKey: $0] }
    }

    static func snapshot(from dictionary: [String: Any]) -> WatchSnapshot? {
        guard let data = dictionary[snapshotKey] as? Data else { return nil }
        guard let snapshot = try? JSONDecoder().decode(WatchSnapshot.self, from: data) else { return nil }
        // A newer phone may send a format this watch build does not understand yet.
        return snapshot.version <= WatchSnapshot.currentVersion ? snapshot : nil
    }

    static func payload(for request: WatchCheckRequest) -> [String: Any]? {
        encode(request).map { [checkKey: $0] }
    }

    static func checkRequest(from dictionary: [String: Any]) -> WatchCheckRequest? {
        guard let data = dictionary[checkKey] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchCheckRequest.self, from: data)
    }

    static func encode<Value: Encodable>(_ value: Value) -> Data? {
        try? JSONEncoder().encode(value)
    }

    static func decodeSnapshot(_ data: Data) -> WatchSnapshot? {
        try? JSONDecoder().decode(WatchSnapshot.self, from: data)
    }
}
