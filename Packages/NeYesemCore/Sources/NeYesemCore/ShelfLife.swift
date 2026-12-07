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
        set(fridge(2, freezer: 90), ["kıyma"])
        set(fridge(3, freezer: 180), ["et", "kuşbaşı", "biftek", "bonfile", "pirzola"])
        set(fridge(2, freezer: 180), ["tavuk", "hindi"])
        set(fridge(1, freezer: 90), ["balık", "hamsi", "midye", "istavrit"])
        set(fridge(2, freezer: 90), ["somon", "levrek", "çipura", "karides"])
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
        set(pantry(730), ["makarna"])
        set(pantry(1825), ["tuz"])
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

    /// Expiry of a pantry item, counted from when it was (re)stocked (`createdAt`).
    public static func estimatedExpiry(
        for item: InventoryItem,
        storage: StorageLocation? = nil,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Date? {
        estimatedExpiry(
            for: item.normalizedName,
            addedAt: item.createdAt,
            storage: storage,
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
        let left = daysLeft(until: expiry, now: now, calendar: calendar)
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
