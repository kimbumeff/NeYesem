import Foundation

// MARK: - Snapshot

/// Everything a user owns: the unit that is stored on device and synced to the cloud.
public struct KitchenSnapshot: Codable, Equatable, Sendable {
    public let inventory: [InventoryItem]
    public let shopping: [ShoppingItem]
    public let preferences: UserPreferences
    /// AI recipes the user kept.
    public let savedRecipes: [SavedRecipe]

    public init(
        inventory: [InventoryItem],
        shopping: [ShoppingItem],
        preferences: UserPreferences,
        savedRecipes: [SavedRecipe] = []
    ) {
        self.inventory = inventory
        self.shopping = shopping
        self.preferences = preferences
        self.savedRecipes = savedRecipes
    }

    private enum CodingKeys: String, CodingKey {
        case inventory, shopping, preferences, savedRecipes
    }

    /// Tolerates snapshots written by older versions.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            inventory: try c.decodeIfPresent([InventoryItem].self, forKey: .inventory) ?? [],
            shopping: try c.decodeIfPresent([ShoppingItem].self, forKey: .shopping) ?? [],
            preferences: try c.decodeIfPresent(UserPreferences.self, forKey: .preferences) ?? .empty,
            savedRecipes: try c.decodeIfPresent([SavedRecipe].self, forKey: .savedRecipes) ?? []
        )
    }

    public static let empty = KitchenSnapshot(inventory: [], shopping: [], preferences: .empty)

    public var isEmpty: Bool {
        inventory.isEmpty && shopping.isEmpty && preferences == .empty && savedRecipes.isEmpty
    }

    /// Returns a copy with only the given parts replaced.
    public func with(
        inventory: [InventoryItem]? = nil,
        shopping: [ShoppingItem]? = nil,
        preferences: UserPreferences? = nil,
        savedRecipes: [SavedRecipe]? = nil
    ) -> KitchenSnapshot {
        KitchenSnapshot(
            inventory: inventory ?? self.inventory,
            shopping: shopping ?? self.shopping,
            preferences: preferences ?? self.preferences,
            savedRecipes: savedRecipes ?? self.savedRecipes
        )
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
    public let savedRecipes: SyncDiff<SavedRecipe>
    /// `nil` when preferences did not change.
    public let preferences: UserPreferences?

    public var isEmpty: Bool {
        inventory.isEmpty && shopping.isEmpty && savedRecipes.isEmpty && preferences == nil
    }

    public static func between(_ old: KitchenSnapshot, _ new: KitchenSnapshot) -> KitchenChanges {
        KitchenChanges(
            inventory: .between(old.inventory, new.inventory),
            shopping: .between(old.shopping, new.shopping),
            savedRecipes: .between(old.savedRecipes, new.savedRecipes),
            preferences: old.preferences == new.preferences ? nil : new.preferences
        )
    }
}

// MARK: - Merge

/// Combines the device copy with the cloud copy the first time a user signs in on a device.
public enum SnapshotMerger {
    /// - Parameter lastSync: when this device last finished syncing with this same cloud copy.
    ///   A record that exists only on the device and was not edited after that moment was
    ///   deleted on another device, so it is dropped instead of being uploaded again.
    ///   `nil` (first sign-in on this device) keeps every local record.
    public static func merge(local: KitchenSnapshot, remote: KitchenSnapshot, lastSync: Date? = nil) -> KitchenSnapshot {
        KitchenSnapshot(
            inventory: mergeRecords(local.inventory, remote.inventory, lastSync: lastSync),
            shopping: mergeRecords(local.shopping, remote.shopping, lastSync: lastSync),
            preferences: mergePreferences(local.preferences, remote.preferences),
            savedRecipes: mergeRecords(local.savedRecipes, remote.savedRecipes, lastSync: lastSync)
        )
    }

    /// Union by id; when both sides have a record, the most recently updated copy wins
    /// (ties go to the cloud copy). Remote order first, then local-only records.
    static func mergeRecords<Record: SyncRecord>(_ local: [Record], _ remote: [Record], lastSync: Date? = nil) -> [Record] {
        let localById = Dictionary(local.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let remoteIds = Set(remote.map(\.id))
        let fromRemote = remote.map { remoteRecord -> Record in
            guard let localRecord = localById[remoteRecord.id],
                  localRecord.updatedAt > remoteRecord.updatedAt else { return remoteRecord }
            return localRecord
        }
        // A duplicated device id is kept once (its first eligible copy), never uploaded twice.
        var keptLocalIds = Set<UUID>()
        let localOnly = local.filter { record in
            guard !remoteIds.contains(record.id) else { return false }
            if let lastSync, record.updatedAt <= lastSync { return false }
            return keptLocalIds.insert(record.id).inserted
        }
        return fromRemote + localOnly
    }

    /// Safety first: allergies and dislikes from either side are kept, never dropped.
    static func mergePreferences(_ local: UserPreferences, _ remote: UserPreferences) -> UserPreferences {
        if local == .empty { return remote }
        if remote == .empty { return local }
        return UserPreferences(
            allergies: local.allergies.union(remote.allergies),
            dislikedIngredients: union(remote.dislikedIngredients, local.dislikedIngredients),
            defaultServings: remote.defaultServings,
            favoriteRecipeIds: union(remote.favoriteRecipeIds, local.favoriteRecipeIds)
        )
    }

    /// Order-preserving union: `first`, then items of `second` not already present.
    private static func union(_ first: [String], _ second: [String]) -> [String] {
        first + second.filter { !first.contains($0) }
    }
}
