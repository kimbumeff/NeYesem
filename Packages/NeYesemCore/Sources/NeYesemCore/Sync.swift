import Foundation

// MARK: - Snapshot

/// Everything a user owns: the unit that is stored on device and synced to the cloud.
public struct KitchenSnapshot: Codable, Equatable, Sendable {
    public let inventory: [InventoryItem]
    public let shopping: [ShoppingItem]
    public let preferences: UserPreferences

    public init(inventory: [InventoryItem], shopping: [ShoppingItem], preferences: UserPreferences) {
        self.inventory = inventory
        self.shopping = shopping
        self.preferences = preferences
    }

    public static let empty = KitchenSnapshot(inventory: [], shopping: [], preferences: .empty)

    public var isEmpty: Bool {
        inventory.isEmpty && shopping.isEmpty && preferences == .empty
    }
}

/// Records that carry a modification time, so the newest copy can win a conflict.
public protocol SyncRecord: Identifiable, Equatable, Sendable where ID == UUID {
    var updatedAt: Date { get }
}

extension InventoryItem: SyncRecord {}
extension ShoppingItem: SyncRecord {}

// MARK: - Diff

/// Minimal set of writes that turns one collection state into another.
public struct SyncDiff<Record: SyncRecord>: Equatable, Sendable {
    public let upserts: [Record]
    public let deletions: [UUID]

    public init(upserts: [Record], deletions: [UUID]) {
        self.upserts = upserts
        self.deletions = deletions
    }

    public var isEmpty: Bool { upserts.isEmpty && deletions.isEmpty }

    /// Upserts are records that are new or changed in `new`; deletions are ids missing from `new`.
    public static func between(_ old: [Record], _ new: [Record]) -> SyncDiff {
        let oldById = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let newIds = Set(new.map(\.id))
        let upserts = new.filter { oldById[$0.id] != $0 }
        let deletions = old.map(\.id).filter { !newIds.contains($0) }
        return SyncDiff(upserts: upserts, deletions: deletions)
    }
}

/// All writes needed to move the cloud copy from one snapshot to another.
public struct KitchenChanges: Equatable, Sendable {
    public let inventory: SyncDiff<InventoryItem>
    public let shopping: SyncDiff<ShoppingItem>
    /// `nil` when preferences did not change.
    public let preferences: UserPreferences?

    public var isEmpty: Bool { inventory.isEmpty && shopping.isEmpty && preferences == nil }

    public static func between(_ old: KitchenSnapshot, _ new: KitchenSnapshot) -> KitchenChanges {
        KitchenChanges(
            inventory: .between(old.inventory, new.inventory),
            shopping: .between(old.shopping, new.shopping),
            preferences: old.preferences == new.preferences ? nil : new.preferences
        )
    }
}

// MARK: - Merge

/// Combines the device copy with the cloud copy the first time a user signs in on a device.
public enum SnapshotMerger {
    public static func merge(local: KitchenSnapshot, remote: KitchenSnapshot) -> KitchenSnapshot {
        KitchenSnapshot(
            inventory: mergeRecords(local.inventory, remote.inventory),
            shopping: mergeRecords(local.shopping, remote.shopping),
            preferences: mergePreferences(local.preferences, remote.preferences)
        )
    }

    /// Union by id; when both sides have a record, the most recently updated copy wins
    /// (ties go to the cloud copy). Remote order first, then local-only records.
    static func mergeRecords<Record: SyncRecord>(_ local: [Record], _ remote: [Record]) -> [Record] {
        let localById = Dictionary(local.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let remoteIds = Set(remote.map(\.id))
        let fromRemote = remote.map { remoteRecord -> Record in
            guard let localRecord = localById[remoteRecord.id],
                  localRecord.updatedAt > remoteRecord.updatedAt else { return remoteRecord }
            return localRecord
        }
        return fromRemote + local.filter { !remoteIds.contains($0.id) }
    }

    /// Safety first: allergies and dislikes from either side are kept, never dropped.
    static func mergePreferences(_ local: UserPreferences, _ remote: UserPreferences) -> UserPreferences {
        if local == .empty { return remote }
        if remote == .empty { return local }
        let disliked = remote.dislikedIngredients
            + local.dislikedIngredients.filter { !remote.dislikedIngredients.contains($0) }
        return UserPreferences(
            allergies: local.allergies.union(remote.allergies),
            dislikedIngredients: disliked,
            defaultServings: remote.defaultServings
        )
    }
}
