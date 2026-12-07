import Foundation

/// One staple offered on the onboarding "Dolabını hızlıca doldur" page.
public struct StarterItem: Identifiable, Hashable, Sendable {
    /// Lowercased Turkish product name ("sıvı yağ").
    public let name: String
    public let quantity: Double
    public let unit: MeasureUnit
    public let category: FoodCategory

    public init(name: String, quantity: Double, unit: MeasureUnit, category: FoodCategory) {
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.category = category
    }

    public var id: String { name }

    /// "Sıvı yağ"
    public var displayName: String { TextNormalizer.capitalizedTurkish(name) }

    /// "1 L", "6 adet", "500 g".
    public var amountText: String {
        QuantityFormatter.format(quantity, unit) ?? unit.displayName
    }
}

/// Common staples most Turkish kitchens already have, so a new user starts with a pantry that
/// unlocks recipes right away. Amounts come from `DefaultPortions` (one natural purchase), with a
/// few overrides where one portion would be unrealistically small (eggs, tomatoes, onions).
public enum StarterPack {
    /// Display order: basics first, then produce, dairy and dry goods.
    static let names: [String] = [
        "tuz", "sıvı yağ", "zeytinyağı", "karabiber", "pul biber", "domates salçası",
        "soğan", "domates", "sarımsak", "patates", "yumurta", "süt", "yoğurt", "tereyağı",
        "peynir", "makarna", "pirinç", "bulgur", "un", "kırmızı mercimek", "şeker", "ekmek"
    ]

    /// Starting amounts that differ from a single "+" portion.
    static let quantityOverrides: [String: (Double, MeasureUnit)] = [
        "yumurta": (10, .adet),
        "domates": (4, .adet),
        "sarımsak": (1, .adet)
    ]

    /// Preselected on the onboarding page: things almost every kitchen has.
    public static let suggestedNames: Set<String> = ["tuz", "sıvı yağ", "soğan", "sarımsak"]

    /// Every starter staple, in display order.
    public static let items: [StarterItem] = names.map(item(for:))

    /// Starter entry for `name` (lowercased Turkish product name).
    public static func item(for name: String) -> StarterItem {
        let category = CategoryGuesser.guess(name)
        if let override = quantityOverrides[name] {
            return StarterItem(name: name, quantity: override.0, unit: override.1, category: category)
        }
        let portion = DefaultPortions.portion(for: name, category: category)
        return StarterItem(name: name, quantity: portion.step, unit: portion.unit, category: category)
    }

    /// The picked items in display order (selection order never matters).
    public static func items(named selected: Set<String>) -> [StarterItem] {
        items.filter { selected.contains($0.name) }
    }
}
