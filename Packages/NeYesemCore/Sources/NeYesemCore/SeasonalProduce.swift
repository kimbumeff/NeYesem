import Foundation

/// Harvest seasons of common produce in Türkiye (open-field, not greenhouse), by month 1…12.
public enum SeasonalProduce {
    /// Months 1…12 for `from...to`, wrapping over the new year (11...2 → 11, 12, 1, 2).
    static func months(_ from: Int, _ to: Int) -> Set<Int> {
        from <= to ? Set(from...to) : Set(from...12).union(1...to)
    }

    /// Keys are canonical ingredient names.
    static let seasons: [String: Set<Int>] = [
        // Vegetables.
        "domates": months(6, 10),
        "biber": months(6, 10),
        "sivri biber": months(6, 10),
        "patlıcan": months(6, 9),
        "kabak": months(5, 9),
        "salatalık": months(5, 9),
        "taze fasulye": months(6, 9),
        "bamya": months(7, 9),
        "mısır": months(7, 9),
        "bezelye": months(4, 6),
        "bakla": months(3, 5),
        "enginar": months(3, 5),
        "kuşkonmaz": months(4, 5),
        "semizotu": months(5, 8),
        "ıspanak": months(10, 3),
        "pırasa": months(10, 3),
        "lahana": months(11, 2),
        "karnabahar": months(10, 2),
        "brokoli": months(11, 3),
        "kereviz": months(11, 2),
        "havuç": months(10, 4),
        "turp": months(11, 3),
        "pancar": months(10, 3),
        "bal kabağı": months(10, 12),
        "marul": months(3, 6).union(months(9, 11)),
        "roka": months(3, 5).union(months(9, 11)),
        "pazı": months(3, 5),
        // Fruit.
        "çilek": months(4, 6),
        "kiraz": months(5, 7),
        "vişne": months(6, 7),
        "kayısı": months(6, 7),
        "erik": months(5, 8),
        "dut": months(6, 7),
        "şeftali": months(7, 9),
        "karpuz": months(6, 9),
        "kavun": months(7, 9),
        "böğürtlen": months(7, 9),
        "üzüm": months(8, 10),
        "incir": months(8, 9),
        "armut": months(8, 11),
        "elma": months(8, 11),
        "ayva": months(10, 12),
        "nar": months(9, 12),
        "kestane": months(10, 12),
        "hurma": months(10, 12),
        "mandalina": months(11, 2),
        "portakal": months(11, 3),
        "greyfurt": months(11, 3),
        "limon": months(11, 4),
        "kivi": months(11, 3)
    ]

    /// Most specific keys first so lookups are deterministic.
    static let keysBySpecificity: [String] = seasons.keys.sorted {
        $0.count == $1.count ? $0 < $1 : $0.count > $1.count
    }

    /// Season months of a product in any spelling ("Sivri biber", "kırmızı biber"), or nil if unknown.
    public static func months(for name: String) -> Set<Int>? {
        let canonical = TextNormalizer.normalizeIngredient(name)
        guard !canonical.isEmpty else { return nil }
        if let exact = seasons[canonical] { return exact }
        let key = keysBySpecificity.first { IngredientMatcher.isVariety(canonical, of: $0) }
        return key.flatMap { seasons[$0] }
    }

    /// True when the product is in season in `month` (1…12). Unknown products and invalid months → false.
    public static func isInSeason(_ name: String, month: Int) -> Bool {
        guard (1...12).contains(month) else { return false }
        return months(for: name)?.contains(month) ?? false
    }

    /// Products in season in `month`, in Turkish alphabetical order. Invalid months → [].
    public static func seasonalPicks(month: Int) -> [String] {
        guard (1...12).contains(month) else { return [] }
        return seasons
            .filter { $0.value.contains(month) }
            .map(\.key)
            .sorted(by: TurkishCollation.areInIncreasingOrder)
    }

    /// Month (1…12) of `date` in `calendar`.
    public static func month(of date: Date, in calendar: Calendar = Calendar(identifier: .gregorian)) -> Int {
        calendar.component(.month, from: date)
    }
}
