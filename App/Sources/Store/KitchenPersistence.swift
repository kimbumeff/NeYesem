import Foundation
import NeYesemCore

/// Storage abstraction so the backing store (local file; the cloud copy syncs on top of it) can be swapped.
protocol KitchenPersistence: Sendable {
    func load() throws -> KitchenSnapshot
    func save(_ snapshot: KitchenSnapshot) throws
    /// "Pişirdiklerim": kept next to the snapshot (device only, not synced to the cloud).
    func loadCookLog() throws -> [CookLogEntry]
    func saveCookLog(_ entries: [CookLogEntry]) throws
}

extension KitchenPersistence {
    /// Stores without a cook log (older conformers) simply keep none.
    func loadCookLog() throws -> [CookLogEntry] { [] }
    func saveCookLog(_ entries: [CookLogEntry]) throws {}
}

/// Stores the snapshot as JSON in Application Support. Atomic writes; data stays on device.
/// Protected until the first unlock only: a watch tap can wake the app in the background while the
/// phone is locked, and a file it cannot read would load as empty and then be overwritten.
struct FileKitchenPersistence: KitchenPersistence {
    let fileURL: URL

    init(fileURL: URL = FileKitchenPersistence.defaultURL) {
        self.fileURL = fileURL
    }

    /// "cooklog.json" in the same folder as the snapshot. A missing file means an empty log,
    /// so data written before the cook log existed loads unchanged.
    var cookLogURL: URL {
        fileURL.deletingLastPathComponent().appendingPathComponent("cooklog.json")
    }

    static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("kitchen.json")
    }

    func load() throws -> KitchenSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return .empty }
        let data = try Data(contentsOf: fileURL)
        do {
            return try JSONDecoder.kitchen.decode(KitchenSnapshot.self, from: data)
        } catch {
            // The next save overwrites this file; keep the unreadable copy so the data is not lost.
            let backup = fileURL.deletingLastPathComponent()
                .appendingPathComponent("kitchen.unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? data.write(to: backup, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            throw error
        }
    }

    func save(_ snapshot: KitchenSnapshot) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.kitchen.encode(snapshot)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func loadCookLog() throws -> [CookLogEntry] {
        guard FileManager.default.fileExists(atPath: cookLogURL.path) else { return [] }
        let data = try Data(contentsOf: cookLogURL)
        return try JSONDecoder.kitchen.decode([CookLogEntry].self, from: data)
    }

    func saveCookLog(_ entries: [CookLogEntry]) throws {
        try FileManager.default.createDirectory(
            at: cookLogURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.kitchen.encode(entries)
        try data.write(to: cookLogURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

/// In-memory store used for UI tests and previews.
final class InMemoryKitchenPersistence: KitchenPersistence, @unchecked Sendable {
    private let lock = NSLock()
    private var snapshot: KitchenSnapshot
    private var cookLog: [CookLogEntry]

    init(_ snapshot: KitchenSnapshot = .empty, cookLog: [CookLogEntry] = []) {
        self.snapshot = snapshot
        self.cookLog = cookLog
    }

    func load() throws -> KitchenSnapshot {
        lock.lock()
        defer { lock.unlock() }
        return snapshot
    }

    func save(_ snapshot: KitchenSnapshot) throws {
        lock.lock()
        defer { lock.unlock() }
        self.snapshot = snapshot
    }

    func loadCookLog() throws -> [CookLogEntry] {
        lock.lock()
        defer { lock.unlock() }
        return cookLog
    }

    func saveCookLog(_ entries: [CookLogEntry]) throws {
        lock.lock()
        defer { lock.unlock() }
        cookLog = entries
    }
}

extension JSONEncoder {
    static let kitchen: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}

extension JSONDecoder {
    static let kitchen: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
