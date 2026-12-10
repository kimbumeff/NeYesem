import Foundation

/// Roadmap #60: "Bitiyor" — staples that are about to run out, suggested for the shopping list
/// before they are gone. Only items with a recorded amount count; an amount in a unit that cannot
/// be compared to the threshold (e.g. "1 paket un") is left alone instead of guessed.
public enum LowStock {
    /// Staple → the amount under which it counts as running low.
    static let thresholds: [String: (amount: Double, unit: MeasureUnit)] = [
        "süt": (0.5, .litre),
        "yumurta": (3, .adet),
        "un": (250, .gram),
        "şeker": (250, .gram),
        "toz şeker": (250, .gram),
        "pirinç": (250, .gram),
        "bulgur": (250, .gram),
        "makarna": (200, .gram),
        "tereyağı": (100, .gram),
        "zeytinyağı": (0.25, .litre),
        "sıvı yağ": (0.25, .litre),
        "yoğurt": (250, .gram),
        "tuz": (100, .gram),
        "domates salçası": (100, .gram),
        "beyaz peynir": (100, .gram),
        "kırmızı mercimek": (200, .gram),
    ]

    /// Items under their staple threshold, lowest share first; names in `excluding` (already on
    /// the shopping list) are skipped.
    public static func runningLow(in inventory: [InventoryItem], excluding names: Set<String> = []) -> [InventoryItem] {
        inventory
            .compactMap { item -> (item: InventoryItem, share: Double)? in
                guard !names.contains(item.normalizedName),
                      let share = remainingShare(of: item), share < 1 else { return nil }
                return (item, share)
            }
            .sorted { $0.share < $1.share }
            .map(\.item)
    }

    /// True when `item` is a tracked staple under its threshold (the pantry row says "azalıyor").
    public static func isRunningLow(_ item: InventoryItem) -> Bool {
        (remainingShare(of: item) ?? 1) < 1
    }

    /// Amount left as a share of the threshold (0.5 = half of it), nil when not a tracked staple
    /// or the amount is unknown / not comparable.
    static func remainingShare(of item: InventoryItem) -> Double? {
        guard let rule = thresholds[item.normalizedName],
              let quantity = item.quantity, quantity > 0, let unit = item.unit,
              let inRuleUnit = KitchenUnits.convert(quantity, from: unit, to: rule.unit, ingredient: item.normalizedName)
        else { return nil }
        return inRuleUnit / rule.amount
    }
}
