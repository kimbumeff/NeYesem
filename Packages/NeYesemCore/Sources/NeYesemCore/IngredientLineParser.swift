import Foundation

/// Turns one free-text ingredient line from a recipe page or note into a `RecipeIngredient`:
/// "2 su bardağı un", "1 tatlı kaşığı tuz", "200 g tereyağı", "½ limon", "Tuz (isteğe bağlı)",
/// "Un: 2 su bardağı". Quantities are only set when written; nothing is invented.
///
/// The ingredient name is normalized for matching (`TextNormalizer.normalizeIngredient`); when
/// that changed the wording ("orta boy patates" → "patates"), the original phrase is kept in
/// `note`, the same convention `CustomRecipeDraft` uses.
public enum IngredientLineParser {
    static let maxLineLength = 200
    static let maxNameLength = 60
    static let maxQuantity: Double = 100_000

    static let bulletCharacters: Set<Character> = [
        "-", "–", "—", "•", "*", "·", "▢", "□", "☐", "✓", "✔", "○", "●", "▪", "◦", ">"
    ]

    static let unicodeFractions: [Character: Double] = [
        "½": 0.5, "¼": 0.25, "¾": 0.75, "⅓": 1.0 / 3.0, "⅔": 2.0 / 3.0, "⅛": 0.125, "⅕": 0.2
    ]

    /// Turkish number words that start an amount ("yarım limon", "bir tutam tuz").
    static let numberWords: [String: Double] = [
        "yarım": 0.5, "çeyrek": 0.25, "bir": 1, "iki": 2, "üç": 3, "dört": 4, "beş": 5,
        "altı": 6, "yedi": 7, "sekiz": 8, "dokuz": 9
    ]

    /// Words between the amount and the unit that only describe it ("1 tepeleme yemek kaşığı").
    static let unitModifiers: Set<String> = ["silme", "tepeleme", "dolu", "dolusu", "kadar"]

    /// Unit words not covered by `AIResponseParser.unit(from:)`.
    static let extraUnits: [String: MeasureUnit] = ["bağ": .demet, "dilim": .adet]

    static let optionalMarkers: [String] = [
        "isteğe bağlı", "isteğe göre", "arzuya göre", "keyfe göre", "opsiyonel", "optional", "tercihen"
    ]

    /// Section headers that are not ingredients.
    static let headerWords: Set<String> = [
        "malzemeler", "malzeme", "ingredients", "yapılışı", "hazırlanışı", "tarif", "sos için", "hamur için"
    ]

    /// Every non-empty line that reads as an ingredient.
    public static func parseLines(_ text: String) -> [RecipeIngredient] {
        text.split(whereSeparator: \.isNewline).compactMap { parse(String($0)) }
    }

    /// `nil` for empty lines, section headers ("Hamuru için:") and lines without a usable name.
    public static func parse(_ line: String) -> RecipeIngredient? {
        var text = stripBullets(line.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !text.isEmpty, text.count <= maxLineLength, !text.hasSuffix(":") else { return nil }

        let lowered = TextNormalizer.normalize(text)
        let isOptional = optionalMarkers.contains { lowered.contains($0) }
        text = removingBracketed(text)
        text = beforeDescriptiveComma(text)

        var tokens = tokenize(text)
        if isOptional { tokens = tokens.filter { !optionalMarkerWords.contains($0) } }
        dropListNumbering(&tokens)
        guard !tokens.isEmpty else { return nil }

        let amount = leadingAmount(tokens) ?? trailingAmount(tokens)
        let nameTokens = amount?.nameTokens ?? tokens
        let phrase = nameTokens.joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ".,;:-–— "))
        guard !phrase.isEmpty, !headerWords.contains(phrase) else { return nil }

        let name = TextNormalizer.normalizeIngredient(phrase)
        guard name.contains(where: \.isLetter), name.count <= maxNameLength else { return nil }

        var quantity = amount?.quantity
        if let value = quantity, !(value > 0 && value <= maxQuantity) { quantity = nil }
        return RecipeIngredient(
            name: name,
            quantity: quantity,
            unit: quantity == nil ? nil : (amount?.unit ?? .adet),
            note: phrase == name ? nil : phrase,
            isOptional: isOptional
        )
    }

    // MARK: Cleaning

    /// Single words of the optional markers, removed from the name ("maydanoz isteğe bağlı").
    static let optionalMarkerWords: Set<String> = ["isteğe", "bağlı", "göre", "opsiyonel", "optional", "tercihen", "arzuya", "keyfe"]

    static func stripBullets(_ text: String) -> String {
        var result = Substring(text)
        while let first = result.first, bulletCharacters.contains(first) {
            result = result.dropFirst().drop(while: \.isWhitespace)
        }
        return String(result)
    }

    /// Drops "(…)" and "[…]" parts: preparation notes, alternatives, gram hints.
    static func removingBracketed(_ text: String) -> String {
        var output = ""
        var depth = 0
        for character in text {
            switch character {
            case "(", "[": depth += 1
            case ")" where depth > 0, "]" where depth > 0: depth -= 1
            default: if depth == 0 { output.append(character) }
            }
        }
        return output
    }

    /// "Domates, rendelenmiş" → "Domates". A comma between digits ("1,5 kg") is a decimal separator.
    static func beforeDescriptiveComma(_ text: String) -> String {
        let characters = Array(text)
        for index in characters.indices where characters[index] == "," {
            let previousIsDigit = index > 0 && characters[index - 1].isNumber
            let nextIsDigit = index + 1 < characters.count && characters[index + 1].isNumber
            if previousIsDigit && nextIsDigit { continue }
            let head = String(characters[..<index])
            // Keep "Un, 2 su bardağı"-style lines whole: the amount comes after the comma.
            let tail = String(characters[(index + 1)...]).trimmingCharacters(in: .whitespaces)
            if let first = tail.first, first.isNumber || unicodeFractions[first] != nil { continue }
            return head
        }
        return text
    }

    /// Turkish-lowercased words; digits glued to letters are split ("200g" → "200", "g").
    static func tokenize(_ text: String) -> [String] {
        let edges = CharacterSet(charactersIn: ".,;:!?\"'“”‘’")
        return TextNormalizer.normalize(text)
            .split(separator: " ")
            .map { raw -> String in
                let token = String(raw)
                // Keep "1." / "1)" for numbering detection, otherwise trim punctuation at the edges.
                return isListNumber(token) ? token : token.trimmingCharacters(in: edges)
            }
            .flatMap { splitGluedUnit($0) }
            .filter { !$0.isEmpty }
    }

    static func isListNumber(_ token: String) -> Bool {
        guard let last = token.last, last == "." || last == ")" else { return false }
        let digits = token.dropLast()
        return !digits.isEmpty && digits.allSatisfy { $0.isASCII && $0.isNumber }
    }

    static func splitGluedUnit(_ token: String) -> [String] {
        guard let first = token.first, first.isNumber || unicodeFractions[first] != nil else { return [token] }
        let numberPart = token.prefix { character in
            character.isNumber || unicodeFractions[character] != nil || ",./-–".contains(character)
        }
        let rest = token.dropFirst(numberPart.count)
        guard !rest.isEmpty, rest.allSatisfy(\.isLetter) else { return [token] }
        return [String(numberPart), String(rest)]
    }

    /// "1) 2 su bardağı un" / "1. 2 yumurta": a list number followed by the real amount.
    static func dropListNumbering(_ tokens: inout [String]) {
        guard tokens.count > 2,
              isListNumber(tokens[0]),
              number(from: tokens[1]) != nil else { return }
        tokens.removeFirst()
    }

    // MARK: Amounts

    struct Amount {
        let quantity: Double
        let unit: MeasureUnit?
        let nameTokens: [String]
    }

    /// Amount at the start: "2 su bardağı un", "bir buçuk su bardağı süt", "1 1/2 yk yağ".
    static func leadingAmount(_ tokens: [String]) -> Amount? {
        guard let parsed = quantity(in: tokens, from: 0) else { return nil }
        let measure = unit(in: tokens, from: parsed.1)
        return Amount(quantity: parsed.0, unit: measure.0, nameTokens: Array(tokens[measure.1...]))
    }

    /// Amount at the end: "Un: 2 su bardağı", "Tereyağı 200 g". Only when nothing follows the unit.
    static func trailingAmount(_ tokens: [String]) -> Amount? {
        guard tokens.count > 1 else { return nil }
        for start in 1..<tokens.count {
            guard let parsed = quantity(in: tokens, from: start) else { continue }
            let measure = unit(in: tokens, from: parsed.1)
            guard measure.1 == tokens.count else { return nil }
            return Amount(quantity: parsed.0, unit: measure.0, nameTokens: Array(tokens[..<start]))
        }
        return nil
    }

    /// Reads a number (digits, fractions, ranges, Turkish words, "buçuk") at `start`.
    static func quantity(in tokens: [String], from start: Int) -> (Double, Int)? {
        guard start < tokens.count else { return nil }
        var index = start
        var value: Double
        if let parsed = number(from: tokens[index]) {
            value = parsed
        } else if let word = numberWords[tokens[index]] {
            value = word
        } else {
            return nil
        }
        index += 1
        // "1 1/2", "1 ½"
        if index < tokens.count, value == value.rounded(), let fraction = number(from: tokens[index]), fraction < 1 {
            value += fraction
            index += 1
        }
        if index < tokens.count, tokens[index] == "buçuk" {
            value += 0.5
            index += 1
        }
        // "2 - 3 adet": keep the lower bound, skip the rest of the range.
        if index + 1 < tokens.count, ["-", "–", "—", "ile", "veya"].contains(tokens[index]),
           number(from: tokens[index + 1]) != nil || numberWords[tokens[index + 1]] != nil {
            index += 2
        }
        return (value, index)
    }

    /// Unit right after the amount, skipping modifiers like "tepeleme". Two-word units first.
    static func unit(in tokens: [String], from start: Int) -> (MeasureUnit?, Int) {
        var index = start
        while index < tokens.count, unitModifiers.contains(tokens[index]) { index += 1 }
        guard index < tokens.count else { return (nil, start) }
        if index + 1 < tokens.count,
           let unit = AIResponseParser.unit(from: tokens[index] + " " + tokens[index + 1]),
           tokens[index].count > 1 {
            return (unit, index + 2)
        }
        if let unit = extraUnits[tokens[index]] ?? AIResponseParser.unit(from: tokens[index]) {
            return (unit, index + 1)
        }
        return (nil, start)
    }

    /// "2", "1,5", "1.5", "1/2", "½", "1½", "2-3" (→ 2). `nil` for anything else.
    static func number(from raw: String) -> Double? {
        var token = raw
        while token.hasSuffix(".") || token.hasSuffix(")") { token.removeLast() }
        guard let first = token.first else { return nil }
        if token.count == 1, let fraction = unicodeFractions[first] { return fraction }
        if let last = token.last, let fraction = unicodeFractions[last], token.count > 1 {
            guard let whole = plainNumber(String(token.dropLast())) else { return nil }
            return whole + fraction
        }
        for separator in ["-", "–", "—"] where token.contains(separator) {
            guard let lower = token.components(separatedBy: separator).first, !lower.isEmpty else { return nil }
            return number(from: lower)
        }
        let parts = token.split(separator: "/", omittingEmptySubsequences: false)
        if parts.count == 2 {
            guard let numerator = plainNumber(String(parts[0])),
                  let denominator = plainNumber(String(parts[1])), denominator > 0 else { return nil }
            return numerator / denominator
        }
        return plainNumber(token)
    }

    static func plainNumber(_ text: String) -> Double? {
        guard !text.isEmpty,
              text.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "," || $0 == ".") }),
              text.first?.isNumber == true else { return nil }
        let normalized = text.replacingOccurrences(of: ",", with: ".")
        guard normalized.filter({ $0 == "." }).count <= 1, let value = Double(normalized), value.isFinite else {
            return nil
        }
        return value
    }
}
