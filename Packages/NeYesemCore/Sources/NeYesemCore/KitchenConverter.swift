import Foundation

// MARK: - Units

/// Units offered by the kitchen converter: Turkish household measures (including kahve fincanı,
/// which `MeasureUnit` lacks) plus grams and millilitres.
public enum KitchenConverterUnit: String, CaseIterable, Identifiable, Sendable {
    case suBardagi
    case cayBardagi
    case kahveFincani
    case yemekKasigi
    case tatliKasigi
    case cayKasigi
    case gram
    case mililitre

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .suBardagi: return KitchenMeasure.suBardagi.displayName
        case .cayBardagi: return KitchenMeasure.cayBardagi.displayName
        case .kahveFincani: return KitchenMeasure.kahveFincani.displayName
        case .yemekKasigi: return KitchenMeasure.yemekKasigi.displayName
        case .tatliKasigi: return KitchenMeasure.tatliKasigi.displayName
        case .cayKasigi: return KitchenMeasure.cayKasigi.displayName
        case .gram: return "gram"
        case .mililitre: return "ml"
        }
    }

    /// The household measure behind this unit, nil for gram and ml.
    public var measure: KitchenMeasure? {
        switch self {
        case .suBardagi: return .suBardagi
        case .cayBardagi: return .cayBardagi
        case .kahveFincani: return .kahveFincani
        case .yemekKasigi: return .yemekKasigi
        case .tatliKasigi: return .tatliKasigi
        case .cayKasigi: return .cayKasigi
        case .gram, .mililitre: return nil
        }
    }

    /// Millilitres in one unit; nil for gram (a weight).
    public var millilitres: Double? {
        switch self {
        case .gram: return nil
        case .mililitre: return 1
        default: return measure?.millilitres
        }
    }

    /// Household measures only, largest first (for reference tables).
    public static let householdMeasures: [KitchenConverterUnit] = [
        .suBardagi, .cayBardagi, .kahveFincani, .yemekKasigi, .tatliKasigi, .cayKasigi
    ]
}

// MARK: - Conversion

/// Volume ↔ volume, and volume ↔ weight for ingredients with a known density.
public enum KitchenConverter {
    /// Densities (g/ml) the converter needs on top of `KitchenUnits`.
    static let extraDensities: [String: Double] = [
        // 1 yemek kaşığı tereyağı ≈ 14 g.
        "tereyağı": 0.91,
        "bal": 1.4,
        "pekmez": 1.4,
        "mısır nişastası": 0.6
    ]

    /// Ingredients offered in the converter's picker, in display order.
    public static let commonIngredients: [String] = [
        "un", "şeker", "pudra şekeri", "pirinç", "bulgur", "kırmızı mercimek", "irmik", "tuz", "kakao",
        "mısır nişastası", "sıvı yağ", "zeytinyağı", "tereyağı", "süt", "su", "yoğurt", "bal"
    ]

    /// Density of `ingredient` in g/ml, or nil when unknown.
    public static func density(for ingredient: String) -> Double? {
        let canonical = TextNormalizer.normalizeIngredient(ingredient)
        guard !canonical.isEmpty else { return nil }
        if let extra = extraDensities[canonical] { return extra }
        return KitchenUnits.density(for: canonical)
    }

    /// Converts `value` from one unit to another. Weight ↔ volume needs an ingredient with a
    /// known density. Negative or non-finite values → nil.
    public static func convert(
        _ value: Double,
        from source: KitchenConverterUnit,
        to target: KitchenConverterUnit,
        ingredient: String? = nil
    ) -> Double? {
        guard value.isFinite, value >= 0 else { return nil }
        if source == target { return value }
        if let sourceMl = source.millilitres, let targetMl = target.millilitres {
            return value * sourceMl / targetMl
        }
        guard let ingredient, let gramsPerMl = density(for: ingredient), gramsPerMl > 0 else { return nil }
        if let sourceMl = source.millilitres, target == .gram {
            return value * sourceMl * gramsPerMl
        }
        if source == .gram, let targetMl = target.millilitres {
            return value / gramsPerMl / targetMl
        }
        return nil
    }
}

// MARK: - Oven temperatures

/// One row of the oven reference table. Fahrenheit and gas marks follow the usual cookbook table.
public struct OvenTemperature: Hashable, Identifiable, Sendable {
    public let celsius: Int
    /// Same result in a fan (turbo) oven: 20 °C lower.
    public let fanCelsius: Int
    public let fahrenheit: Int
    public let gasMark: String
    public let label: String
    public let usage: String

    public var id: Int { celsius }
}

public enum OvenTemperatures {
    static func row(_ celsius: Int, _ fahrenheit: Int, _ gasMark: String, _ label: String, _ usage: String) -> OvenTemperature {
        OvenTemperature(celsius: celsius, fanCelsius: celsius - 20, fahrenheit: fahrenheit,
                        gasMark: gasMark, label: label, usage: usage)
    }

    public static let table: [OvenTemperature] = [
        row(120, 250, "½", "Çok düşük", "Beze, kurutma"),
        row(140, 275, "1", "Çok düşük", "Yavaş pişen et"),
        row(150, 300, "2", "Düşük", "Kurabiye, beze"),
        row(160, 325, "3", "Orta-düşük", "Kurabiye, cheesecake"),
        row(180, 350, "4", "Orta", "Kek, börek"),
        row(190, 375, "5", "Orta", "Poğaça, tavuk"),
        row(200, 400, "6", "Orta-yüksek", "Fırın patates, sebze"),
        row(220, 425, "7", "Yüksek", "Pide, kızarmış sebze"),
        row(230, 450, "8", "Yüksek", "Pizza, lahmacun"),
        row(240, 475, "9", "Çok yüksek", "Pizza, ekmek")
    ]

    /// Exact °C → °F, rounded.
    public static func fahrenheit(fromCelsius celsius: Double) -> Int {
        Int((celsius * 9 / 5 + 32).rounded())
    }

    /// The table row closest to `celsius` (ties go to the lower row).
    public static func nearest(toCelsius celsius: Int) -> OvenTemperature? {
        table.min { abs($0.celsius - celsius) < abs($1.celsius - celsius) }
    }
}
