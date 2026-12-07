import Foundation

// MARK: - Nutrition

/// Per-serving nutrition estimate. Grams for macros, kilocalories for energy.
public struct Nutrition: Codable, Hashable, Sendable {
    public let kcal: Int
    public let protein: Double
    public let carbs: Double
    public let fat: Double
    public let fiber: Double

    public init(kcal: Int, protein: Double, carbs: Double, fat: Double, fiber: Double = 0) {
        self.kcal = max(0, kcal)
        self.protein = max(0, protein)
        self.carbs = max(0, carbs)
        self.fat = max(0, fat)
        self.fiber = max(0, fiber)
    }

    private enum CodingKeys: String, CodingKey {
        case kcal, protein, carbs, fat, fiber
    }

    /// Tolerates `kcal` written as a decimal (`350.0`) and a missing `fiber`.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let kcal: Int
        if let whole = try? c.decode(Int.self, forKey: .kcal) {
            kcal = whole
        } else {
            let value = try c.decode(Double.self, forKey: .kcal)
            guard value.isFinite else {
                throw DecodingError.dataCorruptedError(forKey: .kcal, in: c, debugDescription: "kcal is not finite")
            }
            kcal = Int(value.rounded())
        }
        self.init(
            kcal: kcal,
            protein: try c.decode(Double.self, forKey: .protein),
            carbs: try c.decode(Double.self, forKey: .carbs),
            fat: try c.decode(Double.self, forKey: .fat),
            fiber: try c.decodeIfPresent(Double.self, forKey: .fiber) ?? 0
        )
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(kcal, forKey: .kcal)
        try c.encode(protein, forKey: .protein)
        try c.encode(carbs, forKey: .carbs)
        try c.encode(fat, forKey: .fat)
        try c.encode(fiber, forKey: .fiber)
    }
}

// MARK: - Occasions

/// When a recipe fits. Raw values are persisted (recipes.json, Firestore) and must never change.
public enum RecipeOccasion: String, Codable, CaseIterable, Sendable {
    case hizli, butce, misafir, ramazan, bayram, kis, yaz, cocuk, sporcu, hafif

    public var displayName: String {
        switch self {
        case .hizli: return "Hızlı"
        case .butce: return "Bütçe Dostu"
        case .misafir: return "Misafir Sofrası"
        case .ramazan: return "Ramazan"
        case .bayram: return "Bayram"
        case .kis: return "Kış"
        case .yaz: return "Yaz"
        case .cocuk: return "Çocuklar İçin"
        case .sporcu: return "Sporcu"
        case .hafif: return "Hafif"
        }
    }

    public var emoji: String {
        switch self {
        case .hizli: return "⚡️"
        case .butce: return "💰"
        case .misafir: return "🍽️"
        case .ramazan: return "🌙"
        case .bayram: return "🎉"
        case .kis: return "❄️"
        case .yaz: return "☀️"
        case .cocuk: return "🧒"
        case .sporcu: return "💪"
        case .hafif: return "🥗"
        }
    }

    /// Known occasions among `rawValues`, in order and without duplicates; unknown values are dropped.
    public static func known(fromRawValues rawValues: [String]) -> [RecipeOccasion] {
        var seen = Set<RecipeOccasion>()
        return rawValues.compactMap(RecipeOccasion.init(rawValue:)).filter { seen.insert($0).inserted }
    }
}

// MARK: - Regions

/// Regional cuisine of Türkiye. Raw values are persisted and must never change.
public enum CuisineRegion: String, Codable, CaseIterable, Sendable {
    case karadeniz
    case ege
    case akdeniz
    case icAnadolu = "ic_anadolu"
    case doguAnadolu = "dogu_anadolu"
    case guneydogu
    case marmara
    case genel

    public var displayName: String {
        switch self {
        case .karadeniz: return "Karadeniz"
        case .ege: return "Ege"
        case .akdeniz: return "Akdeniz"
        case .icAnadolu: return "İç Anadolu"
        case .doguAnadolu: return "Doğu Anadolu"
        case .guneydogu: return "Güneydoğu Anadolu"
        case .marmara: return "Marmara"
        case .genel: return "Türkiye Geneli"
        }
    }

    public var emoji: String {
        switch self {
        case .karadeniz: return "🌊"
        case .ege: return "🫒"
        case .akdeniz: return "🍋"
        case .icAnadolu: return "🌾"
        case .doguAnadolu: return "🏔️"
        case .guneydogu: return "🌶️"
        case .marmara: return "🌉"
        case .genel: return "🇹🇷"
        }
    }
}
