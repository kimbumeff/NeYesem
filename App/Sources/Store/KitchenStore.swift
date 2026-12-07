import Foundation
import NeYesemCore
import Observation
import os

/// Single source of truth for the user's kitchen. Every change produces a new snapshot via the pure
/// NeYesemCore functions and goes through `commit`, which saves it on device and pushes the diff to
/// the cloud when the user is signed in.
@MainActor
@Observable
final class KitchenStore {
    private(set) var inventory: [InventoryItem] = []
    private(set) var shopping: [ShoppingItem] = []
    private(set) var preferences: UserPreferences = .empty
    private(set) var recipes: [Recipe] = []
    private(set) var syncStatus: SyncStatus = .off
    /// Human-readable problem to show in UI; never a raw error.
    var userMessage: String?

    private let persistence: any KitchenPersistence
    private let matcher = RecipeMatcher()
    private let now: () -> Date
    private let logger = Logger(subsystem: "com.neyesem.app", category: "KitchenStore")
    private var cloud: (any KitchenCloudSync)?
    /// Bumped on every connect/disconnect so a slow, outdated connect attempt cannot win.
    private var cloudGeneration = 0

    init(persistence: any KitchenPersistence, now: @escaping () -> Date = Date.init) {
        self.persistence = persistence
        self.now = now
        load()
    }

    var snapshot: KitchenSnapshot {
        KitchenSnapshot(inventory: inventory, shopping: shopping, preferences: preferences)
    }

    // MARK: Loading and saving

    private func load() {
        do {
            recipes = try RecipeCatalog.loadBundled()
        } catch {
            logger.error("Recipe catalog failed: \(String(describing: error), privacy: .public)")
            userMessage = "Tarifler şu anda yüklenemedi. Uygulamayı yeniden başlatmayı dene."
        }
        do {
            replaceState(with: try persistence.load())
        } catch {
            logger.error("Kitchen load failed: \(String(describing: error), privacy: .public)")
            userMessage = "Kayıtlı verilerin okunamadı. Yeni eklediklerin güvenle kaydedilecek."
        }
    }

    private func replaceState(with snapshot: KitchenSnapshot) {
        inventory = snapshot.inventory
        shopping = snapshot.shopping
        preferences = snapshot.preferences
    }

    private func persistLocally() {
        do {
            try persistence.save(snapshot)
        } catch {
            logger.error("Kitchen save failed: \(String(describing: error), privacy: .public)")
            userMessage = "Değişiklik kaydedilemedi. Lütfen tekrar dene."
        }
    }

    /// The only path for user edits: update state, save on device, push the diff to the cloud.
    private func commit(
        inventory newInventory: [InventoryItem]? = nil,
        shopping newShopping: [ShoppingItem]? = nil,
        preferences newPreferences: UserPreferences? = nil
    ) {
        let next = KitchenSnapshot(
            inventory: newInventory ?? inventory,
            shopping: newShopping ?? shopping,
            preferences: newPreferences ?? preferences
        )
        let changes = KitchenChanges.between(snapshot, next)
        guard !changes.isEmpty else { return }
        replaceState(with: next)
        persistLocally()
        guard let cloud else { return }
        do {
            try cloud.push(changes)
        } catch {
            cloudFailed(error)
        }
    }

    // MARK: Cloud sync

    /// Signs this device into the user's cloud copy: merges device and cloud data, uploads what the
    /// cloud is missing, then follows live changes from other devices.
    func connectCloud(_ newCloud: any KitchenCloudSync) async {
        stopCloud()
        let generation = cloudGeneration
        syncStatus = .connecting
        do {
            let remote = try await newCloud.fetch()
            guard generation == cloudGeneration else { return }
            let merged = SnapshotMerger.merge(local: snapshot, remote: remote)
            try newCloud.push(KitchenChanges.between(remote, merged))
            replaceState(with: merged)
            persistLocally()
            cloud = newCloud
            newCloud.startListening(
                onUpdate: { [weak self] update in self?.applyRemote(update, generation: generation) },
                onError: { [weak self] error in self?.cloudFailed(error) }
            )
            syncStatus = .on
        } catch {
            guard generation == cloudGeneration else { return }
            logger.error("Cloud connect failed: \(String(describing: error), privacy: .public)")
            syncStatus = .failed
            userMessage = "Bulut senkronu başlatılamadı. Verilerin bu cihazda güvende; bağlantın olunca tekrar dene."
        }
    }

    /// Stops syncing. On sign-out the device copy is cleared: it belongs to the account, which
    /// keeps it in the cloud, and the next person signing in on this device must not inherit it.
    /// If the device never finished syncing, its data is kept: it may not exist in the cloud yet.
    func disconnectCloud(clearingLocalData: Bool) {
        let wasSynced = syncStatus == .on
        stopCloud()
        syncStatus = .off
        if clearingLocalData, wasSynced {
            replaceState(with: .empty)
            persistLocally()
        }
    }

    private func stopCloud() {
        cloudGeneration += 1
        cloud?.stopListening()
        cloud = nil
    }

    private func applyRemote(_ update: CloudUpdate, generation: Int) {
        guard generation == cloudGeneration else { return }
        switch update {
        case let .inventory(items): inventory = items
        case let .shopping(items): shopping = items
        case let .preferences(value): preferences = value
        }
        persistLocally()
    }

    private func cloudFailed(_ error: Error) {
        logger.error("Cloud sync error: \(String(describing: error), privacy: .public)")
        syncStatus = .failed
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
        commit(inventory: InventoryMerger.adding(item, to: inventory, at: date))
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
        commit(inventory: inventory.map { $0.id == item.id ? updated : $0 })
    }

    func removeInventory(ids: Set<UUID>) {
        commit(inventory: inventory.filter { !ids.contains($0.id) })
    }

    // MARK: Shopping

    func addShopping(text: String) {
        commit(shopping: ShoppingListBuilder.addingManual(text, to: shopping, at: now()))
    }

    /// Returns how many items were newly added.
    @discardableResult
    func addMissingToShopping(_ match: RecipeMatch) -> Int {
        let before = shopping.count
        commit(shopping: ShoppingListBuilder.addingMissing(of: match, to: shopping, at: now()))
        return shopping.count - before
    }

    func toggleShopping(_ item: ShoppingItem) {
        let date = now()
        commit(shopping: shopping.map { $0.id == item.id ? $0.toggled(at: date) : $0 })
    }

    func removeShopping(ids: Set<UUID>) {
        commit(shopping: shopping.filter { !ids.contains($0.id) })
    }

    /// Moves purchased items into the pantry and removes them from the list.
    func moveToInventory(_ items: [ShoppingItem]) {
        let date = now()
        let newInventory = items.reduce(inventory) { current, shoppingItem in
            InventoryMerger.adding(ShoppingListBuilder.inventoryItem(from: shoppingItem, at: date), to: current, at: date)
        }
        let movedIds = Set(items.map(\.id))
        commit(inventory: newInventory, shopping: shopping.filter { !movedIds.contains($0.id) })
    }

    var purchasedItems: [ShoppingItem] { shopping.filter(\.isChecked) }

    // MARK: Preferences

    func setAllergy(_ allergen: Allergen, enabled: Bool) {
        var allergies = preferences.allergies
        if enabled { allergies.insert(allergen) } else { allergies.remove(allergen) }
        commit(preferences: UserPreferences(
            allergies: allergies,
            dislikedIngredients: preferences.dislikedIngredients,
            defaultServings: preferences.defaultServings
        ))
    }

    func addDisliked(_ name: String) {
        let normalized = TextNormalizer.normalizeIngredient(name)
        guard !normalized.isEmpty, !preferences.dislikedIngredients.contains(normalized) else { return }
        commit(preferences: UserPreferences(
            allergies: preferences.allergies,
            dislikedIngredients: preferences.dislikedIngredients + [normalized],
            defaultServings: preferences.defaultServings
        ))
    }

    func removeDisliked(_ name: String) {
        commit(preferences: UserPreferences(
            allergies: preferences.allergies,
            dislikedIngredients: preferences.dislikedIngredients.filter { $0 != name },
            defaultServings: preferences.defaultServings
        ))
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
