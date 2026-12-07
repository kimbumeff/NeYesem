import Foundation

// MARK: - Default portions

/// How much one tap on "+" adds for a product, in the unit people naturally buy it in
/// ("1 adet domates", "1 demet maydanoz", "0,5 kg kıyma", "1 L süt").
public struct DefaultPortion: Hashable, Sendable {
    public let unit: MeasureUnit
    public let step: Double

    public init(unit: MeasureUnit, step: Double) {
        self.unit = unit
        self.step = step
    }

    /// "1 adet", "0,5 kg", "250 g".
    public var stepText: String {
        QuantityFormatter.format(step, unit) ?? unit.displayName
    }
}

/// Picks a sensible unit and "+" step per product so quick add never asks for a unit.
/// Lookup order: exact product name → longest known product word inside the name
/// ("beyaz peynir" → "peynir") → food category → 1 adet.
public enum DefaultPortions {
    static let piece = DefaultPortion(unit: .adet, step: 1)
    static let bunch = DefaultPortion(unit: .demet, step: 1)
    static let pack = DefaultPortion(unit: .paket, step: 1)
    static let kilo = DefaultPortion(unit: .kilogram, step: 1)
    static let halfKilo = DefaultPortion(unit: .kilogram, step: 0.5)
    static let litre = DefaultPortion(unit: .litre, step: 1)
    static let grams250 = DefaultPortion(unit: .gram, step: 250)
    static let grams500 = DefaultPortion(unit: .gram, step: 500)
    static let grams200 = DefaultPortion(unit: .gram, step: 200)

    /// Keys are `TextNormalizer.normalize`d product names. Anything not listed falls back by category.
    static let table: [String: DefaultPortion] = {
        var table: [String: DefaultPortion] = [:]
        func set(_ portion: DefaultPortion, _ names: [String]) {
            for name in names { table[name] = portion }
        }
        // Herbs and leafy greens come in bunches.
        set(bunch, [
            "maydanoz", "dereotu", "nane", "taze nane", "roka", "tere", "semizotu", "fesleğen",
            "taze fesleğen", "taze soğan", "yeşil soğan", "pazı", "biberiye", "kekik", "taze kekik",
        ])
        // Heavy staples of the vegetable basket are bought by the kilo.
        set(kilo, ["patates", "soğan", "kuru soğan"])
        // Small or loose produce sold by weight.
        set(halfKilo, [
            "çilek", "kiraz", "vişne", "üzüm", "erik", "can eriği", "taze fasulye", "bezelye",
            "taze bezelye", "bakla", "taze bakla", "bamya", "kestane", "ıspanak",
        ])
        set(grams250, ["mantar", "kültür mantarı", "yaban mersini", "ahududu", "böğürtlen", "dut", "frambuaz"])
        // Meat and fish: half a kilo reads naturally and merges with grams.
        set(halfKilo, [
            "et", "kıyma", "kuşbaşı", "tavuk", "tavuk göğsü", "tavuk but", "tavuk baget", "tavuk kanat",
            "hindi", "köfte", "pirzola", "bonfile", "balık", "somon", "hamsi", "levrek", "çipura",
            "karides", "midye", "uskumru",
        ])
        set(grams250, ["sucuk", "pastırma", "zeytin", "peynir", "beyaz peynir", "kaşar", "kaşar peyniri", "lor", "tereyağı"])
        set(grams200, ["labne", "krema", "kaymak"])
        set(pack, ["salam", "sosis", "yufka", "lavaş", "tortilla", "galeta"])
        set(piece, ["ton balığı", "yumurta", "ekmek", "simit", "pide", "bal", "reçel", "tahin", "pekmez"])
        // Dairy and drinks.
        set(litre, ["süt", "ayran", "kefir", "su", "maden suyu", "meyve suyu", "sıvı yağ", "zeytinyağı", "ayçiçek yağı"])
        set(halfKilo, ["yoğurt", "süzme yoğurt"])
        // Dry goods.
        set(kilo, [
            "un", "şeker", "toz şeker", "pirinç", "bulgur", "mercimek", "kırmızı mercimek",
            "yeşil mercimek", "nohut", "kuru fasulye", "fasulye", "barbunya", "irmik",
        ])
        set(grams500, ["makarna", "spagetti", "yulaf"])
        set(pack, [
            "şehriye", "erişte", "tuz", "karabiber", "pul biber", "kimyon", "kuru nane", "maya",
            "kabartma tozu", "vanilya", "kakao", "çay", "kahve", "kuskus",
        ])
        set(piece, ["salça", "domates salçası", "biber salçası", "sirke", "soya sosu", "hardal", "ketçap", "mayonez"])
        return table
    }()

    /// Most specific key first, so "domates salçası" beats "domates".
    /// Ties are broken alphabetically so the result never depends on dictionary order.
    static let keysByLength: [String] = table.keys.sorted {
        $0.count == $1.count ? $0 < $1 : $0.count > $1.count
    }

    /// Default unit and "+" step for a product name in any spelling ("Pınar Süt", "beyaz peynir").
    /// - Parameter category: the product's category when known; guessed from the name otherwise.
    public static func portion(for name: String, category: FoodCategory? = nil) -> DefaultPortion {
        let plain = TextNormalizer.strippingPunctuation(TextNormalizer.normalize(name))
        let canonical = TextNormalizer.normalizeIngredient(name)
        if let exact = table[plain] ?? table[canonical] { return exact }
        for key in keysByLength where TextNormalizer.containsWord(plain, key) || TextNormalizer.containsWord(canonical, key) {
            if let portion = table[key] { return portion }
        }
        return portion(for: category ?? CategoryGuesser.guess(name))
    }

    /// Fallback per category when the product itself is unknown.
    public static func portion(for category: FoodCategory) -> DefaultPortion {
        switch category {
        case .sebzeMeyve, .sutUrunleri, .kahvaltilik, .firin, .diger: return piece
        case .etTavuk, .balikDeniz: return halfKilo
        case .kuruGida, .bakliyat: return kilo
        case .temelMalzemeler, .atistirmalik, .tatliMalzemeleri: return pack
        case .icecek: return litre
        }
    }

    /// "+" step for a product that is already measured in `unit` (an existing pantry entry), so
    /// adjusting never switches the unit: the default step converted to `unit` when the units are
    /// metric siblings, otherwise a natural step for `unit` itself. `nil` unit → the default portion.
    public static func step(for name: String, category: FoodCategory?, unit: MeasureUnit?) -> DefaultPortion {
        let base = portion(for: name, category: category)
        guard let unit, unit != base.unit else { return base }
        if let converted = InventoryMerger.convert(base.step, from: base.unit, to: unit) {
            return DefaultPortion(unit: unit, step: rounded(converted))
        }
        return DefaultPortion(unit: unit, step: naturalStep(for: unit))
    }

    /// Step used when the product's default unit cannot be expressed in `unit`.
    static func naturalStep(for unit: MeasureUnit) -> Double {
        switch unit {
        case .gram, .mililitre: return 100
        case .kilogram, .litre: return 0.5
        default: return 1
        }
    }

    /// `quantity + delta`, never below zero and without floating-point noise (0,1 + 0,2 = 0,3).
    public static func applying(_ delta: Double, to quantity: Double) -> Double {
        max(0, rounded(quantity + delta))
    }

    static func rounded(_ value: Double) -> Double {
        (value * 1_000_000).rounded() / 1_000_000
    }
}
