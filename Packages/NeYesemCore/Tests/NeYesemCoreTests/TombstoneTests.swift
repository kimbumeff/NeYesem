import Foundation
import Testing
@testable import NeYesemCore

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func pantryItem(_ name: String, id: UUID = UUID(), updated: Date = t0) -> InventoryItem {
    InventoryItem(
        id: id,
        normalizedName: name,
        displayName: name,
        quantity: nil,
        unit: nil,
        category: .diger,
        source: .manual,
        createdAt: t0,
        updatedAt: updated
    )
}

private func listItem(_ name: String, id: UUID = UUID(), updated: Date = t0) -> ShoppingItem {
    ShoppingItem(id: id, normalizedName: name, displayName: name, source: .manual, createdAt: t0, updatedAt: updated)
}

@Suite("Tombstones (offline deletions)")
struct TombstoneTests {
    @Test("Records that disappear get a tombstone; ones that come back lose it")
    func recording() {
        let milk = pantryItem("süt")
        let bread = listItem("ekmek")
        let before = KitchenSnapshot(inventory: [milk], shopping: [bread], preferences: .empty)
        let deletedAt = t0.addingTimeInterval(60)

        let after = before.recordingDeletions(into: before.with(inventory: [], shopping: []), at: deletedAt)
        #expect(after.deletions[milk.id] == deletedAt)
        #expect(after.deletions[bread.id] == deletedAt)

        let restored = after.recordingDeletions(into: after.with(inventory: [milk]), at: deletedAt.addingTimeInterval(60))
        #expect(restored.deletions[milk.id] == nil)
        #expect(restored.deletions[bread.id] == deletedAt)
    }

    @Test("An item deleted offline does not come back from the cloud copy")
    func deletionSticks() {
        let milk = pantryItem("süt")
        let eggs = pantryItem("yumurta")
        let local = KitchenSnapshot(inventory: [eggs], shopping: [], preferences: .empty,
                                    deletions: [milk.id: t0.addingTimeInterval(60)])
        let remote = KitchenSnapshot(inventory: [milk, eggs], shopping: [], preferences: .empty)

        let merged = SnapshotMerger.merge(local: local, remote: remote, lastSync: t0)
        #expect(merged.inventory.map(\.id) == [eggs.id])
        #expect(KitchenChanges.between(remote, merged).inventory.deletions == [milk.id])
    }

    @Test("A cloud edit made after the deletion wins")
    func laterEditWins() {
        let milk = pantryItem("süt", updated: t0.addingTimeInterval(120))
        let local = KitchenSnapshot(inventory: [], shopping: [], preferences: .empty,
                                    deletions: [milk.id: t0.addingTimeInterval(60)])
        let remote = KitchenSnapshot(inventory: [milk], shopping: [], preferences: .empty)
        #expect(SnapshotMerger.merge(local: local, remote: remote).inventory.map(\.id) == [milk.id])
    }

    @Test("Old tombstones are pruned")
    func pruning() {
        let old = UUID()
        let recent = UUID()
        let snapshot = KitchenSnapshot(inventory: [], shopping: [], preferences: .empty,
                                       deletions: [old: t0, recent: t0.addingTimeInterval(3600)])
        let pruned = snapshot.prunedDeletions(before: t0.addingTimeInterval(60))
        #expect(pruned.deletions.keys.sorted { $0.uuidString < $1.uuidString } == [recent])
    }

    @Test("Tombstones survive a save, and older files without them still load")
    func coding() throws {
        let id = UUID()
        let snapshot = KitchenSnapshot(inventory: [], shopping: [], preferences: .empty, deletions: [id: t0])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(KitchenSnapshot.self, from: encoder.encode(snapshot))
        #expect(decoded.deletions[id] == t0)

        let legacy = Data(#"{"inventory":[],"shopping":[]}"#.utf8)
        #expect(try decoder.decode(KitchenSnapshot.self, from: legacy).deletions.isEmpty)
    }
}
