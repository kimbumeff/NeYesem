import Foundation
import Testing
@testable import NeYesemCore

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func pantry(_ name: String, id: UUID = UUID(), quantity: Double? = nil, updated: Date = t0) -> InventoryItem {
    InventoryItem(
        id: id,
        normalizedName: name,
        displayName: name,
        quantity: quantity,
        unit: quantity == nil ? nil : .adet,
        category: .diger,
        source: .manual,
        createdAt: t0,
        updatedAt: updated
    )
}

private func list(_ name: String, id: UUID = UUID(), checked: Bool = false, updated: Date = t0) -> ShoppingItem {
    ShoppingItem(id: id, normalizedName: name, displayName: name, isChecked: checked, source: .manual, createdAt: t0, updatedAt: updated)
}

@Suite("SyncDiff")
struct SyncDiffTests {
    @Test("Identical collections need no writes")
    func identical() {
        let items = [pantry("süt"), pantry("yumurta")]
        #expect(SyncDiff.between(items, items).isEmpty)
    }

    @Test("New, changed and removed records are detected")
    func detectsChanges() {
        let kept = pantry("süt")
        let changed = pantry("yumurta", quantity: 6)
        let removed = pantry("domates")
        let added = pantry("peynir")
        let changedNow = changed.updating(quantity: 4, unit: .adet, at: t0.addingTimeInterval(60))

        let diff = SyncDiff.between([kept, changed, removed], [kept, changedNow, added])

        #expect(Set(diff.upserts.map(\.id)) == [changed.id, added.id])
        #expect(diff.deletions == [removed.id])
    }

    @Test("Snapshot changes only include preferences when they changed")
    func preferencesOnlyWhenChanged() {
        let before = KitchenSnapshot(inventory: [], shopping: [], preferences: .empty)
        let same = KitchenChanges.between(before, before)
        #expect(same.isEmpty)

        let after = KitchenSnapshot(inventory: [], shopping: [], preferences: UserPreferences(allergies: [.gluten]))
        #expect(KitchenChanges.between(before, after).preferences?.allergies == [.gluten])
    }
}

@Suite("SnapshotMerger")
struct SnapshotMergerTests {
    @Test("First sign-in with an empty cloud uploads everything local")
    func emptyRemote() {
        let local = KitchenSnapshot(inventory: [pantry("süt")], shopping: [list("ekmek")], preferences: .empty)
        let merged = SnapshotMerger.merge(local: local, remote: .empty)
        #expect(merged == local)
        #expect(KitchenChanges.between(.empty, merged).inventory.upserts.count == 1)
    }

    @Test("Records from both devices are kept")
    func union() {
        let local = KitchenSnapshot(inventory: [pantry("süt")], shopping: [], preferences: .empty)
        let remote = KitchenSnapshot(inventory: [pantry("yumurta")], shopping: [list("ekmek")], preferences: .empty)
        let merged = SnapshotMerger.merge(local: local, remote: remote)
        #expect(Set(merged.inventory.map(\.normalizedName)) == ["süt", "yumurta"])
        #expect(merged.shopping.count == 1)
    }

    @Test("When both sides changed a record, the newest edit wins")
    func newestWins() {
        let id = UUID()
        let olderLocal = list("süt", id: id, checked: true, updated: t0)
        let newerRemote = list("süt", id: id, checked: false, updated: t0.addingTimeInterval(10))
        let merged = SnapshotMerger.merge(
            local: KitchenSnapshot(inventory: [], shopping: [olderLocal], preferences: .empty),
            remote: KitchenSnapshot(inventory: [], shopping: [newerRemote], preferences: .empty)
        )
        #expect(merged.shopping == [newerRemote])

        let newerLocal = list("süt", id: id, checked: true, updated: t0.addingTimeInterval(20))
        let merged2 = SnapshotMerger.merge(
            local: KitchenSnapshot(inventory: [], shopping: [newerLocal], preferences: .empty),
            remote: KitchenSnapshot(inventory: [], shopping: [newerRemote], preferences: .empty)
        )
        #expect(merged2.shopping == [newerLocal])
    }

    @Test("A record deleted on another device does not come back after the next sync")
    func deletedElsewhereStaysDeleted() {
        let lastSync = t0.addingTimeInterval(100)
        let deletedElsewhere = pantry("süt", updated: t0)
        let addedOffline = pantry("yumurta", updated: t0.addingTimeInterval(200))
        let local = KitchenSnapshot(inventory: [deletedElsewhere, addedOffline], shopping: [], preferences: .empty)
        let merged = SnapshotMerger.merge(local: local, remote: .empty, lastSync: lastSync)
        #expect(merged.inventory == [addedOffline])
    }

    @Test("Without a previous sync every local record is kept")
    func firstSyncKeepsAll() {
        let local = KitchenSnapshot(inventory: [pantry("süt")], shopping: [list("ekmek")], preferences: .empty)
        let merged = SnapshotMerger.merge(local: local, remote: .empty, lastSync: nil)
        #expect(merged == local)
    }

    @Test("Allergies from either device are never dropped")
    func allergiesUnion() {
        let local = KitchenSnapshot(inventory: [], shopping: [], preferences: UserPreferences(allergies: [.gluten], dislikedIngredients: ["patlıcan"]))
        let remote = KitchenSnapshot(inventory: [], shopping: [], preferences: UserPreferences(allergies: [.sut], dislikedIngredients: ["bamya", "patlıcan"]))
        let merged = SnapshotMerger.merge(local: local, remote: remote).preferences
        #expect(merged.allergies == [.gluten, .sut])
        #expect(merged.dislikedIngredients == ["bamya", "patlıcan"])
    }
}

@Suite("ShoppingItem compatibility")
struct ShoppingItemCompatibilityTests {
    @Test("v0.1 data without updatedAt still decodes; updatedAt falls back to createdAt")
    func decodesLegacy() throws {
        let json = """
        {"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","normalizedName":"süt","displayName":"Süt",
         "isChecked":false,"source":"manual","createdAt":"2027-01-15T08:00:00Z"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let item = try decoder.decode(ShoppingItem.self, from: Data(json.utf8))
        #expect(item.updatedAt == item.createdAt)
        #expect(item.quantity == nil)
    }

    @Test("Toggling records the change time")
    func toggleStamps() {
        let later = t0.addingTimeInterval(300)
        let toggled = list("süt").toggled(at: later)
        #expect(toggled.isChecked)
        #expect(toggled.updatedAt == later)
        #expect(toggled.createdAt == t0)
    }
}

@Suite("v0.2 → v1 compatibility")
struct SnapshotCompatibilityTests {
    @Test("A v0.2 snapshot without savedRecipes or favorites still decodes")
    func decodesOldSnapshot() throws {
        let json = """
        {"inventory":[],"shopping":[],"preferences":{"allergies":["gluten"],"dislikedIngredients":[],"defaultServings":3}}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let snapshot = try decoder.decode(KitchenSnapshot.self, from: Data(json.utf8))
        #expect(snapshot.savedRecipes.isEmpty)
        #expect(snapshot.preferences.allergies == [.gluten])
        #expect(snapshot.preferences.defaultServings == 3)
        #expect(snapshot.preferences.favoriteRecipeIds.isEmpty)
    }

    @Test("Favorites from both devices are kept on first sign-in")
    func favoritesUnion() {
        let local = KitchenSnapshot.empty.with(preferences: UserPreferences(favoriteRecipeIds: ["menemen"]))
        let remote = KitchenSnapshot.empty.with(preferences: UserPreferences(allergies: [.sut], favoriteRecipeIds: ["kisir"]))
        let merged = SnapshotMerger.merge(local: local, remote: remote).preferences
        #expect(merged.favoriteRecipeIds == ["kisir", "menemen"])
        #expect(merged.allergies == [.sut])
    }

    @Test("Saved AI recipes sync like other records")
    func savedRecipesDiff() {
        let recipe = Recipe(
            id: "ai-1", title: "Omlet", summary: "", category: .kahvalti, cookingTimeMinutes: 10,
            difficulty: .easy, servings: 1, ingredients: [RecipeIngredient(name: "yumurta")],
            steps: [RecipeStep(instruction: "Pişir")], isAiGenerated: true
        )
        let saved = SavedRecipe(recipe: recipe, createdAt: t0)
        let changes = KitchenChanges.between(.empty, KitchenSnapshot.empty.with(savedRecipes: [saved]))
        #expect(changes.savedRecipes.upserts == [saved])
        #expect(!changes.isEmpty)
    }

    @Test("Preference edits keep unrelated fields")
    func withKeepsFields() {
        let prefs = UserPreferences(allergies: [.gluten], dislikedIngredients: ["bamya"], defaultServings: 4, favoriteRecipeIds: ["menemen"])
        let updated = prefs.with(allergies: [])
        #expect(updated.favoriteRecipeIds == ["menemen"])
        #expect(updated.dislikedIngredients == ["bamya"])
        #expect(updated.defaultServings == 4)
    }
}
