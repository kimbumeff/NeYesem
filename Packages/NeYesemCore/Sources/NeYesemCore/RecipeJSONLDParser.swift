import Foundation

/// Deterministic recipe extraction from web pages: finds schema.org `Recipe` objects in
/// `<script type="application/ld+json">` blocks (plain, arrays, `@graph`, nested `mainEntity`)
/// and reads name, description, yield, times, ingredients and instructions. No network here.
public enum RecipeJSONLDParser {
    static let maxDepth = 8

    /// The first recipe on the page that has a name and ingredients, or `nil`.
    /// Falls back to schema.org microdata (`RecipeMicrodataParser`) when no JSON-LD recipe exists.
    public static func parse(html: String) -> ImportedRecipeData? {
        for block in scriptBlocks(in: html) {
            if let recipe = parse(jsonLD: block), !recipe.title.isEmpty, !recipe.ingredientLines.isEmpty {
                return recipe
            }
        }
        return RecipeMicrodataParser.parse(html: html)
    }

    /// Reads one JSON-LD document. Tolerates HTML comments / CDATA wrappers and raw line breaks
    /// inside strings, which some sites emit.
    public static func parse(jsonLD: String) -> ImportedRecipeData? {
        guard let root = jsonObject(from: jsonLD), let node = findRecipeNode(in: root, depth: 0) else { return nil }
        return recipeData(from: node)
    }

    // MARK: Script blocks

    /// Bodies of all `<script … type="application/ld+json" …>` elements, in page order.
    static func scriptBlocks(in html: String) -> [String] {
        HTMLText.elements("script", in: html)
            .filter { $0.attributes.range(of: "ld+json", options: .caseInsensitive) != nil }
            .map { $0.content }
    }

    static func jsonObject(from block: String) -> Any? {
        var text = block.trimmingCharacters(in: .whitespacesAndNewlines)
        for wrapper in ["//<![CDATA[", "//]]>", "<!--", "-->", "<![CDATA[", "]]>"] {
            text = text.replacingOccurrences(of: wrapper, with: "")
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let data = text.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) {
            return object
        }
        // Raw control characters inside strings make the JSON invalid; spaces are harmless.
        let flattened = text.replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\t", with: " ")
        guard let data = flattened.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    // MARK: Finding the recipe

    static func findRecipeNode(in value: Any, depth: Int) -> [String: Any]? {
        guard depth < maxDepth else { return nil }
        if let list = value as? [Any] {
            for element in list {
                if let found = findRecipeNode(in: element, depth: depth + 1) { return found }
            }
            return nil
        }
        guard let dict = value as? [String: Any] else { return nil }
        if isRecipeType(dict["@type"]) { return dict }
        // Likely containers first, then everything else in a stable order.
        let preferred = ["@graph", "mainEntity", "mainEntityOfPage", "itemListElement", "item"]
        let others = dict.keys.filter { !preferred.contains($0) }.sorted()
        for key in preferred + others {
            guard let child = dict[key], child is [Any] || child is [String: Any] else { continue }
            if let found = findRecipeNode(in: child, depth: depth + 1) { return found }
        }
        return nil
    }

    /// "Recipe", "schema:Recipe", "http://schema.org/Recipe" or a list containing one of them.
    static func isRecipeType(_ value: Any?) -> Bool {
        if let list = value as? [Any] { return list.contains { isRecipeType($0) } }
        guard let type = value as? String else { return false }
        let lastPart = type.split(whereSeparator: { $0 == "/" || $0 == ":" || $0 == "#" }).last.map(String.init) ?? type
        return lastPart.lowercased() == "recipe"
    }

    // MARK: Fields

    static func recipeData(from node: [String: Any]) -> ImportedRecipeData {
        ImportedRecipeData(
            title: text(node["name"]) ?? text(node["headline"]) ?? "",
            summary: text(node["description"]) ?? "",
            servings: servings(node["recipeYield"] ?? node["yield"]),
            totalMinutes: totalMinutes(node),
            ingredientLines: ingredientLines(node["recipeIngredient"] ?? node["ingredients"]),
            steps: instructions(node["recipeInstructions"], depth: 0),
            categoryHints: texts(node["recipeCategory"]) + keywords(node["keywords"])
        )
    }

    /// One clean line of text from a string, number, list (first value) or `{ "@value" / "name" / "text" }`.
    static func text(_ value: Any?) -> String? {
        guard let value else { return nil }
        switch value {
        case let string as String:
            let cleaned = HTMLText.inlineText(string)
            return cleaned.isEmpty ? nil : cleaned
        case let list as [Any]:
            return list.lazy.compactMap { text($0) }.first
        case let dict as [String: Any]:
            return text(dict["@value"]) ?? text(dict["name"]) ?? text(dict["text"])
        default:
            if let number = number(value) { return formatted(number) }
            return nil
        }
    }

    static func texts(_ value: Any?) -> [String] {
        if let list = value as? [Any] { return list.compactMap { text($0) } }
        return text(value).map { [$0] } ?? []
    }

    static func keywords(_ value: Any?) -> [String] {
        texts(value).flatMap { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
            .filter { !$0.isEmpty }
    }

    /// Int, Double, NSNumber (Linux) or a numeric string.
    static func number(_ value: Any?) -> Double? {
        guard let value else { return nil }
        switch value {
        case let int as Int: return Double(int)
        case let double as Double: return double
        case let number as NSNumber: return number.doubleValue
        default: return nil
        }
    }

    static func formatted(_ number: Double) -> String {
        number == number.rounded() && abs(number) < 1e9 ? String(Int(number)) : String(number)
    }

    /// 4, "4", "4 kişilik", "4-6 servings", ["4", "4 porsiyon"] → 4. Zero or absurd values → `nil`.
    static func servings(_ value: Any?) -> Int? {
        if let list = value as? [Any] {
            return list.lazy.compactMap { servings($0) }.first
        }
        if let number = number(value) {
            guard number.isFinite, abs(number) < 1000 else { return nil }
            return valid(servings: Int(number.rounded()))
        }
        guard let string = value as? String else { return nil }
        let digits = string.drop { !($0.isASCII && $0.isNumber) }.prefix { $0.isASCII && $0.isNumber }
        return Int(digits).flatMap { valid(servings: $0) }
    }

    static func valid(servings: Int) -> Int? {
        (1...100).contains(servings) ? servings : nil
    }

    /// `totalTime`, else `prepTime + cookTime` (when at least one is known and non-zero).
    static func totalMinutes(_ node: [String: Any]) -> Int? {
        if let total = text(node["totalTime"]).flatMap(ISODurationParser.minutes(from:)), total > 0 {
            return total
        }
        let parts = ["prepTime", "cookTime", "performTime"].compactMap { key in
            text(node[key]).flatMap(ISODurationParser.minutes(from:))
        }
        let sum = parts.reduce(0, +)
        return sum > 0 ? sum : nil
    }

    static func ingredientLines(_ value: Any?) -> [String] {
        let raw: [String]
        if let list = value as? [Any] {
            raw = list.compactMap { text($0) }
        } else if let string = value as? String {
            raw = HTMLText.plainText(string).split(whereSeparator: \.isNewline).map(String.init)
        } else {
            raw = []
        }
        return raw.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// Steps from a string, a list of strings, `HowToStep`s, or `HowToSection`s with `itemListElement`.
    static func instructions(_ value: Any?, depth: Int) -> [String] {
        guard let value, depth < maxDepth else { return [] }
        if let string = value as? String { return stepLines(string) }
        if let list = value as? [Any] {
            return list.flatMap { instructions($0, depth: depth + 1) }
        }
        guard let dict = value as? [String: Any] else { return [] }
        if let items = dict["itemListElement"] { return instructions(items, depth: depth + 1) }
        if let stepText = dict["text"] { return instructions(stepText, depth: depth + 1) }
        if let name = dict["name"] as? String { return stepLines(name) }
        return []
    }

    /// Splits an instruction string into lines and drops list numbering ("1.", "2)", "Adım 3:").
    static func stepLines(_ html: String) -> [String] {
        HTMLText.plainText(html)
            .split(whereSeparator: \.isNewline)
            .map { strippingStepNumber(String($0)) }
            .filter { !$0.isEmpty }
    }

    static func strippingStepNumber(_ line: String) -> String {
        var text = Substring(line.trimmingCharacters(in: .whitespaces))
        for prefix in ["adım", "adim", "step"] where text.lowercased().hasPrefix(prefix) {
            // Only "Adım 3: …", never a word that merely starts with the prefix.
            let rest = text.dropFirst(prefix.count).drop(while: \.isWhitespace)
            if let first = rest.first, first.isASCII, first.isNumber { text = rest }
        }
        let digits = text.prefix { $0.isASCII && $0.isNumber }
        if !digits.isEmpty, digits.count <= 2 {
            let rest = text.dropFirst(digits.count)
            let afterMarker = rest.dropFirst()
            if let marker = rest.first, ".):-".contains(marker), afterMarker.first?.isWhitespace ?? true {
                text = afterMarker.drop(while: \.isWhitespace)
            }
        }
        return String(text).trimmingCharacters(in: .whitespaces)
    }
}
