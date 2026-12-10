import Foundation
import NeYesemCore

extension String {
    /// Treats the string as a Turkish catalog key that is only known at runtime and returns its
    /// translation, e.g. `category.displayName.localizedKey`.
    ///
    /// NeYesemCore has no resources, so its display names (categories, units, aisles, allergens ...)
    /// stay Turkish and are localized here, at display time. `tools/extract_strings.py` puts Core's
    /// `displayName` / `title` / `message` literals into the catalog. Unknown keys (user data) come
    /// back unchanged, and no format specifiers are processed, so this is safe on any string.
    var localizedKey: String {
        Bundle.main.localizedString(forKey: self, value: self, table: nil)
    }
}

/// `QuantityFormatter.format` with the unit in the app's language: "4 adet" in Turkish,
/// "4 pcs" in English. Core stays resource-free, so the unit word is translated here.
enum LocalizedQuantity {
    static func format(_ quantity: Double?, _ unit: MeasureUnit?) -> String? {
        guard let number = QuantityFormatter.format(quantity, nil) else { return nil }
        guard let unit else { return number }
        return number + " " + unit.displayName.localizedKey
    }
}

extension DefaultPortion {
    /// `stepText` with the unit in the app's language: "1 adet" in Turkish, "1 pcs" in English.
    var localizedStepText: String {
        LocalizedQuantity.format(step, unit) ?? unit.displayName.localizedKey
    }
}
