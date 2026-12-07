import Foundation

// MARK: - Text normalization

public enum TextNormalizer {
    /// Canonical spellings for common variants. Keys must already be `normalize`d.
    static let aliases: [String: String] = [
        "kuru soğan": "soğan",
        "yumurtalar": "yumurta",
        "domatesler": "domates",
        "zeytin yağı": "zeytinyağı",
        "sızma zeytinyağı": "zeytinyağı",
        "tere yağı": "tereyağı",
        "salça": "domates salçası",
        "ayçiçek yağı": "sıvı yağ",
        "ayçiçeği yağı": "sıvı yağ",
        "mısırözü yağı": "sıvı yağ",
        "kaşar": "kaşar peyniri",
        "toz biber": "pul biber",
        "sarımsaklar": "sarımsak",
        "patatesler": "patates",
        "spagetti": "makarna",
        "penne": "makarna"
    ]

    /// Lowercases with Turkish rules (I→ı, İ→i), trims and collapses whitespace.
    public static func normalize(_ text: String) -> String {
        // Character-level mapping avoids Foundation canonical-equivalence surprises with İ (U+0130).
        let turkishSafe = String(text.map { character -> Character in
            switch character {
            case "I": return "ı"
            case "İ": return "i"
            default: return character
            }
        }).lowercased()
        return turkishSafe
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    /// Normalizes and maps known aliases to the canonical ingredient vocabulary.
    public static func normalizeIngredient(_ text: String) -> String {
        let base = normalize(text)
        return aliases[base] ?? base
    }

    /// Uppercases the first letter using Turkish rules (i→İ, ı→I).
    public static func capitalizedTurkish(_ text: String) -> String {
        guard let first = text.first else { return text }
        let head: String
        switch first {
        case "i": head = "İ"
        case "ı": head = "I"
        default: head = String(first).uppercased()
        }
        return head + text.dropFirst()
    }

    /// True when `phrase` appears in `text` as whole word(s), e.g. "un" in "galeta un" but not in "tuzsuz".
    public static func containsWord(_ text: String, _ phrase: String) -> Bool {
        guard !phrase.isEmpty else { return false }
        let padded = " \(text) "
        return padded.contains(" \(phrase) ")
    }
}

// MARK: - Quantity parsing

public struct ParsedItem: Equatable, Sendable {
    public let name: String
    public let quantity: Double?
    public let unit: MeasureUnit?

    public init(name: String, quantity: Double?, unit: MeasureUnit?) {
        self.name = name
        self.quantity = quantity
        self.unit = unit
    }
}

public enum QuantityParser {
    static let unitWords: [String: MeasureUnit] = [
        "l": .litre, "lt": .litre, "litre": .litre, "litro": .litre,
        "ml": .mililitre, "mililitre": .mililitre,
        "g": .gram, "gr": .gram, "gram": .gram,
        "kg": .kilogram, "kilo": .kilogram, "kilogram": .kilogram,
        "adet": .adet, "tane": .adet,
        "paket": .paket, "pk": .paket,
        "demet": .demet
    ]

    /// Parses free text like "2L süt", "2000 ml süt", "Domates 1,5 kg" or "Yoğurt".
    /// Quantity and unit stay `nil` unless they are explicitly present — never invented.
    public static func parse(_ text: String) -> ParsedItem? {
        let tokens = TextNormalizer.normalize(text).split(separator: " ").map(String.init)
        var nameTokens: [String] = []
        var quantity: Double?
        var unit: MeasureUnit?
        var index = 0

        while index < tokens.count {
            let token = tokens[index]
            if quantity == nil, let (value, inlineUnit) = splitNumber(token) {
                quantity = value
                if let inlineUnit {
                    unit = inlineUnit
                } else if index + 1 < tokens.count, let next = unitWords[tokens[index + 1]] {
                    unit = next
                    index += 1
                } else {
                    unit = .adet
                }
            } else {
                nameTokens.append(token)
            }
            index += 1
        }

        let name = TextNormalizer.normalizeIngredient(nameTokens.joined(separator: " "))
        guard !name.isEmpty else { return nil }
        let (q, u) = canonicalize(quantity, unit)
        return ParsedItem(name: name, quantity: q, unit: u)
    }

    /// Splits "2l" / "1,5" / "500g" into number + optional unit. Returns nil if not numeric.
    private static func splitNumber(_ token: String) -> (Double, MeasureUnit?)? {
        let digits = token.prefix(while: { $0.isNumber || $0 == "," || $0 == "." })
        guard !digits.isEmpty, let value = Double(digits.replacingOccurrences(of: ",", with: ".")) else {
            return nil
        }
        let suffix = String(token.dropFirst(digits.count))
        if suffix.isEmpty { return (value, nil) }
        guard let unit = unitWords[suffix] else { return nil }
        return (value, unit)
    }

    /// Converts large metric amounts to the bigger unit (2000 ml → 2 L, 1500 g → 1,5 kg).
    static func canonicalize(_ quantity: Double?, _ unit: MeasureUnit?) -> (Double?, MeasureUnit?) {
        guard let quantity, let unit else { return (quantity, unit) }
        switch unit {
        case .mililitre where quantity >= 1000: return (quantity / 1000, .litre)
        case .gram where quantity >= 1000: return (quantity / 1000, .kilogram)
        default: return (quantity, unit)
        }
    }
}

// MARK: - Formatting

public enum QuantityFormatter {
    /// "1,5 kg", "2 L", "3 adet". Returns nil when quantity is unknown.
    public static func format(_ quantity: Double?, _ unit: MeasureUnit?) -> String? {
        guard let quantity else { return nil }
        let number = formatNumber(quantity)
        guard let unit else { return number }
        return "\(number) \(unit.displayName)"
    }

    static func formatNumber(_ value: Double) -> String {
        if value.rounded() == value, abs(value) < 1e9 {
            return String(Int(value))
        }
        let rounded = (value * 100).rounded() / 100
        return String(rounded).replacingOccurrences(of: ".", with: ",")
    }
}

// MARK: - Category guessing

public enum CategoryGuesser {
    /// Ordered: earlier entries win. Matching is whole-word on the normalized name.
    static let rules: [(FoodCategory, [String])] = [
        (.balikDeniz, ["balık", "balığı", "somon", "hamsi", "levrek", "çipura", "karides", "midye", "kalamar", "uskumru"]),
        (.etTavuk, ["et", "kıyma", "tavuk", "but", "göğsü", "kuşbaşı", "sucuk", "pastırma", "köfte", "hindi", "bonfile", "kanat", "salam", "sosis"]),
        (.sutUrunleri, ["süt", "yoğurt", "peynir", "peyniri", "kaşar", "lor", "tereyağı", "krema", "kaymak", "labne", "ayran"]),
        (.kahvaltilik, ["zeytin", "bal", "reçel", "pekmez", "tahin", "yumurta", "fındık ezmesi"]),
        (.bakliyat, ["mercimek", "nohut", "fasulye", "barbunya", "bezelye", "börülce", "bakla"]),
        (.kuruGida, ["makarna", "pirinç", "bulgur", "şehriye", "erişte", "yulaf", "irmik", "kuskus"]),
        (.firin, ["ekmek", "lavaş", "yufka", "simit", "pide", "tortilla", "galeta"]),
        (.tatliMalzemeleri, ["kakao", "çikolata", "vanilya", "kabartma tozu", "jelatin", "pudra şekeri"]),
        (.atistirmalik, ["cips", "kraker", "bisküvi", "kuruyemiş", "ceviz", "badem", "fındık", "leblebi"]),
        (.icecek, ["su", "maden suyu", "meyve suyu", "çay", "kahve", "gazoz", "kola"]),
        (.temelMalzemeler, ["tuz", "şeker", "un", "sıvı yağ", "zeytinyağı", "sirke", "salça", "domates salçası", "biber salçası", "karabiber", "pul biber", "kimyon", "nane", "kekik", "maya", "soya sosu"]),
        (.sebzeMeyve, ["domates", "biber", "soğan", "sarımsak", "patates", "havuç", "salatalık", "patlıcan", "kabak", "ıspanak", "marul", "maydanoz", "dereotu", "limon", "elma", "muz", "portakal", "mantar", "brokoli", "lahana", "pırasa", "taze fasulye", "roka", "avokado", "çilek", "nar", "kereviz", "turp", "mısır"])
    ]

    public static func guess(_ name: String) -> FoodCategory {
        let normalized = TextNormalizer.normalizeIngredient(name)
        // Prefer the longest matching keyword so "domates salçası" beats "domates".
        var best: (FoodCategory, Int)?
        for (category, keywords) in rules {
            for keyword in keywords where TextNormalizer.containsWord(normalized, keyword) {
                if keyword.count > (best?.1 ?? 0) {
                    best = (category, keyword.count)
                }
            }
        }
        return best?.0 ?? .diger
    }
}
