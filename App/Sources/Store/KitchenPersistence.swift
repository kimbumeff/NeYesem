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

    // A failed read must never turn into a successful empty overwrite. Keep the two
    // files independent. Copies of the value share the same write barriers.
    private final class ReadBarrier: @unchecked Sendable {
        private let lock = NSLock()
        private var blocked = Set<URL>()

        func read<T: Decodable>(_ type: T.Type, at url: URL, empty: T) throws -> T {
            lock.lock()
            defer { lock.unlock() }
            let data: Data
            do {
                data = try Data(contentsOf: url)
            } catch CocoaError.fileReadNoSuchFile {
                if blocked.contains(url) { throw CocoaError(.fileReadUnknown) }
                return empty
            } catch {
                blocked.insert(url)
                throw error
            }
            do {
                let result = try JSONDecoder.kitchen.decode(type, from: data)
                blocked.remove(url)
                return result
            } catch {
                blocked.insert(url)
                throw error
            }
        }

        func write(_ data: Data, to url: URL) throws {
            lock.lock()
            defer { lock.unlock() }
            guard !blocked.contains(url) else { throw CocoaError(.fileWriteNoPermission) }
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }
    private let barrier = ReadBarrier()

    func load() throws -> KitchenSnapshot {
        try barrier.read(KitchenSnapshot.self, at: fileURL, empty: .empty)
    }

    func save(_ snapshot: KitchenSnapshot) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.kitchen.encode(snapshot)
        try barrier.write(data, to: fileURL)
    }

    func loadCookLog() throws -> [CookLogEntry] {
        try barrier.read([CookLogEntry].self, at: cookLogURL, empty: [])
    }

    func saveCookLog(_ entries: [CookLogEntry]) throws {
        try FileManager.default.createDirectory(
            at: cookLogURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.kitchen.encode(entries)
        try barrier.write(data, to: cookLogURL)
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
