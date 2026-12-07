import Foundation
import NeYesemCore
import Observation
import os

/// Single source of truth for the user's kitchen. All mutations replace state with new values
/// produced by the pure NeYesemCore functions, then persist.
@MainActor
@Observable
final class KitchenStore {
    private(set) var inventory: [InventoryItem] = []
    private(set) var shopping: [ShoppingItem] = []
    private(set) var preferences: UserPreferences = .empty
    private(set) var recipes: [Recipe] = []
    /// Human-readable problem to show in UI; never a raw error.
    var userMessage: String?

    private let persistence: any KitchenPersistence
    private let matcher = RecipeMatcher()
    private let now: () -> Date
    private let logger = Logger(subsystem: "com.neyesem.app", category: "KitchenStore")

    init(persistence: any KitchenPersistence, now: @escaping () -> Date = Date.init) {
        self.persistence = persistence
        self.now = now
        load()
    }

    // MARK: Loading

    private func load() {
        do {
            recipes = try RecipeCatalog.loadBundled()
        } catch {
            logger.error("Recipe catalog failed: \(String(describing: error), privacy: .public)")
            userMessage = "Tarifler şu anda yüklenemedi. Uygulamayı yeniden başlatmayı dene."
        }
        do {
            let snapshot = try persistence.load()
            inventory = snapshot.inventory
            shopping = snapshot.shopping
            preferences = snapshot.preferences
        } catch {
            logger.error("Kitchen load failed: \(String(describing: error), privacy: .public)")
            userMessage = "Kayıtlı verilerin okunamadı. Yeni eklediklerin güvenle kaydedilecek."
        }
    }

    private func persist() {
        do {
            try persistence.save(KitchenSnapshot(inventory: inventory, shopping: shopping, preferences: preferences))
        } catch {
            logger.error("Kitchen save failed: \(String(describing: error), privacy: .public)")
            userMessage = "Değişiklik kaydedilemedi. Lütfen tekrar dene."
        }
    }

    // MARK: Recipes

    var rankedMatches: [RecipeMatch] {
        matcher.rank(recipes, inventory: inventory)
    }

    func match(for recipe: Recipe) -> RecipeMatch {
        matcher.match(recipe, inventory: inventory)
    }

    /// Safe recipes the user can cook right now (respects allergies).
    var cookableNow: [RecipeMatch] {
        RecipeFilter().apply(rankedMatches, preferences: preferences).filter { $0.tier == .canCookNow }
    }

    /// Perishable items waiting longest in the pantry ("Bunları Bitirelim").
    /// Staples like salt or pasta are excluded — they are not at risk of going to waste.
    var waitingItems: [InventoryItem] {
        inventory
            .filter { Self.perishableCategories.contains($0.category) }
            .sorted { $0.createdAt < $1.createdAt }
            .prefix(6)
            .map { $0 }
    }

    static let perishableCategories: Set<FoodCategory> = [
        .sebzeMeyve, .sutUrunleri, .etTavuk, .balikDeniz, .kahvaltilik, .firin
    ]

    func daysInPantry(_ item: InventoryItem) -> Int {
        Calendar.current.dateComponents([.day], from: item.createdAt, to: now()).day ?? 0
    }

    // MARK: Inventory

    func addInventory(name: String, quantity: Double?, unit: MeasureUnit?, category: FoodCategory) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let date = now()
        let item = InventoryItem(
            normalizedName: TextNormalizer.normalizeIngredient(trimmed),
            displayName: TextNormalizer.capitalizedTurkish(trimmed),
            quantity: quantity,
            unit: quantity == nil ? nil : unit,
            category: category,
            source: .manual,
            createdAt: date,
            updatedAt: date
        )
        inventory = InventoryMerger.adding(item, to: inventory, at: date)
        persist()
    }

    func updateInventory(_ item: InventoryItem, name: String, quantity: Double?, unit: MeasureUnit?, category: FoodCategory) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let updated = item.updating(
            displayName: TextNormalizer.capitalizedTurkish(trimmed),
            quantity: quantity,
            unit: quantity == nil ? nil : unit,
            category: category,
            at: now()
        )
        inventory = inventory.map { $0.id == item.id ? updated : $0 }
        persist()
    }

    func removeInventory(ids: Set<UUID>) {
        inventory = inventory.filter { !ids.contains($0.id) }
        persist()
    }

    // MARK: Shopping

    func addShopping(text: String) {
        shopping = ShoppingListBuilder.addingManual(text, to: shopping, at: now())
        persist()
    }

    /// Returns how many items were newly added.
    @discardableResult
    func addMissingToShopping(_ match: RecipeMatch) -> Int {
        let before = shopping.count
        shopping = ShoppingListBuilder.addingMissing(of: match, to: shopping, at: now())
        persist()
        return shopping.count - before
    }

    func toggleShopping(_ item: ShoppingItem) {
        shopping = shopping.map { $0.id == item.id ? $0.toggled() : $0 }
        persist()
    }

    func removeShopping(ids: Set<UUID>) {
        shopping = shopping.filter { !ids.contains($0.id) }
        persist()
    }

    /// Moves purchased items into the pantry and removes them from the list.
    func moveToInventory(_ items: [ShoppingItem]) {
        let date = now()
        inventory = items.reduce(inventory) { current, shoppingItem in
            InventoryMerger.adding(ShoppingListBuilder.inventoryItem(from: shoppingItem, at: date), to: current, at: date)
        }
        let movedIds = Set(items.map(\.id))
        shopping = shopping.filter { !movedIds.contains($0.id) }
        persist()
    }

    var purchasedItems: [ShoppingItem] { shopping.filter(\.isChecked) }

    // MARK: Preferences

    func setAllergy(_ allergen: Allergen, enabled: Bool) {
        var allergies = preferences.allergies
        if enabled { allergies.insert(allergen) } else { allergies.remove(allergen) }
        preferences = UserPreferences(
            allergies: allergies,
            dislikedIngredients: preferences.dislikedIngredients,
            defaultServings: preferences.defaultServings
        )
        persist()
    }

    func addDisliked(_ name: String) {
        let normalized = TextNormalizer.normalizeIngredient(name)
        guard !normalized.isEmpty, !preferences.dislikedIngredients.contains(normalized) else { return }
        preferences = UserPreferences(
            allergies: preferences.allergies,
            dislikedIngredients: preferences.dislikedIngredients + [normalized],
            defaultServings: preferences.defaultServings
        )
        persist()
    }

    func removeDisliked(_ name: String) {
        preferences = UserPreferences(
            allergies: preferences.allergies,
            dislikedIngredients: preferences.dislikedIngredients.filter { $0 != name },
            defaultServings: preferences.defaultServings
        )
        persist()
    }
}

extension KitchenStore {
    /// Production store backed by a local file, or a seeded in-memory store when UI testing.
    static func makeDefault() -> KitchenStore {
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            return uiTesting()
        }
        return KitchenStore(persistence: FileKitchenPersistence())
    }

    /// Store for UI tests: in-memory, seeded with a small pantry so every screen has content.
    static func uiTesting() -> KitchenStore {
        let base = Date(timeIntervalSinceNow: -5 * 24 * 3600)
        let seed: [(String, Double?, MeasureUnit?)] = [
            ("yumurta", 6, .adet), ("domates", 4, .adet), ("sivri biber", 3, .adet),
            ("tereyağı", 250, .gram), ("tuz", nil, nil), ("makarna", 500, .gram),
            ("yoğurt", nil, nil), ("sarımsak", nil, nil), ("pul biber", nil, nil)
        ]
        let items = seed.enumerated().map { index, entry in
            InventoryItem(
                normalizedName: entry.0,
                displayName: TextNormalizer.capitalizedTurkish(entry.0),
                quantity: entry.1,
                unit: entry.2,
                category: CategoryGuesser.guess(entry.0),
                source: .manual,
                createdAt: base.addingTimeInterval(Double(index) * 3600),
                updatedAt: base
            )
        }
        let snapshot = KitchenSnapshot(inventory: items, shopping: [], preferences: .empty)
        return KitchenStore(persistence: InMemoryKitchenPersistence(snapshot))
    }
}
