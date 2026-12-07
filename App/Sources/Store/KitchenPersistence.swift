import Foundation
import NeYesemCore

/// Everything the user owns, persisted as one snapshot.
struct KitchenSnapshot: Codable, Equatable {
    var inventory: [InventoryItem]
    var shopping: [ShoppingItem]
    var preferences: UserPreferences

    static let empty = KitchenSnapshot(inventory: [], shopping: [], preferences: .empty)
}

/// Storage abstraction so the backing store (local file today, Firestore later) can be swapped.
protocol KitchenPersistence: Sendable {
    func load() throws -> KitchenSnapshot
    func save(_ snapshot: KitchenSnapshot) throws
}

/// Stores the snapshot as JSON in Application Support. Atomic writes; data stays on device.
struct FileKitchenPersistence: KitchenPersistence {
    let fileURL: URL

    init(fileURL: URL = FileKitchenPersistence.defaultURL) {
        self.fileURL = fileURL
    }

    static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("kitchen.json")
    }

    func load() throws -> KitchenSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return .empty }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder.kitchen.decode(KitchenSnapshot.self, from: data)
    }

    func save(_ snapshot: KitchenSnapshot) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.kitchen.encode(snapshot)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

/// In-memory store used for UI tests and previews.
final class InMemoryKitchenPersistence: KitchenPersistence, @unchecked Sendable {
    private let lock = NSLock()
    private var snapshot: KitchenSnapshot

    init(_ snapshot: KitchenSnapshot = .empty) {
        self.snapshot = snapshot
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
