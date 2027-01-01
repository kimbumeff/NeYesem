import Foundation

// MARK: - Household measures

/// Turkish household measures with their standard metric volume.
public enum KitchenMeasure: String, CaseIterable, Sendable {
    case suBardagi = "su_bardagi"
    case cayBardagi = "cay_bardagi"
    case kahveFincani = "kahve_fincani"
    case yemekKasigi = "yemek_kasigi"
    case tatliKasigi = "tatli_kasigi"
    case cayKasigi = "cay_kasigi"

    /// Millilitres in one measure.
    public var millilitres: Double {
        switch self {
        case .suBardagi: return 200
        case .cayBardagi: return 100
        case .kahveFincani: return 70
        case .yemekKasigi: return 15
        case .tatliKasigi: return 10
        case .cayKasigi: return 5
        }
    }

    public var displayName: String {
        switch self {
        case .suBardagi: return "su bardağı"
        case .cayBardagi: return "çay bardağı"
        case .kahveFincani: return "kahve fincanı"
        case .yemekKasigi: return "yemek kaşığı"
        case .tatliKasigi: return "tatlı kaşığı"
        case .cayKasigi: return "çay kaşığı"
        }
    }

    /// The matching `MeasureUnit`, when the model has one (kahve fincanı has none).
    public var measureUnit: MeasureUnit? {
        switch self {
        case .suBardagi: return .suBardagi
        case .cayBardagi: return .cayBardagi
        case .kahveFincani: return nil
        case .yemekKasigi: return .yemekKasigi
        case .tatliKasigi: return .tatliKasigi
        case .cayKasigi: return .cayKasigi
        }
    }

    public init?(unit: MeasureUnit) {
        guard let match = KitchenMeasure.allCases.first(where: { $0.measureUnit == unit }) else { return nil }
        self = match
    }
}

// MARK: - Conversion

/// Converts between metric units, Turkish household measures and (for known ingredients)
/// between weight and volume. Pure and locale-independent.
public enum KitchenUnits {
    /// Grams per millilitre. Keys are canonical ingredient names; varieties match their generic
    /// name through `IngredientMatcher` ("kırmızı mercimek" → "mercimek", "toz şeker" → "şeker").
    static let densities: [String: Double] = [
        "su": 1.0,
        "süt": 1.03,
        "yağ": 0.92,
        "sıvı yağ": 0.92,
        "zeytinyağı": 0.92,
        // 1 su bardağı (200 ml) un ≈ 110 g.
        "un": 0.55,
        // 1 su bardağı toz şeker ≈ 170 g.
        "şeker": 0.85,
        "pudra şekeri": 0.6,
        "pirinç": 0.85,
        "bulgur": 0.8,
        "mercimek": 0.85,
        "irmik": 0.75,
        "tuz": 1.2,
        "kakao": 0.45,
        "yoğurt": 1.05
    ]

    /// Most specific density keys first so lookups are deterministic.
    static let densityKeysBySpecificity: [String] = densities.keys.sorted {
        $0.count == $1.count ? $0 < $1 : $0.count > $1.count
    }

    /// Millilitres in one `unit`, or nil when it is not a volume unit.
    public static func millilitres(per unit: MeasureUnit) -> Double? {
        switch unit {
        case .mililitre: return 1
        case .litre: return 1000
        default: return KitchenMeasure(unit: unit)?.millilitres
        }
    }

    /// Grams in one `unit`, or nil when it is not a weight unit.
    public static func grams(per unit: MeasureUnit) -> Double? {
        switch unit {
        case .gram: return 1
        case .kilogram: return 1000
        default: return nil
        }
    }

    /// Density (g/ml) of an ingredient in any spelling, or nil when unknown.
    public static func density(for ingredient: String) -> Double? {
        let name = TextNormalizer.normalizeIngredient(ingredient)
        guard !name.isEmpty else { return nil }
        if let exact = densities[name] { return exact }
        let key = densityKeysBySpecificity.first { IngredientMatcher.isVariety(name, of: $0) }
        return key.flatMap { densities[$0] }
    }

    /// Converts `value` between units. Weight↔volume needs an ingredient with a known density.
    /// Returns nil for incompatible units (e.g. adet ↔ gram, demet ↔ ml).
    public static func convert(
        _ value: Double,
        from source: MeasureUnit,
        to target: MeasureUnit,
        ingredient: String? = nil
    ) -> Double? {
        if source == target { return value }
        if let sourceMl = millilitres(per: source), let targetMl = millilitres(per: target) {
            return value * sourceMl / targetMl
        }
        if let sourceG = grams(per: source), let targetG = grams(per: target) {
            return value * sourceG / targetG
        }
        guard let ingredient, let gramsPerMl = density(for: ingredient) else { return nil }
        if let sourceMl = millilitres(per: source), let targetG = grams(per: target) {
            return value * sourceMl * gramsPerMl / targetG
        }
        if let sourceG = grams(per: source), let targetMl = millilitres(per: target) {
            return value * sourceG / gramsPerMl / targetMl
        }
        return nil
    }

    /// Typical weight of one piece (grams). Only for estimates the user reviews before they are
    /// applied (the cook deduction plan); `convert` itself never turns pieces into grams.
    static let pieceGrams: [String: Double] = [
        "yumurta": 55, "domates": 150, "soğan": 110, "patates": 170, "havuç": 80, "patlıcan": 250,
        "kabak": 200, "salatalık": 150, "limon": 100, "elma": 180, "portakal": 200, "muz": 120,
        "biber": 40, "sivri biber": 15, "kapya biber": 120
    ]

    /// Most specific keys first so lookups are deterministic.
    static let pieceKeysBySpecificity: [String] = pieceGrams.keys.sorted {
        $0.count == $1.count ? $0 < $1 : $0.count > $1.count
    }

    /// Typical grams in one piece of `ingredient`, or nil when unknown.
    public static func estimatedGrams(perPieceOf ingredient: String) -> Double? {
        let name = TextNormalizer.normalizeIngredient(ingredient)
        guard !name.isEmpty else { return nil }
        if let exact = pieceGrams[name] { return exact }
        let key = pieceKeysBySpecificity.first { IngredientMatcher.isVariety(name, of: $0) }
        return key.flatMap { pieceGrams[$0] }
    }

    /// `convert`, plus pieces ↔ weight through `estimatedGrams(perPieceOf:)` ("2 adet domates"
    /// from "1 kg domates" = 0,3 kg). Use only where the result is shown for confirmation.
    public static func estimatedConvert(
        _ value: Double,
        from source: MeasureUnit,
        to target: MeasureUnit,
        ingredient: String
    ) -> Double? {
        if let exact = convert(value, from: source, to: target, ingredient: ingredient) { return exact }
        guard let piece = estimatedGrams(perPieceOf: ingredient) else { return nil }
        if source == .adet, let targetG = grams(per: target) {
            return value * piece / targetG
        }
        if let sourceG = grams(per: source), target == .adet {
            return value * sourceG / piece
        }
        return nil
    }

    /// Millilitres in `count` household measures.
    public static func millilitres(_ count: Double, of measure: KitchenMeasure) -> Double {
        count * measure.millilitres
    }

    /// Grams of `ingredient` in `count` household measures, or nil when the density is unknown.
    public static func grams(_ count: Double, of measure: KitchenMeasure, ingredient: String) -> Double? {
        density(for: ingredient).map { count * measure.millilitres * $0 }
    }

    /// "1,5 su bardağı (300 ml)"; with a solid ingredient of known density "2 su bardağı (≈ 220 g)".
    public static func formatted(_ count: Double, _ measure: KitchenMeasure, ingredient: String? = nil) -> String {
        let head = "\(QuantityFormatter.formatNumber(count)) \(measure.displayName)"
        if let ingredient, isSolid(ingredient), let weight = grams(count, of: measure, ingredient: ingredient) {
            return "\(head) (≈ \(QuantityFormatter.formatNumber(weight.rounded())) g)"
        }
        return "\(head) (\(metricVolumeText(count * measure.millilitres)))"
    }

    /// Same as `formatted(_:_:ingredient:)` for a `MeasureUnit`; non-household units use
    /// `QuantityFormatter` ("250 g", "1 L").
    public static func formatted(_ quantity: Double, unit: MeasureUnit, ingredient: String? = nil) -> String {
        if let measure = KitchenMeasure(unit: unit) {
            return formatted(quantity, measure, ingredient: ingredient)
        }
        return QuantityFormatter.format(quantity, unit) ?? QuantityFormatter.formatNumber(quantity)
    }

    /// "300 ml" below a litre, "1,5 L" from a litre up.
    static func metricVolumeText(_ millilitres: Double) -> String {
        if millilitres >= 1000 {
            return "\(QuantityFormatter.formatNumber(millilitres / 1000)) L"
        }
        return "\(QuantityFormatter.formatNumber(millilitres.rounded())) ml"
    }

    /// Dry goods are shown in grams; liquids keep millilitres.
    static func isSolid(_ ingredient: String) -> Bool {
        guard let gramsPerMl = density(for: ingredient) else { return false }
        let name = TextNormalizer.normalizeIngredient(ingredient)
        let liquids = ["su", "süt", "yağ", "sıvı yağ", "zeytinyağı", "yoğurt"]
        let isLiquid = liquids.contains { $0 == name || IngredientMatcher.isVariety(name, of: $0) }
        return gramsPerMl > 0 && !isLiquid
    }
}

extension KitchenMeasure {
    /// Match only explicit whole household volumes. Never infer grams from volume.
    public static func localVolume(_ question: String) -> String? {
        var words = TextSearch.fold(question.trimmingCharacters(in: CharacterSet(charactersIn: " ?\n\t")))
            .split(separator: " ").map(String.init)
        guard words.count >= 3 else { return nil }
        if words.count == 6, words.starts(with: ["how", "many", "ml", "in"]) {
            guard let n = Int(words[4]), (1...100).contains(n) else { return nil }
            switch words[5] {
            case "teaspoon", "teaspoons": return "≈ \(n * 5) ml"
            case "tablespoon", "tablespoons": return "≈ \(n * 15) ml"
            default: return nil
            }
        }
        let count: Int
        if let n = Int(words[0]) {
            guard (1...100).contains(n), String(n) == words[0] else { return nil }
            count = n
            words.removeFirst()
        } else { count = 1 }
        let suffix = Array(words.suffix(2))
        guard suffix == ["kac", "ml"] || suffix == ["kac", "mililitre"] else { return nil }
        let name = words.dropLast(2).joined(separator: " ")
        guard let measure = allCases.first(where: { TextSearch.fold($0.displayName) == name }) else { return nil }
        return "\(Int(Double(count) * measure.millilitres)) ml"
    }
}
