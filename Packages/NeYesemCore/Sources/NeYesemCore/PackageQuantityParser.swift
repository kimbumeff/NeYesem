import Foundation

/// A package size read from a label, a barcode database or a product name ("1 L", "500 g", "10'lu").
public struct PackageQuantity: Equatable, Sendable {
    public let quantity: Double
    public let unit: MeasureUnit

    public init(quantity: Double, unit: MeasureUnit) {
        self.quantity = quantity
        self.unit = unit
    }
}

/// Reads package sizes the way they are printed on Turkish (and Open Food Facts) labels:
/// "1 L", "1lt", "500 gr", "1,5 kg", "1.000 g", "33 cl", "6 x 200 ml", "200 ml x 6", "10'lu",
/// "30 lu yumurta". Nothing is invented: text without a size gives `nil`.
public enum PackageQuantityParser {
    /// A product name split into the words that are left and the size found in it.
    public struct Parsed: Equatable, Sendable {
        /// Remaining words, normalized (Turkish lowercase, no punctuation), e.g. "pınar süt".
        public let name: String
        public let quantity: PackageQuantity?

        public init(name: String, quantity: PackageQuantity?) {
            self.name = name
            self.quantity = quantity
        }
    }

    struct UnitWord: Sendable {
        let unit: MeasureUnit
        let factor: Double
    }

    static let unitWords: [String: UnitWord] = [
        "l": UnitWord(unit: .litre, factor: 1), "lt": UnitWord(unit: .litre, factor: 1),
        "ltr": UnitWord(unit: .litre, factor: 1), "litre": UnitWord(unit: .litre, factor: 1),
        "liter": UnitWord(unit: .litre, factor: 1), "litro": UnitWord(unit: .litre, factor: 1),
        "ml": UnitWord(unit: .mililitre, factor: 1), "mililitre": UnitWord(unit: .mililitre, factor: 1),
        "cl": UnitWord(unit: .mililitre, factor: 10), "dl": UnitWord(unit: .mililitre, factor: 100),
        "g": UnitWord(unit: .gram, factor: 1), "gr": UnitWord(unit: .gram, factor: 1),
        "grm": UnitWord(unit: .gram, factor: 1), "gram": UnitWord(unit: .gram, factor: 1),
        "kg": UnitWord(unit: .kilogram, factor: 1), "kilo": UnitWord(unit: .kilogram, factor: 1),
        "kilogram": UnitWord(unit: .kilogram, factor: 1),
        "adet": UnitWord(unit: .adet, factor: 1), "ad": UnitWord(unit: .adet, factor: 1),
        "tane": UnitWord(unit: .adet, factor: 1),
        "paket": UnitWord(unit: .paket, factor: 1), "pk": UnitWord(unit: .paket, factor: 1),
        "pkt": UnitWord(unit: .paket, factor: 1),
        "demet": UnitWord(unit: .demet, factor: 1)
    ]

    /// "10'lu", "6'lı", "15'li", "4'lü" → a count of pieces.
    static let countSuffixes: Set<String> = ["lu", "lü", "li", "lı"]
    /// "1 L'lik", "500 gr'lık" — dropped after a unit.
    static let sizeSuffixes: Set<String> = ["lik", "lık", "luk", "lük"]
    static let multiplySigns: Set<String> = ["x"]
    static let maxQuantity: Double = 100_000

    /// The package size in `text`, or `nil` when none is written.
    public static func parse(_ text: String) -> PackageQuantity? {
        split(text).quantity
    }

    /// Splits "Pınar Süt 1L" into name "pınar süt" and 1 L.
    public static func split(_ text: String) -> Parsed {
        let words = tokens(text)
        let metric = findMetric(in: words)
        let count = findCount(in: words, skipping: metric?.range)
        let consumed = (metric?.range ?? []).union(count?.range ?? [])
        let name = words.enumerated()
            .filter { !consumed.contains($0.offset) }
            .map(\.element)
            .joined(separator: " ")
        return Parsed(name: name, quantity: combine(metric: metric?.quantity, count: count?.value))
    }

    // MARK: Tokens

    /// Turkish lowercase; digits and letters separated ("6x200ml" → "6 x 200 ml"); apostrophes split
    /// ("10'lu" → "10 lu"); other punctuation removed, except decimal separators inside numbers.
    static func tokens(_ text: String) -> [String] {
        let characters = Array(TextNormalizer.normalize(text))
        var output = ""
        for (index, character) in characters.enumerated() {
            let previous = index > 0 ? characters[index - 1] : nil
            let next = index + 1 < characters.count ? characters[index + 1] : nil
            if character == "," || character == "." {
                let betweenDigits = previous.map(isDigit) == true && next.map(isDigit) == true
                output.append(betweenDigits ? character : " ")
                continue
            }
            if character == "×" || character == "*" {
                output.append(" x ")
                continue
            }
            guard character.isLetter || isDigit(character) else {
                output.append(" ")
                continue
            }
            if let previous, (isDigit(previous) && character.isLetter) || (previous.isLetter && isDigit(character)) {
                output.append(" ")
            }
            output.append(character)
        }
        return output.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    // MARK: Matching

    private struct Metric {
        let quantity: PackageQuantity
        let range: Set<Int>
    }

    private struct Count {
        let value: Double
        let range: Set<Int>
    }

    /// First "number unit" (optionally "n x number unit" or "number unit x n").
    private static func findMetric(in words: [String]) -> Metric? {
        for index in words.indices {
            if let multipack = multipackFirst(words, at: index) { return multipack }
            guard index + 1 < words.count, let unitWord = unitWords[words[index + 1]],
                  let value = number(words[index], unit: unitWord.unit) else { continue }
            var amount = value * unitWord.factor
            var range: Set<Int> = [index, index + 1]
            // "200 ml x 6"
            if index + 3 < words.count, multiplySigns.contains(words[index + 2]),
               let packs = number(words[index + 3], unit: nil), packs >= 1, packs == packs.rounded() {
                amount *= packs
                range.formUnion([index + 2, index + 3])
            }
            if index + 2 < words.count, sizeSuffixes.contains(words[index + 2]) {
                range.insert(index + 2)
            }
            guard let quantity = make(amount, unitWord.unit) else { continue }
            return Metric(quantity: quantity, range: range)
        }
        return nil
    }

    /// "6 x 200 ml"
    private static func multipackFirst(_ words: [String], at index: Int) -> Metric? {
        guard index + 3 < words.count, multiplySigns.contains(words[index + 1]),
              let unitWord = unitWords[words[index + 3]],
              let packs = number(words[index], unit: nil), packs >= 1, packs == packs.rounded(),
              let size = number(words[index + 2], unit: unitWord.unit),
              let quantity = make(packs * size * unitWord.factor, unitWord.unit) else { return nil }
        return Metric(quantity: quantity, range: [index, index + 1, index + 2, index + 3])
    }

    /// "10'lu" → 10 pieces.
    private static func findCount(in words: [String], skipping: Set<Int>?) -> Count? {
        for index in words.indices where index + 1 < words.count {
            guard skipping?.contains(index) != true, countSuffixes.contains(words[index + 1]),
                  let value = number(words[index], unit: nil), value >= 1, value == value.rounded(),
                  value <= maxQuantity else { continue }
            return Count(value: value, range: [index, index + 1])
        }
        return nil
    }

    /// A size plus a count: bottles in a multipack add up ("0,5 L 12'li" = 6 L); for weights the
    /// printed weight is usually the whole pack ("10'lu 400 g"), so it is kept as is.
    private static func combine(metric: PackageQuantity?, count: Double?) -> PackageQuantity? {
        switch (metric, count) {
        case let (metric?, count?):
            guard metric.unit == .litre || metric.unit == .mililitre else { return metric }
            return make(metric.quantity * count, metric.unit) ?? metric
        case let (metric?, nil):
            return metric
        case let (nil, count?):
            return PackageQuantity(quantity: count, unit: .adet)
        case (nil, nil):
            return nil
        }
    }

    /// Validates and moves large metric amounts up (1000 ml → 1 L, 1500 g → 1,5 kg).
    private static func make(_ value: Double, _ unit: MeasureUnit) -> PackageQuantity? {
        guard value > 0, value.isFinite, value <= maxQuantity else { return nil }
        let (quantity, canonicalUnit) = QuantityParser.canonicalize(value, unit)
        guard let quantity, let canonicalUnit else { return nil }
        return PackageQuantity(quantity: (quantity * 1000).rounded() / 1000, unit: canonicalUnit)
    }

    /// "1,5" / "1.5" → 1.5; for grams and millilitres "1.000" is a thousands separator.
    static func number(_ token: String, unit: MeasureUnit?) -> Double? {
        guard let first = token.first, isDigit(first),
              token.allSatisfy({ isDigit($0) || $0 == "," || $0 == "." }) else { return nil }
        if unit == .gram || unit == .mililitre, let grouped = QuantityParser.thousandsValue(token) {
            return grouped
        }
        return Double(token.replacingOccurrences(of: ",", with: "."))
    }
}
