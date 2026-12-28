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
    private(set) var savedRecipes: [SavedRecipe] = []
    private(set) var recipes: [Recipe] = []
    /// "Pişirdiklerim", newest first. Kept on this device only (not part of the synced snapshot).
    private(set) var cookLog: [CookLogEntry] = []
    /// Purchases and monthly used-up / wasted counts. Device only, never synced.
    private(set) var habits: PantryHabits = .empty
    /// "Beğendim" / "Beğenmedim" per recipe id, from the cook sheet. Device only, never synced.
    private(set) var ratings: [String: RecipeRating] = [:]
    private(set) var syncStatus: SyncStatus = .off
    /// Human-readable problem to show in UI; never a raw error.
    var userMessage: String?

    private let persistence: any KitchenPersistence
    private let matcher = RecipeMatcher()
    private let now: () -> Date
    private let logger = Logger(subsystem: "com.neyesem.app", category: "KitchenStore")
    private let defaults: UserDefaults
    private var cloud: (any KitchenCloudSync)?
    /// Identifies the cloud copy we are attached to (user or household), for the last-sync marker.
    private var cloudKey: String?
    /// True once this device's data has been merged into a cloud copy in this session.
    private var hasMergedWithCloud = false
    /// Bumped on every connect/disconnect so a slow, outdated connect attempt cannot win.
    private var cloudGeneration = 0
    private var writes = KitchenWriteBarrier()
    /// Records deleted on this device, with when (saved with the kitchen, never uploaded): the
    /// next merge with the cloud copy keeps them deleted even if the deletion was made offline.
    private var deletions: [UUID: Date] = [:]
    /// Tombstones older than this have long reached the cloud and are dropped after a merge.
    private static let tombstoneLifetime: TimeInterval = 60 * 24 * 60 * 60

    init(persistence: any KitchenPersistence, defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.persistence = persistence
        self.defaults = defaults
        self.now = now
        load()
        habits = Self.loadHabits(from: defaults)
        ratings = RecipeRatingStorage.decode(defaults.data(forKey: Self.ratingsKey))
    }

    // MARK: Habits (device only)

    private static let habitsKey = "kitchen.habits.v1"

    private static func loadHabits(from defaults: UserDefaults) -> PantryHabits {
        guard let data = defaults.data(forKey: habitsKey),
              let value = try? JSONDecoder().decode(PantryHabits.self, from: data) else { return .empty }
        return value
    }

    private func updateHabits(_ change: (PantryHabits) -> PantryHabits) {
        habits = change(habits)
        if let data = try? JSONEncoder().encode(habits) { defaults.set(data, forKey: Self.habitsKey) }
    }

    /// Products bought often that are neither on the list nor in the pantry.
    var frequentPurchases: [PantryHabits.Purchase] {
        let present = Set(shopping.filter { !$0.isChecked }.map(\.normalizedName)).union(inventory.map(\.normalizedName))
        return habits.frequentPurchases(excluding: present)
    }

    /// Staples about to run out ("Bitiyor") that are not on the list yet.
    var runningLow: [InventoryItem] {
        let listed = Set(shopping.filter { !$0.isChecked }.map(\.normalizedName))
        return LowStock.runningLow(in: inventory, excluding: listed)
    }

    /// This month's used-up and wasted counts.
    var monthOutcome: PantryHabits.MonthOutcome {
        habits.outcome(at: now(), calendar: freshnessCalendar)
    }

    var snapshot: KitchenSnapshot {
        KitchenSnapshot(
            inventory: inventory,
            shopping: shopping,
            preferences: preferences,
            savedRecipes: savedRecipes,
            deletions: deletions
        )
    }

    // MARK: Loading and saving

    private func load() {
        do {
            recipes = try CatalogPrefetch.shared.recipes()
            // Scan every ingredient name for allergens in the background, so the first allergy
            // tap (onboarding, Profil) only reads the cache instead of stalling the main thread.
            let catalog = recipes
            Task.detached(priority: .utility) { AllergyGuard.prewarm(catalog) }
        } catch {
            logger.error("Recipe catalog failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Tarifler şu anda yüklenemedi. Uygulamayı yeniden başlatmayı dene.")
        }
        do {
            // The catalog just changed, so rank even if the saved kitchen equals the empty default.
            replaceState(with: try persistence.load(), forceRerank: true)
        } catch {
            logger.error("Kitchen load failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Kayıtlı verilerin okunamadı. Verilerini korumak için bu dosyaya kayıt durduruldu.")
            rerank()
        }
        do {
            cookLog = Self.newestFirst(try persistence.loadCookLog())
        } catch {
            // The pantry stays usable; only the history is missing.
            logger.error("Cook log load failed: \(String(describing: error), privacy: .private)")
        }
    }

    /// Matching depends only on the pantry and the recipe list (catalog + saved AI recipes);
    /// allergy/dislike filtering also on preferences. Shopping-list changes need neither.
    private func replaceState(with snapshot: KitchenSnapshot, forceRerank: Bool = false) {
        let needsMatching = forceRerank
            || snapshot.inventory != inventory
            || snapshot.savedRecipes != savedRecipes
        let needsFiltering = needsMatching || snapshot.preferences != preferences
        inventory = snapshot.inventory
        shopping = snapshot.shopping
        preferences = snapshot.preferences
        savedRecipes = snapshot.savedRecipes
        deletions = snapshot.deletions
        if needsMatching {
            rerank()
        } else if needsFiltering {
            refilter()
        }
    }

    @discardableResult
    private func persistLocally(_ candidate: KitchenSnapshot? = nil) -> Bool {
        do {
            try persistence.save(candidate ?? snapshot)
            return true
        } catch {
            logger.error("Kitchen save failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Değişiklik kaydedilemedi. Lütfen tekrar dene.")
            return false
        }
    }

    /// The only path for user edits: update state, save on device, push the diff to the cloud.
    private func commit(
        inventory newInventory: [InventoryItem]? = nil,
        shopping newShopping: [ShoppingItem]? = nil,
        preferences newPreferences: UserPreferences? = nil,
        savedRecipes newSavedRecipes: [SavedRecipe]? = nil
    ) {
        // Whatever disappears here was deleted by the user: remember it for the next cloud merge
        // (old tombstones are dropped so the list stays small).
        let date = now()
        let next = snapshot
            .recordingDeletions(
                into: snapshot.with(
                    inventory: newInventory,
                    shopping: newShopping,
                    preferences: newPreferences,
                    savedRecipes: newSavedRecipes
                ),
                at: date
            )
            .prunedDeletions(before: date.addingTimeInterval(-Self.tombstoneLifetime))
        let changes = KitchenChanges.between(snapshot, next)
        guard !changes.isEmpty else { return }
        guard persistLocally(next) else { return }
        replaceState(with: next)
        enqueue(changes)
    }

    // MARK: Cloud sync

    /// Signs this device into the user's cloud copy: merges device and cloud data, uploads what the
    /// cloud is missing, then follows live changes from other devices.
    /// - Parameter key: stable id of the cloud copy ("user:<uid>" or "household:<id>"). Records this
    ///   device already synced with that copy but which are gone from it were deleted elsewhere.
    func connectCloud(_ newCloud: any KitchenCloudSync, key: String) async {
        stopCloud()
        let generation = cloudGeneration
        syncStatus = .connecting
        do {
            let remote = try await newCloud.fetch()
            guard generation == cloudGeneration else { return }
            let lastSync = defaults.object(forKey: Self.lastSyncKey(key)) as? Date
            let merged = SnapshotMerger.merge(local: snapshot, remote: remote, lastSync: lastSync)
            let saved = merged.prunedDeletions(before: now().addingTimeInterval(-Self.tombstoneLifetime))
            guard persistLocally(saved) else {
                syncStatus = .failed
                return
            }
            replaceState(with: saved)
            cloud = newCloud
            cloudKey = key
            hasMergedWithCloud = true
            enqueue(KitchenChanges.between(remote, merged))
        } catch {
            guard generation == cloudGeneration else { return }
            logger.error("Cloud connect failed: \(String(describing: error), privacy: .private)")
            syncStatus = .failed
            userMessage = String(appLocalized: "Bulut senkronu başlatılamadı. Verilerin bu cihazda güvende; bağlantın olunca tekrar dene.")
        }
    }

    /// Stops syncing. On sign-out the device copy is cleared: it belongs to the account, which
    /// keeps it in the cloud, and the next person signing in on this device must not inherit it.
    /// If the device never finished syncing, its data is kept: it may not exist in the cloud yet.
    /// A failed sync counts as unfinished: a rejected write may never have reached the cloud, and
    /// the sign-out dialog promises to keep the data in that case.
    func disconnectCloud(clearingLocalData: Bool) {
        let wasSynced = hasMergedWithCloud && syncStatus == .on
        stopCloud()
        syncStatus = .off
        if clearingLocalData, wasSynced {
            clearLocalData()
        }
    }

    /// Drops this device's kitchen before attaching to a different one (joining or leaving a
    /// household without moving the pantry). Personal preferences stay.
    func discardLocalKitchen() -> Bool {
        stopCloud()
        let cleared = KitchenSnapshot(inventory: [], shopping: [], preferences: preferences, savedRecipes: [])
        guard persistLocally(cleared) else {
            syncStatus = .failed
            return false
        }
        syncStatus = .off
        replaceState(with: cleared)
        return true
    }

    /// Removes everything stored on this device (after sign-out or account deletion).
    func clearLocalData() {
        hasMergedWithCloud = false
        updateHabits { _ in .empty }
        replaceState(with: .empty)
        persistLocally()
        // The history belongs to the same person as the pantry: never hand it to the next user.
        replaceCookLog(with: [])
    }

    /// Reconnect after a failed start (offline launch, expired session) when the app becomes active.
    var needsCloudRetry: Bool { syncStatus == .failed || (syncStatus == .off && cloud == nil && hasMergedWithCloud) }

    private func enqueue(_ changes: KitchenChanges) {
        guard let cloud else { return }
        if writes.outstanding == 0 {
            cloudGeneration += 1
            cloud.stopListening()
        }
        writes.begin()
        let ticket = writes.generation
        syncStatus = .connecting
        do {
            try cloud.push(changes) { [weak self] error in
                guard let self, ticket == self.writes.generation else { return }
                if let error {
                    self.cloudFailed(error)
                } else if self.writes.accepted(ticket) {
                    self.listenAfterConfirmation()
                }
            }
        } catch {
            cloudFailed(error)
        }
    }

    private func listenAfterConfirmation() {
        guard let cloud else { return }
        let generation = cloudGeneration
        markSynced()
        cloud.startListening(
            onUpdate: { [weak self] update in self?.applyRemote(update, generation: generation) },
            onError: { [weak self] error in
                guard let self, generation == self.cloudGeneration else { return }
                self.cloudFailed(error)
            }
        )
        syncStatus = .on
    }

    private func stopCloud() {
        writes.invalidate()
        cloudGeneration += 1
        cloud?.stopListening()
        cloud = nil
        cloudKey = nil
    }

    private func markSynced() {
        guard let cloudKey else { return }
        defaults.set(now(), forKey: Self.lastSyncKey(cloudKey))
    }

    private static func lastSyncKey(_ key: String) -> String { "kitchen.lastSync.\(key)" }

    private func applyRemote(_ update: CloudUpdate, generation: Int) {
        guard generation == cloudGeneration else { return }
        // Publish only a durable snapshot. Otherwise the next local edit could
        // silently commit a cloud change that failed its first disk write.
        let next: KitchenSnapshot
        switch update {
        case let .inventory(items):
            next = snapshot.with(inventory: items.sorted { $0.createdAt < $1.createdAt })
        case let .shopping(items):
            next = snapshot.with(shopping: items.sorted { $0.createdAt < $1.createdAt })
        case let .preferences(value):
            next = snapshot.with(preferences: value)
        case let .savedRecipes(items):
            next = snapshot.with(savedRecipes: items.sorted { $0.createdAt < $1.createdAt })
        }
        guard persistLocally(next) else {
            stopCloud()
            syncStatus = .failed
            return
        }
        replaceState(with: next)
        markSynced()
    }

    /// Keep the persisted device copy intact when a batch fails or is rolled back.
    private func cloudFailed(_ error: Error) {
        stopCloud()
        logger.error("Cloud sync error: \(String(describing: error), privacy: .private)")
        if syncStatus != .failed {
            userMessage = String(appLocalized: "Son değişikliğin buluta kaydedilemedi. Bağlantını kontrol edip tekrar dene; sorun sürerse Profil'deki hesap bölümüne bak.")
        }
        syncStatus = .failed
    }

    // MARK: Recipes

    /// Catalog recipes plus the user's saved AI recipes.
    var allRecipes: [Recipe] {
        recipes + savedRecipes.map(\.recipe)
    }

    /// Cached: recomputed only when pantry, recipes or preferences change, not on every render.
    private(set) var rankedMatches: [RecipeMatch] = []
    /// `rankedMatches` without recipes that conflict with the user's allergies or dislikes.
    private(set) var safeMatches: [RecipeMatch] = []
    /// Safe recipes the user can cook right now.
    private(set) var cookableNow: [RecipeMatch] = []

    private func rerank() {
        rankedMatches = matcher.rank(allRecipes, inventory: inventory)
        refilter()
    }

    /// Re-applies allergy/dislike filtering to the cached `rankedMatches` (preferences changed).
    private func refilter() {
        safeMatches = RecipeFilter().apply(rankedMatches, preferences: preferences)
        cookableNow = safeMatches.filter { $0.tier == .canCookNow }
    }

    func match(for recipe: Recipe) -> RecipeMatch {
        matcher.match(recipe, inventory: inventory)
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

    // MARK: Freshness

    /// Calendar used for expiry estimates and "N gün kaldı" (device time zone).
    private var freshnessCalendar: Calendar { Calendar.current }

    /// Items expiring within two days (today and passed included), soonest first.
    var expiringSoon: [InventoryItem] {
        ShelfLife.expiringSoon(inventory, now: now(), calendar: freshnessCalendar)
    }

    /// Expiry shown for an item: its own date, or an estimate for older data; nil when unknown.
    func expiry(of item: InventoryItem) -> Date? {
        ShelfLife.displayedExpiry(for: item, calendar: freshnessCalendar)
    }

    /// Calendar days until the item expires (negative once passed); nil when unknown.
    func daysLeft(_ item: InventoryItem) -> Int? {
        expiry(of: item).map { ShelfLife.daysLeft(until: $0, now: now(), calendar: freshnessCalendar) }
    }

    /// Expiry estimate for a product added now, e.g. to prefill the editor's date picker.
    func estimatedExpiry(name: String, storage: StorageLocation?, category: FoodCategory?, addedAt: Date? = nil) -> Date? {
        ShelfLife.estimatedExpiry(
            for: name,
            addedAt: addedAt ?? now(),
            storage: storage,
            category: category,
            calendar: freshnessCalendar
        )
    }

    /// Adds with freshness: new products get an estimated expiry, restocks keep the earlier one.
    private func adding(_ item: InventoryItem, to items: [InventoryItem], at date: Date) -> [InventoryItem] {
        ShelfLife.adding(item, to: items, at: date, calendar: freshnessCalendar)
    }

    // MARK: Inventory

    /// - Parameters:
    ///   - expiresAt: a date the user picked; estimated with `ShelfLife` when nil.
    ///   - storage: where it is kept; the product's usual place when nil.
    ///   - noExpiry: the user picked "Tarih yok": no date is estimated.
    func addInventory(
        name: String,
        quantity: Double?,
        unit: MeasureUnit?,
        category: FoodCategory,
        expiresAt: Date? = nil,
        storage: StorageLocation? = nil,
        noExpiry: Bool = false
    ) {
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
            updatedAt: date,
            expiresAt: expiresAt,
            storage: storage,
            noExpiry: noExpiry
        )
        commit(inventory: adding(item, to: inventory, at: date))
    }

    /// Name, amount and category edit; expiry and storage stay as they are.
    func updateInventory(_ item: InventoryItem, name: String, quantity: Double?, unit: MeasureUnit?, category: FoodCategory) {
        let current = inventory.first { $0.id == item.id } ?? item
        updateInventory(
            item, name: name, quantity: quantity, unit: unit, category: category,
            expiresAt: current.expiresAt, storage: current.storage, noExpiry: current.noExpiry
        )
    }

    /// Full edit from the item sheet, including expiry date and storage place (both may be nil).
    func updateInventory(
        _ item: InventoryItem,
        name: String,
        quantity: Double?,
        unit: MeasureUnit?,
        category: FoodCategory,
        expiresAt: Date?,
        storage: StorageLocation?,
        noExpiry: Bool = false
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let date = now()
        let updated = item
            .updating(
                displayName: TextNormalizer.capitalizedTurkish(trimmed),
                quantity: quantity,
                unit: quantity == nil ? nil : unit,
                category: category,
                at: date
            )
            .withFreshness(expiresAt: expiresAt, storage: storage, noExpiry: noExpiry, at: date)
        commit(inventory: inventory.map { $0.id == item.id ? updated : $0 })
    }

    /// "Dondur": into the freezer, with the freezer's shelf life counted from today.
    /// A "Tarih yok" item moves to the freezer and keeps having no date.
    func freeze(_ item: InventoryItem) {
        freeze([item])
    }

    /// Bulk "Dondur": one commit (one save, one cloud push, one re-rank) for all of them.
    func freeze(_ items: [InventoryItem]) {
        let ids = Set(items.map(\.id))
        guard !ids.isEmpty else { return }
        let date = now()
        commit(inventory: inventory.map { current in
            guard ids.contains(current.id), current.storage != .dondurucu else { return current }
            if current.noExpiry {
                return current.withFreshness(expiresAt: nil, storage: .dondurucu, noExpiry: true, at: date)
            }
            let expiry = ShelfLife.expiryAfterFreezing(current, now: date, calendar: freshnessCalendar)
            return current.withFreshness(expiresAt: expiry ?? current.expiresAt, storage: .dondurucu, at: date)
        })
    }

    /// "Açtım": opened packs (süt, salça, ton balığı …) keep only a few days from today.
    /// Returns false when opening does not change this product's date.
    @discardableResult
    func markOpened(_ item: InventoryItem) -> Bool {
        let current = inventory.first { $0.id == item.id } ?? item
        let date = now()
        guard !current.noExpiry,
              let expiry = ShelfLife.expiryAfterOpening(current, now: date, calendar: freshnessCalendar) else { return false }
        let opened = current.withFreshness(expiresAt: expiry, storage: current.storage, at: date)
        commit(inventory: inventory.map { $0.id == item.id ? opened : $0 })
        return true
    }

    /// "Bitti mi? → Dolabımdan çıkar": the item was eaten up, not thrown away.
    func markUsedUp(_ item: InventoryItem) {
        let date = now()
        updateHabits { $0.recordingUsedUp(1, at: date, calendar: freshnessCalendar) }
        removeInventory(ids: [item.id], countsWaste: false)
    }

    /// Undo of a removal: the same item (same id, so its tombstone goes away) with everything it
    /// had, "Tarih yok" included. A removal that was counted as wasted is taken back too.
    func restoreRemoved(_ item: InventoryItem) {
        guard !inventory.contains(where: { $0.id == item.id }) else { return }
        let date = now()
        if (daysLeft(item) ?? 0) < 0 {
            updateHabits { $0.removingWasted(1, at: date, calendar: freshnessCalendar) }
        }
        let restored = item.withFreshness(expiresAt: item.expiresAt, storage: item.storage, noExpiry: item.noExpiry, at: date)
        commit(inventory: inventory + [restored])
    }

    /// Removing an item whose date has passed counts as wasted (device-only stats).
    func removeInventory(ids: Set<UUID>, countsWaste: Bool = true) {
        if countsWaste {
            let wasted = inventory.filter { ids.contains($0.id) && (daysLeft($0) ?? 0) < 0 }.count
            if wasted > 0 {
                let date = now()
                updateHabits { $0.recordingWasted(wasted, at: date, calendar: freshnessCalendar) }
            }
        }
        commit(inventory: inventory.filter { !ids.contains($0.id) })
    }

    /// Adds everything picked on the quick-add screen in one save. Each product merges with an
    /// existing pantry entry exactly like `addInventory`. Returns how many products were added.
    @discardableResult
    func addInventoryBatch(_ additions: [PantryAddition]) -> Int {
        let date = now()
        let items: [InventoryItem] = additions.compactMap { addition -> InventoryItem? in
            let trimmed = addition.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, addition.quantity > 0, addition.quantity.isFinite else { return nil }
            return InventoryItem(
                normalizedName: TextNormalizer.normalizeIngredient(trimmed),
                displayName: TextNormalizer.capitalizedTurkish(trimmed),
                quantity: addition.quantity,
                unit: addition.unit,
                category: addition.category,
                source: .manual,
                createdAt: date,
                updatedAt: date
            )
        }
        guard !items.isEmpty else { return 0 }
        let newInventory = items.reduce(inventory) { current, item in
            adding(item, to: current, at: date)
        }
        commit(inventory: newInventory)
        return items.count
    }

    /// Sets an item's amount from the pantry's inline −/+ controls. Name, category and "waiting
    /// since" stay as they are. Zero (or less) removes the item: it ran out.
    func setInventoryAmount(_ item: InventoryItem, quantity: Double, unit: MeasureUnit) {
        guard let current = inventory.first(where: { $0.id == item.id }) else { return }
        guard quantity > 0, quantity.isFinite else {
            let date = now()
            updateHabits { $0.recordingUsedUp(1, at: date, calendar: freshnessCalendar) }
            removeInventory(ids: [current.id], countsWaste: false)
            return
        }
        let updated = current.withAmount(quantity, unit: unit, at: now())
        commit(inventory: inventory.map { $0.id == current.id ? updated : $0 })
    }

    // MARK: Cooking

    /// "Dolaptan düş": applies a reviewed deduction plan, records the dish in "Pişirdiklerim"
    /// and syncs the pantry change like any other edit.
    /// - Parameter manualRemaining: amounts the user set for the plan's manual checks
    ///   (item id → what is left in the item's unit; 0 = used up).
    func applyCook(_ plan: CookDeductionPlan, recipe: Recipe, servings: Int, manualRemaining: [UUID: Double] = [:]) {
        let date = now()
        let newInventory = plan.applied(to: inventory, at: date, manualRemaining: manualRemaining)
        let usedUp = inventory.count - newInventory.count
        if usedUp > 0 {
            updateHabits { $0.recordingUsedUp(usedUp, at: date, calendar: freshnessCalendar) }
        }
        appendCookLog(CookLogEntry(recipe: recipe, servings: servings, cookedAt: date))
        commit(inventory: newInventory)
    }

    /// Records a cooked dish without touching the pantry.
    func logCooked(_ recipe: Recipe, servings: Int) {
        appendCookLog(CookLogEntry(recipe: recipe, servings: servings, cookedAt: now()))
    }

    func removeCookLogEntries(ids: Set<UUID>) {
        replaceCookLog(with: cookLog.filter { !ids.contains($0.id) })
    }

    /// The log is capped so the history file stays small.
    static let cookLogLimit = 500

    private func appendCookLog(_ entry: CookLogEntry) {
        replaceCookLog(with: [entry] + cookLog)
    }

    private func replaceCookLog(with entries: [CookLogEntry]) {
        let next = Array(Self.newestFirst(entries).prefix(Self.cookLogLimit))
        guard next != cookLog else { return }
        cookLog = next
        do {
            try persistence.saveCookLog(next)
        } catch {
            logger.error("Cook log save failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Pişirdiklerin kaydedilemedi. Lütfen tekrar dene.")
        }
    }

    private static func newestFirst(_ entries: [CookLogEntry]) -> [CookLogEntry] {
        entries.sorted { $0.cookedAt > $1.cookedAt }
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
        updateHabits { $0.recordingPurchases(items.map { (normalizedName: $0.normalizedName, displayName: $0.displayName) }) }
        let newInventory = items.reduce(inventory) { current, shoppingItem in
            adding(ShoppingListBuilder.inventoryItem(from: shoppingItem, at: date), to: current, at: date)
        }
        let movedIds = Set(items.map(\.id))
        commit(inventory: newInventory, shopping: shopping.filter { !movedIds.contains($0.id) })
    }

    var purchasedItems: [ShoppingItem] { shopping.filter(\.isChecked) }

    // MARK: Preferences

    func setAllergy(_ allergen: Allergen, enabled: Bool) {
        var allergies = preferences.allergies
        if enabled { allergies.insert(allergen) } else { allergies.remove(allergen) }
        commit(preferences: preferences.with(allergies: allergies))
    }

    func addDisliked(_ name: String) {
        let normalized = TextNormalizer.normalizeIngredient(name)
        guard !normalized.isEmpty, !preferences.dislikedIngredients.contains(normalized) else { return }
        commit(preferences: preferences.with(dislikedIngredients: preferences.dislikedIngredients + [normalized]))
    }

    func removeDisliked(_ name: String) {
        commit(preferences: preferences.with(dislikedIngredients: preferences.dislikedIngredients.filter { $0 != name }))
    }

    func setDefaultServings(_ servings: Int) {
        commit(preferences: preferences.with(defaultServings: min(max(servings, 1), 12)))
    }

    // MARK: Favorites

    func isFavorite(_ recipe: Recipe) -> Bool {
        preferences.favoriteRecipeIds.contains(recipe.id)
    }

    func toggleFavorite(_ recipe: Recipe) {
        let ids = preferences.favoriteRecipeIds
        let updated = ids.contains(recipe.id) ? ids.filter { $0 != recipe.id } : ids + [recipe.id]
        commit(preferences: preferences.with(favoriteRecipeIds: updated))
    }

    var favoriteMatches: [RecipeMatch] {
        safeMatches.filter { preferences.favoriteRecipeIds.contains($0.recipe.id) }
    }

    // MARK: Ratings (device only)

    private static let ratingsKey = "kitchen.ratings.v1"

    func rating(for recipe: Recipe) -> RecipeRating? {
        ratings[recipe.id]
    }

    /// Sets or clears (`nil`) the user's verdict on a recipe.
    func rate(_ recipe: Recipe, _ rating: RecipeRating?) {
        var next = ratings
        next[recipe.id] = rating
        guard next != ratings else { return }
        ratings = next
        defaults.set(RecipeRatingStorage.encode(next), forKey: Self.ratingsKey)
    }

    /// "En çok beğendiklerin": liked recipes that are still safe for the user's allergies.
    func mostLikedMatches(limit: Int = 10) -> [RecipeMatch] {
        let byId = Dictionary(safeMatches.map { ($0.recipe.id, $0) }, uniquingKeysWith: { first, _ in first })
        return RecipeRatingRanking.mostLiked(
            ratings: ratings,
            cookLog: cookLog,
            recipes: safeMatches.map(\.recipe),
            limit: limit
        )
        .compactMap { byId[$0.id] }
    }

    // MARK: AI results

    /// Adds items the user confirmed on the scan review screen. Never called with unreviewed AI output.
    func addScannedItems(_ items: [ScannedItem]) {
        let date = now()
        let newInventory = items.reduce(inventory) { current, scanned in
            let item = InventoryItem(
                normalizedName: TextNormalizer.normalizeIngredient(scanned.normalizedName),
                displayName: TextNormalizer.capitalizedTurkish(scanned.displayName),
                quantity: scanned.quantity,
                unit: scanned.quantity == nil ? nil : scanned.unit,
                category: scanned.category,
                brand: scanned.brand,
                source: .photoScan,
                createdAt: date,
                updatedAt: date
            )
            return adding(item, to: current, at: date)
        }
        commit(inventory: newInventory)
    }

    func isSaved(_ recipe: Recipe) -> Bool {
        savedRecipes.contains { $0.recipe.id == recipe.id }
    }

    /// Keeps an AI Chef recipe so it shows up in Tarifler and can be cooked again.
    func saveAIRecipe(_ recipe: Recipe) {
        guard !isSaved(recipe) else { return }
        commit(savedRecipes: savedRecipes + [SavedRecipe(recipe: recipe, createdAt: now())])
    }

    func removeSavedRecipe(_ recipe: Recipe) {
        commit(
            preferences: preferences.with(favoriteRecipeIds: preferences.favoriteRecipeIds.filter { $0 != recipe.id }),
            savedRecipes: savedRecipes.filter { $0.recipe.id != recipe.id }
        )
    }
}

/// One product picked on the quick-add screen, with the amount the user stepped to.
struct PantryAddition: Hashable, Sendable {
    let name: String
    let quantity: Double
    let unit: MeasureUnit
    let category: FoodCategory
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
            ("tereyağı", 80, .gram), ("tuz", nil, nil), ("makarna", 500, .gram),
            ("yoğurt", nil, nil), ("sarımsak", nil, nil), ("pul biber", nil, nil)
        ]
        // Yoğurt goes off tomorrow so "Yakında bozulacaklar" always has content in UI tests;
        // 80 g tereyağı is under its staple minimum, so "Bitiyor" / "azalıyor" show too.
        let tomorrow = Date(timeIntervalSinceNow: 24 * 3600)
        let items = seed.enumerated().map { index, entry in
            ShelfLife.stamped(InventoryItem(
                normalizedName: entry.0,
                displayName: TextNormalizer.capitalizedTurkish(entry.0),
                quantity: entry.1,
                unit: entry.2,
                category: CategoryGuesser.guess(entry.0),
                source: .manual,
                createdAt: base.addingTimeInterval(Double(index) * 3600),
                updatedAt: base,
                expiresAt: entry.0 == "yoğurt" ? tomorrow : nil
            ), calendar: .current)
        }
        let snapshot = KitchenSnapshot(inventory: items, shopping: [], preferences: .empty)
        // Fresh defaults per launch: ratings and habits from an earlier test run on the same
        // simulator must not leak in (a leftover "Beğendim" would flip to unliked on tap).
        let suite = "neyesem.uitests.kitchen"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return KitchenStore(persistence: InMemoryKitchenPersistence(snapshot), defaults: defaults)
    }
}
