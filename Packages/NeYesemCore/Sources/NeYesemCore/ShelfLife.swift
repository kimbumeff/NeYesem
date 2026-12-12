import Foundation

// MARK: - Storage & freshness

/// Where a product is kept. Raw values are safe to persist.
public enum StorageLocation: String, Codable, CaseIterable, Sendable {
    case dolap
    case buzdolabi
    case dondurucu

    public var displayName: String {
        switch self {
        case .dolap: return "Dolap"
        case .buzdolabi: return "Buzdolabı"
        case .dondurucu: return "Dondurucu"
        }
    }
}

/// How close a product is to its estimated expiry.
public enum Freshness: String, CaseIterable, Sendable {
    case taze
    case yakinda
    case bugun
    case gecti

    public var displayName: String {
        switch self {
        case .taze: return "Taze"
        case .yakinda: return "Yakında"
        case .bugun: return "Bugün"
        case .gecti: return "Geçti"
        }
    }
}

/// Estimated shelf life of a product per storage place, in days. `nil` = not typical there.
public struct ShelfLifeRule: Hashable, Sendable {
    public let defaultStorage: StorageLocation
    public let fridgeDays: Int?
    public let pantryDays: Int?
    public let freezerDays: Int?

    public init(defaultStorage: StorageLocation, fridgeDays: Int? = nil, pantryDays: Int? = nil, freezerDays: Int? = nil) {
        self.defaultStorage = defaultStorage
        self.fridgeDays = fridgeDays
        self.pantryDays = pantryDays
        self.freezerDays = freezerDays
    }

    /// Days in `storage`. Missing values fall back conservatively: the fridge never shortens a
    /// shelf-stable product, a fridge product left in the cupboard keeps a third as long, and the
    /// freezer keeps at least `ShelfLife.defaultFreezerDays`.
    public func days(in storage: StorageLocation) -> Int? {
        switch storage {
        case .buzdolabi:
            return fridgeDays ?? pantryDays
        case .dolap:
            return pantryDays ?? fridgeDays.map { max(1, $0 / 3) }
        case .dondurucu:
            if let freezerDays { return freezerDays }
            return max(ShelfLife.defaultFreezerDays, fridgeDays ?? 0, pantryDays ?? 0)
        }
    }
}

// MARK: - Estimation

/// Rough, conservative shelf-life estimates for common Turkish groceries.
/// Lookup: exact canonical name → most specific generic name it is a variety of
/// ("beyaz peynir" → "peynir", "tavuk göğsü" → "tavuk") → food category → unknown.
public enum ShelfLife {
    public static let defaultFreezerDays = 90
    /// Days left at which an item counts as `Freshness.yakinda`.
    public static let soonThresholdDays = 2

    static func fridge(_ days: Int, freezer: Int? = nil) -> ShelfLifeRule {
        ShelfLifeRule(defaultStorage: .buzdolabi, fridgeDays: days, freezerDays: freezer)
    }

    /// Raw meat, poultry and fish: a cupboard is never safe, so "dolap" means today only.
    static func perishable(_ days: Int, freezer: Int) -> ShelfLifeRule {
        ShelfLifeRule(defaultStorage: .buzdolabi, fridgeDays: days, pantryDays: 0, freezerDays: freezer)
    }

    static func pantry(_ days: Int, fridge: Int? = nil, freezer: Int? = nil) -> ShelfLifeRule {
        ShelfLifeRule(defaultStorage: .dolap, fridgeDays: fridge, pantryDays: days, freezerDays: freezer)
    }

    /// Keys are canonical (`normalizeIngredient`d) names.
    static let table: [String: ShelfLifeRule] = {
        var table: [String: ShelfLifeRule] = [:]
        func set(_ rule: ShelfLifeRule, _ names: [String]) {
            for name in names { table[name] = rule }
        }
        // Dairy.
        set(fridge(6, freezer: 90), ["süt"])
        set(fridge(10), ["yoğurt", "kefir", "labne"])
        set(fridge(14), ["süzme yoğurt"])
        set(fridge(7), ["ayran", "krema"])
        set(fridge(5), ["kaymak", "lor"])
        set(fridge(21, freezer: 90), ["peynir", "beyaz peynir"])
        set(fridge(30, freezer: 90), ["kaşar peyniri"])
        set(fridge(30, freezer: 180), ["tereyağı"])
        set(fridge(28), ["yumurta"])
        // Meat, poultry, fish.
        set(perishable(2, freezer: 90), ["kıyma"])
        set(perishable(3, freezer: 180), ["et", "kuşbaşı", "biftek", "bonfile", "pirzola"])
        set(perishable(2, freezer: 180), ["tavuk", "hindi"])
        set(perishable(1, freezer: 90), ["balık", "hamsi", "midye", "istavrit"])
        set(perishable(2, freezer: 90), ["somon", "levrek", "çipura", "karides"])
        set(fridge(30, freezer: 90), ["sucuk", "pastırma"])
        set(fridge(7, freezer: 60), ["salam", "sosis"])
        set(pantry(365), ["ton balığı"])
        // Bakery.
        set(pantry(3, freezer: 90), ["ekmek", "pide"])
        set(pantry(1, freezer: 60), ["simit"])
        set(pantry(7, freezer: 90), ["lavaş", "tortilla"])
        set(fridge(5, freezer: 60), ["yufka"])
        // Vegetables and herbs.
        set(fridge(7), ["domates", "salatalık", "biber", "sivri biber", "karnabahar", "pırasa"])
        set(fridge(5), ["marul", "maydanoz", "nane", "patlıcan", "kabak", "brokoli", "taze fasulye", "taze soğan"])
        set(fridge(4), ["dereotu", "ıspanak", "mantar"])
        set(fridge(3), ["roka", "çilek"])
        set(fridge(21), ["havuç", "limon"])
        set(fridge(14), ["lahana", "portakal", "mandalina"])
        set(pantry(30), ["patates", "soğan"])
        set(pantry(60), ["sarımsak"])
        set(pantry(5), ["muz", "avokado"])
        set(fridge(30), ["elma"])
        set(fridge(5), ["üzüm", "kiraz"])
        // Breakfast, condiments.
        set(fridge(30), ["zeytin", "domates salçası", "biber salçası"])
        set(pantry(730), ["bal", "şeker", "toz şeker"])
        set(pantry(365), ["pekmez", "reçel", "sıvı yağ", "sirke", "nar ekşisi"])
        set(pantry(540), ["zeytinyağı"])
        set(pantry(180), ["tahin", "un", "irmik", "yulaf"])
        // Dry goods and pulses.
        set(pantry(365), ["pirinç", "bulgur", "mercimek", "nohut", "kuru fasulye", "şehriye"])
        set(pantry(365), ["erişte", "kuskus", "barbunya", "börülce", "kuru bakla", "bisküvi", "bitter çikolata"])
        set(pantry(365), ["kabartma tozu", "pudra şekeri", "mısır unu", "mısır nişastası", "nişasta", "galeta unu"])
        set(pantry(730), ["makarna"])
        set(pantry(1825), ["tuz"])
        // Dried spices and herbs: shelf-stable (not the fresh "biber" or "nane" above).
        set(pantry(730), [
            "karabiber", "kimyon", "kekik", "kuru nane", "pul biber", "toz biber", "isot",
            "tarçın", "sumak", "çörek otu", "karanfil", "susam", "vanilya", "kakao"
        ])
        set(pantry(365), ["çay", "kahve", "maya"])
        // Nuts and dried fruit.
        set(pantry(180, freezer: 365), ["ceviz", "fındık", "badem"])
        set(pantry(180), ["kuru kayısı", "kuru incir", "kuru erik", "kuru üzüm"])
        // Produce not listed above (fresh pulses keep in the freezer once blanched).
        set(fridge(3, freezer: 240), ["mısır", "bezelye", "bamya", "vişne"])
        set(fridge(4, freezer: 240), ["taze barbunya", "taze bakla", "taze börülce"])
        set(fridge(4), ["pazı"])
        set(fridge(3), ["semizotu"])
        set(fridge(2), ["dut"])
        set(fridge(5), ["enginar", "şeftali"])
        set(fridge(14), ["kereviz"])
        set(fridge(21), ["zencefil", "pancar"])
        set(fridge(30), ["nar", "ayva", "kestane"])
        // More meat and fish.
        set(fridge(3, freezer: 180), ["kuzu"])
        set(fridge(1, freezer: 90), ["uskumru", "palamut", "kalamar"])
        set(fridge(30, freezer: 90), ["kolot peyniri"])
        return table
    }()

    /// Most specific keys first; ties alphabetical so results never depend on dictionary order.
    static let keysBySpecificity: [String] = table.keys.sorted {
        $0.count == $1.count ? $0 < $1 : $0.count > $1.count
    }

    /// Fallback when the product itself is unknown. `nil` for `.diger`.
    public static func rule(for category: FoodCategory) -> ShelfLifeRule? {
        switch category {
        case .etTavuk: return fridge(2, freezer: 120)
        case .balikDeniz: return fridge(1, freezer: 90)
        case .sebzeMeyve: return fridge(7)
        case .sutUrunleri: return fridge(7)
        case .kahvaltilik: return fridge(30)
        case .firin: return pantry(3, freezer: 60)
        case .kuruGida, .bakliyat, .tatliMalzemeleri, .temelMalzemeler: return pantry(365)
        case .atistirmalik: return pantry(90)
        case .icecek: return pantry(180)
        case .diger: return nil
        }
    }

    /// Shelf-life rule for a product in any spelling; `category` is guessed when not given.
    public static func rule(for name: String, category: FoodCategory? = nil) -> ShelfLifeRule? {
        // The name as typed first: "kuru nane" or "toz biber" keep differently from the fresh
        // product their canonical form ("nane", "pul biber") stands for in recipe matching.
        let plain = TextNormalizer.strippingPunctuation(TextNormalizer.normalize(name))
        if let typed = table[plain] { return typed }
        let canonical = TextNormalizer.normalizeIngredient(name)
        if canonical.isEmpty { return nil }
        if let exact = table[canonical] { return exact }
        if let key = keysBySpecificity.first(where: { IngredientMatcher.isVariety(canonical, of: $0) }) {
            return table[key]
        }
        return rule(for: category ?? CategoryGuesser.guess(canonical))
    }

    /// Where the product is usually kept (buzdolabı for perishables, dolap for shelf-stable goods).
    public static func defaultStorage(for name: String, category: FoodCategory? = nil) -> StorageLocation? {
        rule(for: name, category: category)?.defaultStorage
    }

    /// Estimated shelf life in days; `storage` defaults to the product's usual place.
    public static func days(for name: String, storage: StorageLocation? = nil, category: FoodCategory? = nil) -> Int? {
        guard let found = rule(for: name, category: category) else { return nil }
        return found.days(in: storage ?? found.defaultStorage)
    }

    /// `addedAt` plus the estimated shelf life, or nil when the product is unknown.
    public static func estimatedExpiry(
        for name: String,
        addedAt: Date,
        storage: StorageLocation? = nil,
        category: FoodCategory? = nil,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Date? {
        guard let shelfDays = days(for: name, storage: storage, category: category) else { return nil }
        return calendar.date(byAdding: .day, value: shelfDays, to: addedAt)
    }

    /// Expiry of a pantry item. Without a `storage` override, the item's own `expiresAt` wins;
    /// otherwise it is estimated from when it was (re)stocked (`createdAt`) and where it is kept.
    public static func estimatedExpiry(
        for item: InventoryItem,
        storage: StorageLocation? = nil,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Date? {
        // "Tarih yok" is a choice, not a gap: nothing to estimate, wherever it is kept.
        if item.noExpiry { return nil }
        if storage == nil, let known = item.expiresAt { return known }
        return estimatedExpiry(
            for: shelfName(of: item),
            addedAt: item.createdAt,
            storage: storage ?? item.storage,
            category: item.category,
            calendar: calendar
        )
    }

    /// Calendar days from `now` to `expiry` (negative once passed).
    public static func daysLeft(until expiry: Date, now: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> Int {
        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: expiry)
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    /// taze (> 2 days left), yakında (1–2 days), bugün (expires today), geçti (passed).
    public static func freshness(
        expiry: Date,
        now: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Freshness {
        freshness(daysLeft: daysLeft(until: expiry, now: now, calendar: calendar))
    }

    /// Freshness for a number of calendar days left (negative once passed).
    public static func freshness(daysLeft left: Int) -> Freshness {
        if left < 0 { return .gecti }
        if left == 0 { return .bugun }
        if left <= soonThresholdDays { return .yakinda }
        return .taze
    }

    /// Freshness of a pantry item, or nil when its shelf life is unknown.
    public static func freshness(
        of item: InventoryItem,
        now: Date,
        storage: StorageLocation? = nil,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Freshness? {
        estimatedExpiry(for: item, storage: storage, calendar: calendar)
            .map { freshness(expiry: $0, now: now, calendar: calendar) }
    }
}

// MARK: - Opening and freezing

extension ShelfLife {
    /// The name shelf-life lookups use for a pantry item: what the user sees (`displayName`, so
    /// "Kuru Nane" stays dried mint), which `rule(for:)` maps to the canonical name when needed.
    static func shelfName(of item: InventoryItem) -> String {
        item.displayName.isEmpty ? item.normalizedName : item.displayName
    }

    /// Days a product keeps once opened (in the fridge). Only products whose life really changes
    /// when the pack is opened are listed; others keep their date.
    static let openedDays: [String: Int] = [
        "süt": 3, "ayran": 2, "krema": 4, "yoğurt": 5, "süzme yoğurt": 5, "kefir": 3, "labne": 7,
        "beyaz peynir": 7, "kaşar peyniri": 10, "lor": 3, "domates salçası": 21, "biber salçası": 21,
        "ton balığı": 2, "salam": 4, "sosis": 4, "sucuk": 14, "pastırma": 10, "reçel": 60, "zeytin": 30,
        "mayonez": 60, "ketçap": 90, "hardal": 180, "yufka": 2, "lavaş": 4
    ]

    /// Expiry after the pack is opened `now`: the earlier of the current date and
    /// now + `openedDays`. `nil` when opening does not change this product's date.
    public static func expiryAfterOpening(
        _ item: InventoryItem,
        now: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Date? {
        let name = TextNormalizer.normalizeIngredient(item.normalizedName)
        let key = openedDays[name] != nil
            ? name
            : openedDays.keys.sorted { $0.count > $1.count }.first { IngredientMatcher.isVariety(name, of: $0) }
        guard let key, let days = openedDays[key],
              let opened = calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now)) else { return nil }
        guard let current = estimatedExpiry(for: item, calendar: calendar) else { return opened }
        return min(current, opened)
    }

    /// Expiry when the item goes into the freezer `now`: the freezer's shelf life counted from
    /// today (freezing pauses spoilage). `nil` for unknown products.
    public static func expiryAfterFreezing(
        _ item: InventoryItem,
        now: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Date? {
        estimatedExpiry(for: shelfName(of: item), addedAt: now, storage: .dondurucu, category: item.category, calendar: calendar)
    }
}

// MARK: - Pantry freshness

extension ShelfLife {
    /// Pantry badge copy: "3 gün kaldı", "Yarın", "Bugün", "Geçti".
    public static func badgeText(daysLeft: Int) -> String {
        if daysLeft < 0 { return "Geçti" }
        if daysLeft == 0 { return "Bugün" }
        if daysLeft == 1 { return "Yarın" }
        return "\(daysLeft) gün kaldı"
    }

    /// Fills a missing storage place (the product's usual one) and a missing expiry (estimated
    /// from `createdAt`). Known values are kept; `updatedAt` does not change. Unknown products
    /// stay without an expiry.
    public static func stamped(_ item: InventoryItem, calendar: Calendar = Calendar(identifier: .gregorian)) -> InventoryItem {
        guard item.expiresAt == nil || item.storage == nil else { return item }
        let storage = item.storage ?? defaultStorage(for: shelfName(of: item), category: item.category)
        if item.noExpiry {
            return item.withFreshness(expiresAt: nil, storage: storage, at: item.updatedAt)
        }
        let expiry = item.expiresAt ?? estimatedExpiry(
            for: shelfName(of: item),
            addedAt: item.createdAt,
            storage: storage,
            category: item.category,
            calendar: calendar
        )
        return item.withFreshness(expiresAt: expiry, storage: storage, at: item.updatedAt)
    }

    /// `InventoryMerger.adding` with freshness: a new product gets an estimated expiry unless it
    /// has one; a restock of an existing product keeps its storage place and the earlier of the
    /// two expiry dates (an already passed old date is replaced, the old portion is assumed gone).
    public static func adding(
        _ newItem: InventoryItem,
        to items: [InventoryItem],
        at date: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> [InventoryItem] {
        let stampedNew = stamped(newItem, calendar: calendar)
        let merged = InventoryMerger.adding(stampedNew, to: items, at: date)
        guard merged.count == items.count,
              let index = items.indices.first(where: { items[$0] != merged[$0] }) else { return merged }
        let old = items[index]
        let restocked = merged[index]
        let storage = old.storage ?? newItem.storage ?? stampedNew.storage
        // A new portion marked "Tarih yok" brings no date of its own.
        let freshEstimate = newItem.noExpiry ? nil : newItem.expiresAt ?? estimatedExpiry(
            for: shelfName(of: restocked),
            addedAt: date,
            storage: storage,
            category: restocked.category,
            calendar: calendar
        )
        let expiry = restockedExpiry(old: old.expiresAt, fresh: freshEstimate, now: date, calendar: calendar)
        // Stays "Tarih yok" only while no portion has a date (a dated portion clears it).
        let noExpiry = expiry == nil && (old.noExpiry || newItem.noExpiry)
        var result = merged
        result[index] = restocked.withFreshness(
            expiresAt: expiry, storage: storage, noExpiry: noExpiry, at: restocked.updatedAt
        )
        return result
    }

    static func restockedExpiry(old: Date?, fresh: Date?, now: Date, calendar: Calendar) -> Date? {
        guard let old else { return fresh }
        guard let fresh else { return old }
        if old < calendar.startOfDay(for: now) { return fresh }
        return min(old, fresh)
    }

    /// Raw meat, poultry, fish and fresh milk: people often freeze them, and a wrong guess
    /// ("Tavuk · 2 gün") is a food-safety risk either way, so the app never estimates a date
    /// for them. A date the user picked themselves is still shown.
    public static let highRiskCategories: Set<FoodCategory> = [.etTavuk, .balikDeniz]
    public static let highRiskProducts: Set<String> = ["süt", "ayran", "kefir", "krema"]

    public static func isHighRisk(_ item: InventoryItem) -> Bool {
        if highRiskCategories.contains(item.category) { return true }
        let canonical = item.normalizedName.isEmpty
            ? TextNormalizer.normalizeIngredient(item.displayName)
            : item.normalizedName
        return highRiskProducts.contains(canonical)
    }

    /// The expiry the app shows. High-risk products (see `isHighRisk`) only show a date the
    /// user picked: new items are stamped with the estimate when added, so a stored date that
    /// is exactly the estimate for its stock day and storage place counts as "no date".
    public static func displayedExpiry(
        for item: InventoryItem,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Date? {
        guard isHighRisk(item) else { return estimatedExpiry(for: item, calendar: calendar) }
        guard !item.noExpiry, let known = item.expiresAt else { return nil }
        let stampedEstimate = estimatedExpiry(
            for: shelfName(of: item),
            addedAt: item.createdAt,
            storage: item.storage,
            category: item.category,
            calendar: calendar
        )
        if let stampedEstimate, calendar.isDate(known, inSameDayAs: stampedEstimate) { return nil }
        return known
    }

    /// Items that expire within `soonThresholdDays` (today and already passed included),
    /// soonest first. Items with an unknown shelf life are skipped.
    public static func expiringSoon(
        _ items: [InventoryItem],
        now: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> [InventoryItem] {
        items
            .compactMap { item -> (item: InventoryItem, expiry: Date)? in
                guard let expiry = displayedExpiry(for: item, calendar: calendar) else { return nil }
                return (item, expiry)
            }
            .filter { daysLeft(until: $0.expiry, now: now, calendar: calendar) <= soonThresholdDays }
            .sorted { lhs, rhs in
                if lhs.expiry != rhs.expiry { return lhs.expiry < rhs.expiry }
                return lhs.item.displayName < rhs.item.displayName
            }
            .map { $0.item }
    }
}

// MARK: - Expiry reminders

/// Plans "son kullanma" notifications: one per day, at `time` on the day before items expire,
/// naming every item expiring the next day. Pure; the app schedules the result.
public struct ExpiryReminderPlanner: Sendable {
    /// Identifiers look like "neyesem.reminder.expiry.20270115".
    public static let identifierStem = ReminderPlanner.identifierPrefix + "expiry"
    public static let defaultTime = ReminderTime(hour: 9, minute: 0)
    /// Upper bound of pending expiry notifications (iOS keeps at most 64 per app).
    public static let maxPending = 10
    static let maxNamesShown = 3

    public let calendar: Calendar

    public init(calendar: Calendar) {
        self.calendar = calendar
    }

    /// - Parameter kind: reminder group the notifications belong to (thread identifier).
    public func plan(
        inventory: [InventoryItem],
        now: Date,
        time: ReminderTime = ExpiryReminderPlanner.defaultTime,
        limit: Int = ExpiryReminderPlanner.maxPending,
        kind: ReminderKind = .finishUp
    ) -> [PlannedReminder] {
        var namesByDay: [Date: [String]] = [:]
        for item in inventory {
            guard let expiry = ShelfLife.displayedExpiry(for: item, calendar: calendar),
                  let fireDate = fireDate(forExpiry: expiry, time: time),
                  fireDate > now else { continue }
            let names = namesByDay[fireDate] ?? []
            if !names.contains(item.displayName) {
                namesByDay[fireDate] = names + [item.displayName]
            }
        }
        return namesByDay.keys.sorted().prefix(max(0, limit)).compactMap { fireDate in
            guard let names = namesByDay[fireDate] else { return nil }
            return reminder(fireDate: fireDate, names: names.sorted(), kind: kind)
        }
    }

    /// `time` on the calendar day before the expiry day.
    func fireDate(forExpiry expiry: Date, time: ReminderTime) -> Date? {
        let expiryDay = calendar.startOfDay(for: expiry)
        guard let dayBefore = calendar.date(byAdding: .day, value: -1, to: expiryDay) else { return nil }
        return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: dayBefore)
    }

    func reminder(fireDate: Date, names: [String], kind: ReminderKind) -> PlannedReminder {
        let shown = Array(names.prefix(Self.maxNamesShown))
        let rest = names.count - shown.count
        let subject = rest > 0
            ? "\(shown.joined(separator: ", ")) ve \(rest) ürün daha"
            : ReminderPlanner.turkishList(shown)
        let isSingle = names.count == 1
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let dayKey = ReminderPlanner.padded(parts.year ?? 0, 4)
            + ReminderPlanner.padded(parts.month ?? 0, 2)
            + ReminderPlanner.padded(parts.day ?? 0, 2)
        return PlannedReminder(
            id: Self.identifierStem + "." + dayKey,
            kind: kind,
            title: isSingle ? "Yarın son günü" : "Yarın son günleri",
            body: "\(subject) için son gün yarın. Bugün değerlendirmeye ne dersin?",
            trigger: DateComponents(
                year: parts.year, month: parts.month, day: parts.day, hour: parts.hour, minute: parts.minute
            ),
            repeats: false
        )
    }
}
