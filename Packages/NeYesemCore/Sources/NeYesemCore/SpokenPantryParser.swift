import Foundation

/// One product heard in a spoken (or typed) list, e.g. "iki kilo domates" → domates, 2 kg.
public struct SpokenPantryItem: Equatable, Sendable {
    /// Canonical ingredient name, lowercase ("domates").
    public let name: String
    /// `nil` when no amount was said ("süt").
    public let quantity: Double?
    public let unit: MeasureUnit?
    public let category: FoodCategory

    public init(name: String, quantity: Double?, unit: MeasureUnit?, category: FoodCategory) {
        self.name = name
        self.quantity = quantity
        self.unit = quantity == nil ? nil : unit
        self.category = category
    }

    public var displayName: String { TextNormalizer.capitalizedTurkish(name) }
}

/// Deterministic parser for Turkish shopping-list speech: "iki kilo domates, bir litre süt ve on
/// yumurta". Understands number words (bir…dokuz, on…doksan, yüz, bin, compounds such as "iki yüz
/// elli"), "buçuk", "yarım", "çeyrek", digits ("1,5 kg"), units (kilo/kg/gram/litre/ml/adet/tane/
/// paket/demet/düzine) and "ve", "ile", commas or a new amount as separators. Amounts may also
/// follow the product ("domates iki kilo").
public enum SpokenPantryParser {
    struct UnitWord: Sendable {
        let unit: MeasureUnit
        let multiplier: Double
    }

    static let ones: [String: Int] = [
        "bir": 1, "bi": 1, "iki": 2, "üç": 3, "dört": 4, "beş": 5, "altı": 6, "yedi": 7, "sekiz": 8, "dokuz": 9
    ]
    static let tens: [String: Int] = [
        "on": 10, "yirmi": 20, "otuz": 30, "kırk": 40, "elli": 50, "altmış": 60, "yetmiş": 70,
        "seksen": 80, "doksan": 90
    ]
    static let fractions: [String: Double] = ["yarım": 0.5, "çeyrek": 0.25]

    static let unitWords: [String: UnitWord] = [
        "kilo": UnitWord(unit: .kilogram, multiplier: 1), "kg": UnitWord(unit: .kilogram, multiplier: 1),
        "kilogram": UnitWord(unit: .kilogram, multiplier: 1),
        "gram": UnitWord(unit: .gram, multiplier: 1), "gr": UnitWord(unit: .gram, multiplier: 1),
        "g": UnitWord(unit: .gram, multiplier: 1),
        "litre": UnitWord(unit: .litre, multiplier: 1), "lt": UnitWord(unit: .litre, multiplier: 1),
        "l": UnitWord(unit: .litre, multiplier: 1),
        "mililitre": UnitWord(unit: .mililitre, multiplier: 1), "ml": UnitWord(unit: .mililitre, multiplier: 1),
        "adet": UnitWord(unit: .adet, multiplier: 1), "tane": UnitWord(unit: .adet, multiplier: 1),
        "düzine": UnitWord(unit: .adet, multiplier: 12),
        "paket": UnitWord(unit: .paket, multiplier: 1), "kutu": UnitWord(unit: .paket, multiplier: 1),
        "şişe": UnitWord(unit: .paket, multiplier: 1), "kavanoz": UnitWord(unit: .paket, multiplier: 1),
        "poşet": UnitWord(unit: .paket, multiplier: 1),
        "demet": UnitWord(unit: .demet, multiplier: 1)
    ]

    static let separators: Set<String> = [",", "ve", "ile", "artı", "ayrıca", "sonra"]
    /// Words that carry no product meaning in a spoken list.
    static let fillers: Set<String> = [
        "de", "da", "biraz", "ekle", "ekleyelim", "ekler", "koy", "aldım", "aldık", "var", "lütfen",
        "şunları", "şunlar", "bunları", "dolaba", "dolabıma", "buzdolabına", "tane", "buçuk"
    ]

    /// Items in the order they were said. Same product and unit said twice are summed.
    public static func parse(_ transcript: String) -> [SpokenPantryItem] {
        let words = tokens(transcript)
        var segments: [Segment] = []
        var current = Segment()
        var index = 0

        func flush() {
            if !current.nameWords.isEmpty { segments.append(current) }
            current = Segment()
        }

        while index < words.count {
            let word = words[index]
            if word == "bir" || word == "bi", index + 1 < words.count, words[index + 1] == "de" || words[index + 1] == "da" {
                flush()
                index += 2
                continue
            }
            if separators.contains(word) {
                flush()
                index += 1
                continue
            }
            if let number = readNumber(words, from: index) {
                let after = index + number.consumed
                if !current.nameWords.isEmpty || current.amount != nil {
                    // "domates iki kilo" — an amount after the name that ends the phrase belongs to it.
                    let unitWord = after < words.count ? unitWords[words[after]] : nil
                    let end = after + (unitWord == nil ? 0 : 1)
                    let closesPhrase = end >= words.count || separators.contains(words[end])
                    if current.amount == nil, !current.nameWords.isEmpty, closesPhrase {
                        current.amount = number.value
                        current.unit = unitWord
                        index = end
                        continue
                    }
                    flush()
                }
                current.amount = number.value
                index = after
                continue
            }
            if word == "buçuk", let amount = current.amount {
                current.amount = amount + 0.5
                index += 1
                continue
            }
            if let unitWord = unitWords[word], word != "tane" || current.amount != nil {
                if current.nameWords.isEmpty, current.unit == nil {
                    current.unit = unitWord
                    index += 1
                    continue
                }
            }
            if !fillers.contains(word), unitWords[word] == nil {
                current.nameWords.append(word)
            }
            index += 1
        }
        flush()
        return merged(segments.compactMap(\.item))
    }

    // MARK: Segments

    struct Segment {
        var amount: Double?
        var unit: UnitWord?
        var nameWords: [String] = []

        var item: SpokenPantryItem? {
            let name = TextNormalizer.normalizeIngredient(nameWords.joined(separator: " "))
            guard !name.isEmpty else { return nil }
            let rawQuantity: Double?
            switch (amount, unit) {
            case let (amount?, unit?): rawQuantity = amount * unit.multiplier
            case let (amount?, nil): rawQuantity = amount
            case (nil, .some): rawQuantity = 1 * (unit?.multiplier ?? 1)
            case (nil, nil): rawQuantity = nil
            }
            let rawUnit: MeasureUnit? = rawQuantity == nil ? nil : (unit?.unit ?? .adet)
            let (quantity, finalUnit) = QuantityParser.canonicalize(rawQuantity, rawUnit)
            guard quantity.map({ $0 > 0 && $0.isFinite }) ?? true else { return nil }
            return SpokenPantryItem(
                name: name,
                quantity: quantity,
                unit: finalUnit,
                category: CategoryGuesser.guess(name)
            )
        }
    }

    static func merged(_ items: [SpokenPantryItem]) -> [SpokenPantryItem] {
        items.reduce(into: [SpokenPantryItem]()) { result, item in
            guard let index = result.firstIndex(where: { $0.name == item.name && $0.unit == item.unit }) else {
                result.append(item)
                return
            }
            let existing = result[index]
            let total: Double? = switch (existing.quantity, item.quantity) {
            case let (lhs?, rhs?): lhs + rhs
            case let (lhs?, nil): lhs
            case let (nil, rhs?): rhs
            case (nil, nil): nil
            }
            result[index] = SpokenPantryItem(name: existing.name, quantity: total, unit: existing.unit, category: existing.category)
        }
    }

    // MARK: Numbers

    /// Reads a number starting at `start`: digits ("2", "1.5"), words ("iki yüz elli"), fractions
    /// ("yarım"), each optionally followed by "buçuk". Returns the value and how many words it used.
    static func readNumber(_ words: [String], from start: Int) -> (value: Double, consumed: Int)? {
        guard start < words.count else { return nil }
        let first = words[start]
        var value: Double
        var consumed: Int
        if let digits = Double(first), first.first?.isNumber == true {
            value = digits
            consumed = 1
        } else if let fraction = fractions[first] {
            value = fraction
            consumed = 1
        } else if let spoken = readNumberWords(words, from: start) {
            value = Double(spoken.value)
            consumed = spoken.consumed
        } else {
            return nil
        }
        if start + consumed < words.count, words[start + consumed] == "buçuk" {
            value += 0.5
            consumed += 1
        }
        guard value > 0, value.isFinite else { return nil }
        return (value, consumed)
    }

    /// "on iki" = 12, "iki yüz elli" = 250, "bin beş yüz" = 1500. Stops at the first word that
    /// cannot continue the number ("iki üç" reads only "iki").
    static func readNumberWords(_ words: [String], from start: Int) -> (value: Int, consumed: Int)? {
        var total = 0
        var current = 0
        var nextAdditiveLimit = Int.max
        var consumed = 0
        while start + consumed < words.count {
            let word = words[start + consumed]
            if let one = ones[word] {
                guard one < nextAdditiveLimit else { break }
                current += one
                nextAdditiveLimit = 1
            } else if let ten = tens[word] {
                guard ten < nextAdditiveLimit else { break }
                current += ten
                nextAdditiveLimit = 10
            } else if word == "yüz" {
                guard current < 10, nextAdditiveLimit > 100 || current > 0 && nextAdditiveLimit == 1 else { break }
                current = max(current, 1) * 100
                nextAdditiveLimit = 100
            } else if word == "bin" {
                guard total == 0 else { break }
                total = max(current, 1) * 1000
                current = 0
                nextAdditiveLimit = 1000
            } else {
                break
            }
            consumed += 1
        }
        guard consumed > 0 else { return nil }
        return (total + current, consumed)
    }

    // MARK: Tokens

    /// Lowercase words; commas and other punctuation become "," separators, except a comma or dot
    /// between digits ("1,5" → "1.5"); digits and letters are split ("2kg" → "2 kg").
    static func tokens(_ text: String) -> [String] {
        let characters = Array(TextNormalizer.normalize(text))
        var output = ""
        for (index, character) in characters.enumerated() {
            let previous = index > 0 ? characters[index - 1] : nil
            let next = index + 1 < characters.count ? characters[index + 1] : nil
            if character == "," || character == "." {
                let betweenDigits = previous.map(isDigit) == true && next.map(isDigit) == true
                output += betweenDigits ? "." : " , "
                continue
            }
            if TextNormalizer.apostrophes.contains(character) { continue }
            guard character.isLetter || isDigit(character) else {
                output += [";", "!", "?", "\n", ":"].contains(character) ? " , " : " "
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
}
