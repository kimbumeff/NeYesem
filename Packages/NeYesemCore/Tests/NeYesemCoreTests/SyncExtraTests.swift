import Foundation
import Testing
@testable import NeYesemCore

// Conflict, deletion, clock-skew and idempotency rules of `SnapshotMerger` / `SyncDiff`,
// plus freshness fields (`expiresAt`, `storage`) surviving every sync path.

private let base = Date(timeIntervalSince1970: 1_800_000_000)

private func at(_ seconds: TimeInterval) -> Date { base.addingTimeInterval(seconds) }

private func food(
    _ name: String,
    id: UUID = UUID(),
    quantity: Double? = nil,
    updated: Date = base,
    expiresAt: Date? = nil,
    storage: StorageLocation? = nil
) -> InventoryItem {
    InventoryItem(
        id: id,
        normalizedName: name,
        displayName: name,
        quantity: quantity,
        unit: quantity == nil ? nil : .adet,
        category: .diger,
        source: .manual,
        createdAt: base,
        updatedAt: updated,
        expiresAt: expiresAt,
        storage: storage
    )
}

private func toBuy(_ name: String, id: UUID = UUID(), checked: Bool = false, updated: Date = base) -> ShoppingItem {
    ShoppingItem(id: id, normalizedName: name, displayName: name, isChecked: checked, source: .manual, createdAt: base, updatedAt: updated)
}

private func kept(_ title: String, id: UUID = UUID(), updated: Date = base) -> SavedRecipe {
    let recipe = Recipe(
        id: "ai-\(title)", title: title, summary: "", category: .kahvalti, cookingTimeMinutes: 10,
        difficulty: .easy, servings: 1, ingredients: [RecipeIngredient(name: "yumurta")],
        steps: [RecipeStep(instruction: "Pişir")], isAiGenerated: true
    )
    return SavedRecipe(id: id, recipe: recipe, createdAt: base, updatedAt: updated)
}

private func kitchen(
    _ inventory: [InventoryItem] = [],
    shopping: [ShoppingItem] = [],
    preferences: UserPreferences = .empty,
    saved: [SavedRecipe] = []
) -> KitchenSnapshot {
    KitchenSnapshot(inventory: inventory, shopping: shopping, preferences: preferences, savedRecipes: saved)
}

/// What the cloud holds after `diff` is written on top of `records` (Firestore set/delete by id).
private func applying<Record: SyncRecord>(_ diff: SyncDiff<Record>, to records: [Record]) -> [UUID: Record] {
    var byId = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    diff.deletions.forEach { byId[$0] = nil }
    diff.upserts.forEach { byId[$0.id] = $0 }
    return byId
}

private func byId<Record: SyncRecord>(_ records: [Record]) -> [UUID: Record] {
    Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
}

// MARK: - Concurrent edits

@Suite("Sync: concurrent edits")
struct SyncConcurrentEditTests {
    @Test("Edits to different records on two devices are both kept")
    func differentRecords() {
        let milk = food("süt", quantity: 1)
        let eggs = food("yumurta", quantity: 6)
        let local = kitchen([milk.withAmount(2, unit: .adet, at: at(10)), eggs])
        let remote = kitchen([milk, eggs.withAmount(3, unit: .adet, at: at(20))])

        let merged = byId(SnapshotMerger.merge(local: local, remote: remote).inventory)

        #expect(merged[milk.id]?.quantity == 2)
        #expect(merged[eggs.id]?.quantity == 3)
        #expect(merged.count == 2)
    }

    @Test("The newest edit of the same record wins, whichever side made it")
    func newestWinsEitherSide() {
        let id = UUID()
        let older = food("süt", id: id, quantity: 1, updated: at(10))
        let newer = food("süt", id: id, quantity: 5, updated: at(20))

        let localNewer = SnapshotMerger.merge(local: kitchen([newer]), remote: kitchen([older]))
        let remoteNewer = SnapshotMerger.merge(local: kitchen([older]), remote: kitchen([newer]))

        #expect(localNewer.inventory == [newer])
        #expect(remoteNewer.inventory == [newer])
    }

    @Test("An exact timestamp tie goes to the cloud copy")
    func tieGoesToCloud() {
        let id = UUID()
        let local = toBuy("ekmek", id: id, checked: true, updated: at(30))
        let remote = toBuy("ekmek", id: id, checked: false, updated: at(30))
        let merged = SnapshotMerger.merge(local: kitchen(shopping: [local]), remote: kitchen(shopping: [remote]))
        #expect(merged.shopping == [remote])
    }

    @Test("Saved recipes follow the same newest-wins rule")
    func savedRecipesNewestWins() {
        let id = UUID()
        let older = kept("Omlet", id: id, updated: at(1))
        let newer = kept("Peynirli Omlet", id: id, updated: at(2))
        let merged = SnapshotMerger.merge(local: kitchen(saved: [newer]), remote: kitchen(saved: [older]))
        #expect(merged.savedRecipes == [newer])
    }

    @Test("Cloud order comes first, then records only this device has")
    func ordering() {
        let a = food("a"), b = food("b"), c = food("c")
        let merged = SnapshotMerger.merge(local: kitchen([c, a]), remote: kitchen([a, b]))
        #expect(merged.inventory.map(\.id) == [a.id, b.id, c.id])
    }
}

// MARK: - Deletes vs updates

@Suite("Sync: deletes vs updates")
struct SyncDeleteTests {
    private let lastSync = at(100)

    @Test("Deleted on another device and untouched here: stays deleted in every collection")
    func untouchedDeletionSticks() {
        let local = kitchen(
            [food("süt", updated: at(50))],
            shopping: [toBuy("ekmek", updated: at(50))],
            saved: [kept("Omlet", updated: at(50))]
        )
        let merged = SnapshotMerger.merge(local: local, remote: .empty, lastSync: lastSync)
        #expect(merged.inventory.isEmpty)
        #expect(merged.shopping.isEmpty)
        #expect(merged.savedRecipes.isEmpty)
    }

    @Test("A record edited here after the last sync survives a deletion elsewhere (edit wins)")
    func editBeatsDeletion() {
        let edited = food("süt", quantity: 2, updated: at(150))
        let merged = SnapshotMerger.merge(local: kitchen([edited]), remote: .empty, lastSync: lastSync)
        #expect(merged.inventory == [edited])
        #expect(KitchenChanges.between(.empty, merged).inventory.upserts == [edited])
    }

    @Test("A record changed exactly at the last-sync moment counts as already synced")
    func boundaryIsSynced() {
        let item = food("süt", updated: lastSync)
        let merged = SnapshotMerger.merge(local: kitchen([item]), remote: .empty, lastSync: lastSync)
        #expect(merged.inventory.isEmpty)
    }

    @Test("A cloud record this device lacks is restored, never deleted by the merge")
    func cloudRecordIsRestored() {
        let remoteOnly = food("yumurta", updated: at(10))
        let merged = SnapshotMerger.merge(local: .empty, remote: kitchen([remoteOnly]), lastSync: lastSync)
        #expect(merged.inventory == [remoteOnly])
        #expect(KitchenChanges.between(kitchen([remoteOnly]), merged).isEmpty)
    }

    @Test("The merge never asks the cloud to delete anything")
    func mergeNeverDeletesRemote() {
        let remote = kitchen([food("a"), food("b")], shopping: [toBuy("c")], saved: [kept("d")])
        let local = kitchen([food("e", updated: at(500))])
        let changes = KitchenChanges.between(remote, SnapshotMerger.merge(local: local, remote: remote, lastSync: lastSync))
        #expect(changes.inventory.deletions.isEmpty)
        #expect(changes.shopping.deletions.isEmpty)
        #expect(changes.savedRecipes.deletions.isEmpty)
    }

    @Test("A deletion on this device becomes a delete write for the cloud")
    func localDeletionIsPushed() {
        let milk = food("süt"), eggs = food("yumurta")
        let changes = KitchenChanges.between(kitchen([milk, eggs]), kitchen([eggs]))
        #expect(changes.inventory.deletions == [milk.id])
        #expect(changes.inventory.upserts.isEmpty)
    }

    @Test("A duplicated device record is kept and uploaded once")
    func duplicateLocalIdKeptOnce() {
        let id = UUID()
        let first = food("süt", id: id, quantity: 1, updated: at(200))
        let second = food("süt", id: id, quantity: 9, updated: at(300))
        let merged = SnapshotMerger.merge(local: kitchen([first, second]), remote: .empty, lastSync: lastSync)
        #expect(merged.inventory == [first])
        #expect(KitchenChanges.between(.empty, merged).inventory.upserts.count == 1)
    }

    @Test("With duplicates, the first copy that is still eligible is the one kept")
    func duplicateKeepsFirstEligible() {
        let id = UUID()
        let stale = food("süt", id: id, quantity: 1, updated: at(50))
        let fresh = food("süt", id: id, quantity: 4, updated: at(250))
        let merged = SnapshotMerger.merge(local: kitchen([stale, fresh]), remote: .empty, lastSync: lastSync)
        #expect(merged.inventory == [fresh])
    }
}

// MARK: - Clock skew

@Suite("Sync: clock skew")
struct SyncClockSkewTests {
    @Test("A device clock running ahead makes its edit win (last-writer-wins by timestamp)")
    func fastClockWins() {
        let id = UUID()
        // Really made earlier, but stamped an hour in the future by a wrong clock.
        let skewedLocal = food("süt", id: id, quantity: 1, updated: at(3_600))
        let realRemote = food("süt", id: id, quantity: 7, updated: at(60))
        let merged = SnapshotMerger.merge(local: kitchen([skewedLocal]), remote: kitchen([realRemote]))
        #expect(merged.inventory == [skewedLocal])
    }

    @Test("A device clock running behind loses to the cloud even for a later real edit")
    func slowClockLoses() {
        let id = UUID()
        let slowLocal = toBuy("ekmek", id: id, checked: true, updated: at(-3_600))
        let remote = toBuy("ekmek", id: id, checked: false, updated: at(0))
        let merged = SnapshotMerger.merge(local: kitchen(shopping: [slowLocal]), remote: kitchen(shopping: [remote]))
        #expect(merged.shopping == [remote])
    }

    @Test("A slow clock can make an offline addition look already synced, so it is dropped")
    func slowClockOfflineAddIsDropped() {
        // Documented limitation: deletion detection compares device timestamps with lastSync.
        let lastSync = at(100)
        let addedOfflineWithSlowClock = food("peynir", updated: at(40))
        let merged = SnapshotMerger.merge(local: kitchen([addedOfflineWithSlowClock]), remote: .empty, lastSync: lastSync)
        #expect(merged.inventory.isEmpty)
    }

    @Test("A cloud copy with sub-second precision beats the second-truncated device copy of the same edit")
    func truncatedLocalCopyCausesNoUpload() {
        // Local files store ISO-8601 dates (whole seconds); Firestore keeps fractions.
        let id = UUID()
        let cloud = food("süt", id: id, quantity: 2, updated: at(10.75))
        let device = food("süt", id: id, quantity: 2, updated: at(10))
        let merged = SnapshotMerger.merge(local: kitchen([device]), remote: kitchen([cloud]), lastSync: at(11))
        #expect(merged.inventory == [cloud])
        #expect(KitchenChanges.between(kitchen([cloud]), merged).isEmpty)
    }
}

// MARK: - Idempotency

@Suite("Sync: idempotency")
struct SyncIdempotencyTests {
    private let local = kitchen(
        [food("süt", quantity: 1, updated: at(5)), food("domates", updated: at(300))],
        shopping: [toBuy("ekmek", checked: true, updated: at(400))],
        preferences: UserPreferences(allergies: [.gluten], dislikedIngredients: ["bamya"], favoriteRecipeIds: ["menemen"]),
        saved: [kept("Omlet", updated: at(500))]
    )
    private let remote = kitchen(
        [food("yumurta", updated: at(20))],
        shopping: [toBuy("su", updated: at(30))],
        preferences: UserPreferences(allergies: [.sut], defaultServings: 4, favoriteRecipeIds: ["kisir"]),
        saved: []
    )

    @Test("Merging again with the same cloud copy changes nothing")
    func mergeTwiceIsStable() {
        let once = SnapshotMerger.merge(local: local, remote: remote, lastSync: at(100))
        let twice = SnapshotMerger.merge(local: once, remote: remote, lastSync: at(100))
        #expect(once == twice)
    }

    @Test("After the merge's writes reach the cloud, the next connect has nothing to send")
    func secondConnectIsNoOp() {
        let merged = SnapshotMerger.merge(local: local, remote: remote, lastSync: at(100))
        let changes = KitchenChanges.between(remote, merged)
        let cloudInventory = applying(changes.inventory, to: remote.inventory)
        let cloudShopping = applying(changes.shopping, to: remote.shopping)
        let cloudSaved = applying(changes.savedRecipes, to: remote.savedRecipes)
        let cloudAfter = kitchen(
            merged.inventory.compactMap { cloudInventory[$0.id] },
            shopping: merged.shopping.compactMap { cloudShopping[$0.id] },
            preferences: changes.preferences ?? remote.preferences,
            saved: merged.savedRecipes.compactMap { cloudSaved[$0.id] }
        )

        #expect(cloudAfter == merged)
        let reconnect = SnapshotMerger.merge(local: merged, remote: cloudAfter, lastSync: at(1_000))
        #expect(reconnect == merged)
        #expect(KitchenChanges.between(cloudAfter, reconnect).isEmpty)
    }

    @Test("Merging a snapshot with itself returns it unchanged")
    func selfMerge() {
        #expect(SnapshotMerger.merge(local: local, remote: local) == local)
        #expect(SnapshotMerger.merge(local: local, remote: local, lastSync: at(10_000)) == local)
    }

    @Test("Applying a diff to the old state reproduces the new state")
    func diffRoundTrip() {
        let kept1 = food("a"), changed = food("b", quantity: 1), removed = food("c")
        let old = [kept1, changed, removed]
        let new = [kept1, changed.withAmount(3, unit: .adet, at: at(9)), food("d")]
        let diff = SyncDiff.between(old, new)
        #expect(applying(diff, to: old) == byId(new))
        #expect(SyncDiff.between(new, new).isEmpty)
    }

    @Test("Preference merge is stable and keeps every allergy and favorite")
    func preferencesStable() {
        let once = SnapshotMerger.mergePreferences(local.preferences, remote.preferences)
        let twice = SnapshotMerger.mergePreferences(once, remote.preferences)
        #expect(once == twice)
        #expect(once.allergies == [.gluten, .sut])
        #expect(once.favoriteRecipeIds == ["kisir", "menemen"])
        #expect(once.defaultServings == 4)
        #expect(once.dislikedIngredients == ["bamya"])
    }

    @Test("Empty preferences on one side never replace the other side's")
    func emptyPreferencesSide() {
        let prefs = UserPreferences(allergies: [.susam], defaultServings: 3)
        #expect(SnapshotMerger.mergePreferences(.empty, prefs) == prefs)
        #expect(SnapshotMerger.mergePreferences(prefs, .empty) == prefs)
    }
}

// MARK: - Freshness fields

@Suite("Sync: expiresAt and storage")
struct SyncFreshnessTests {
    private let expiry = at(86_400 * 5)

    private func roundTrip<T: Codable>(_ value: T, iso8601: Bool) throws -> T {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        if iso8601 {
            encoder.dateEncodingStrategy = .iso8601
            decoder.dateDecodingStrategy = .iso8601
        }
        return try decoder.decode(T.self, from: encoder.encode(value))
    }

    @Test("Freshness survives encoding with both date strategies", arguments: [true, false])
    func itemRoundTrip(iso8601: Bool) throws {
        let item = food("süt", quantity: 1, updated: at(60), expiresAt: expiry, storage: .buzdolabi)
        let decoded = try roundTrip(item, iso8601: iso8601)
        #expect(decoded == item)
        #expect(decoded.expiresAt == expiry)
        #expect(decoded.storage == .buzdolabi)
    }

    @Test("A whole snapshot keeps freshness through a save/load cycle")
    func snapshotRoundTrip() throws {
        let snapshot = kitchen([
            food("süt", expiresAt: expiry, storage: .buzdolabi),
            food("kıyma", expiresAt: at(86_400), storage: .dondurucu),
            food("makarna", storage: .dolap),
            food("tuz")
        ])
        #expect(try roundTrip(snapshot, iso8601: true) == snapshot)
    }

    @Test("Unset freshness is not written, so older app versions read the same keys")
    func unsetFieldsOmitted() throws {
        let json = String(decoding: try JSONEncoder().encode(food("tuz")), as: UTF8.self)
        #expect(!json.contains("expiresAt"))
        #expect(!json.contains("storage"))
    }

    @Test("A storage place from a newer version, or a bad expiry, decodes as unknown")
    func toleratesUnknownValues() throws {
        let json = """
        {"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","normalizedName":"süt","displayName":"Süt",
         "category":"diger","source":"manual","createdAt":"2027-01-15T08:00:00Z",
         "updatedAt":"2027-01-15T08:00:00Z","expiresAt":"not a date","storage":"kiler"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let item = try decoder.decode(InventoryItem.self, from: Data(json.utf8))
        #expect(item.expiresAt == nil)
        #expect(item.storage == nil)
        #expect(item.normalizedName == "süt")
    }

    @Test("Setting freshness is a change that syncs")
    func freshnessChangeIsUpserted() {
        let item = food("süt", updated: at(10))
        let fresh = item.withFreshness(expiresAt: expiry, storage: .buzdolabi, at: at(20))
        let diff = SyncDiff.between([item], [fresh])
        #expect(diff.upserts == [fresh])
        #expect(diff.deletions.isEmpty)
    }

    @Test("The newer copy's freshness wins a merge and amount edits keep it")
    func freshnessSurvivesMerge() {
        let id = UUID()
        let remote = food("süt", id: id, quantity: 1, updated: at(10))
        let local = food("süt", id: id, quantity: 1, updated: at(10))
            .withFreshness(expiresAt: expiry, storage: .buzdolabi, at: at(20))
            .withAmount(2, unit: .adet, at: at(30))
        let merged = SnapshotMerger.merge(local: kitchen([local]), remote: kitchen([remote]))
        #expect(merged.inventory.first?.expiresAt == expiry)
        #expect(merged.inventory.first?.storage == .buzdolabi)
        #expect(merged.inventory.first?.quantity == 2)
    }

    @Test("Clearing freshness on the newer copy clears it after the merge")
    func clearingFreshnessSyncs() {
        let id = UUID()
        let remote = food("süt", id: id, updated: at(10), expiresAt: expiry, storage: .buzdolabi)
        let cleared = remote.withFreshness(expiresAt: nil, storage: nil, at: at(20))
        let merged = SnapshotMerger.merge(local: kitchen([cleared]), remote: kitchen([remote]))
        #expect(merged.inventory == [cleared])
        #expect(merged.inventory.first?.expiresAt == nil)
    }
}
