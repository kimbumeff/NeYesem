import Foundation

// Turns raw model JSON (AI_SPEC §3 vision schema, §11 chef schema) into safe domain values.
// Pure and deterministic: the model is never trusted for quantities, units, categories or
// ingredient availability without validation.

/// Why a model answer could not be turned into domain values.
public enum AIResponseParsingError: Error, Equatable, Sendable {
    /// The answer was empty or only whitespace / code fences.
    case emptyResponse
    /// The answer is not JSON of the expected shape.
    case invalidJSON
    /// The recipe has no usable ingredients.
    case noIngredients
    /// The recipe has no usable steps.
    case noSteps
    /// The model refused (e.g. allergy conflict) and only returned warnings (AI_SPEC §12).
    case refused(warnings: [String])
}

/// A parsed AI Chef answer: the recipe plus metadata that does not fit `Recipe`.
public struct ChefParseResult: Equatable, Sendable {
    public let recipe: Recipe
    /// Normalized names of ingredients the user does not have (never claimed as inventory).
    public let missingIngredients: [String]
    /// Model warnings, trimmed and de-duplicated. Informational only.
    public let warnings: [String]

    public init(recipe: Recipe, missingIngredients: [String], warnings: [String]) {
        self.recipe = recipe
        self.missingIngredients = missingIngredients
        self.warnings = warnings
    }
}

public enum AIResponseParser {
    /// Quantities above this are treated as unreadable (OCR noise such as barcodes).
    public static let maxQuantity: Double = 100_000
    /// Only these may be assumed present without being in the pantry (AI_SPEC §11).
    public static let pantryStaples: Set<String> = ["tuz", "su", "sıvı yağ", "karabiber"]
    public static let servingsRange: ClosedRange<Int> = 1...12
    public static let cookingTimeRange: ClosedRange<Int> = 5...300
    public static let defaultServings = 2
    public static let defaultCookingTime = 30
    public static let defaultConfidence = 0.5
    static let maxNameLength = 60
    static let maxTitleLength = 80
    static let maxIngredients = 30
    static let maxSteps = 20
    static let maxTimerSeconds = 4 * 3600
    static let fallbackTitle = "Sana Özel Tarif"

    // MARK: - Vision

    /// Decodes the vision answer into reviewed-to-be scan results. Returns `[]` when the
    /// model saw nothing; throws when the answer is not usable JSON.
    public static func parseScan(_ text: String) throws(AIResponseParsingError) -> [ScannedItem] {
        let data = try jsonData(from: text)
        let raw: [ScanItemDTO]
        if let envelope = try? JSONDecoder().decode(ScanEnvelopeDTO.self, from: data) {
            raw = envelope.items?.values ?? []
        } else if let list = try? JSONDecoder().decode(LossyArray<ScanItemDTO>.self, from: data) {
            raw = list.values
        } else {
            throw .invalidJSON
        }
        return mergeDuplicates(raw.compactMap { scannedItem(from: $0) })
    }

    static func scannedItem(from dto: ScanItemDTO) -> ScannedItem? {
        let brand = cleanText(dto.brand)
        // "2L Pınar Süt" → name "süt", 2 L. The parser only reads numbers written in the text.
        let parsedName = cleanText(dto.name).flatMap { QuantityParser.parse(removingBrand(brand, from: $0)) }
        let parsedNormalized = cleanText(dto.normalizedName)
            .flatMap { QuantityParser.parse(removingBrand(brand, from: $0)) }
        var normalized = TextNormalizer.normalizeIngredient(parsedNormalized?.name ?? parsedName?.name ?? "")
        // Receipt shorthand the model left as printed ("SUT TAM YAGLI", "SALCA DOMATES"): the
        // market-name dictionary maps it to the pantry word (roadmap #56).
        if !TextNormalizer.knownIngredients.contains(normalized) {
            let printed = [dto.normalizedName, dto.name].compactMap { cleanText($0) }
            if let mapped = printed.lazy.compactMap({ MarketNameMapper.ingredient(from: $0) }).first {
                normalized = mapped
            }
        }
        guard isUsableName(normalized) else { return nil }

        var amount = sanitizedAmount(quantity: dto.quantity?.value, unitText: dto.unit)
        if amount.quantity == nil, dto.quantity?.value == nil,
           let written = parsedName ?? parsedNormalized, let quantity = written.quantity {
            amount = sanitizedAmount(quantity: quantity, unit: written.unit)
        }
        return ScannedItem(
            normalizedName: normalized,
            displayName: TextNormalizer.capitalizedTurkish(normalized),
            quantity: amount.quantity,
            unit: amount.unit,
            brand: brand,
            category: category(from: dto.category, name: normalized),
            confidence: confidence(dto.confidence?.value)
        )
    }

    /// Merges items with the same name when their package details do not contradict (AI_SPEC §7).
    public static func mergeDuplicates(_ items: [ScannedItem]) -> [ScannedItem] {
        var result: [ScannedItem] = []
        for item in items {
            if let index = result.firstIndex(where: { canMerge($0, item) }) {
                result[index] = merged(result[index], item)
            } else {
                result.append(item)
            }
        }
        return result
    }

    static func canMerge(_ lhs: ScannedItem, _ rhs: ScannedItem) -> Bool {
        guard lhs.normalizedName == rhs.normalizedName else { return false }
        guard lhs.quantity != nil, rhs.quantity != nil else { return true }
        return baseUnit(lhs.unit) == baseUnit(rhs.unit)
    }

    static func merged(_ lhs: ScannedItem, _ rhs: ScannedItem) -> ScannedItem {
        let amount: (quantity: Double?, unit: MeasureUnit?)
        if let lq = lhs.quantity, let rq = rhs.quantity {
            let left = toBase(lq, lhs.unit)
            let right = toBase(rq, rhs.unit)
            amount = sanitizedAmount(quantity: left.quantity + right.quantity, unit: left.unit)
        } else if lhs.quantity != nil {
            amount = (lhs.quantity, lhs.unit)
        } else {
            amount = (rhs.quantity, rhs.unit)
        }
        let brand: String?
        switch (lhs.brand, rhs.brand) {
        case let (left?, right?): brand = TextNormalizer.normalize(left) == TextNormalizer.normalize(right) ? left : nil
        case let (left, right): brand = left ?? right
        }
        return ScannedItem(
            id: lhs.id,
            normalizedName: lhs.normalizedName,
            displayName: lhs.displayName,
            quantity: amount.quantity,
            unit: amount.unit,
            brand: brand,
            category: lhs.category,
            confidence: max(lhs.confidence, rhs.confidence)
        )
    }

    // MARK: - Chef

    /// Decodes the AI Chef answer. `pantry` (normalized names the user has) lets the parser
    /// reject the model's claim that an ingredient is in the inventory when it is not.
    public static func parseChef(
        _ text: String,
        pantry: [String]? = nil
    ) throws(AIResponseParsingError) -> ChefParseResult {
        let data = try jsonData(from: text)
        guard let dto = try? JSONDecoder().decode(ChefDTO.self, from: data) else { throw .invalidJSON }
        let warnings = uniqueTexts(dto.warnings?.values ?? [])
        let pantrySet = pantry.map { Set($0.map(TextNormalizer.normalizeIngredient)) }

        let ingredients = recipeIngredients(dto.ingredients?.values ?? [], pantry: pantrySet)
        let steps = recipeSteps(dto.steps?.values ?? [])
        guard !ingredients.isEmpty else {
            if !warnings.isEmpty { throw .refused(warnings: warnings) }
            throw .noIngredients
        }
        guard !steps.isEmpty else { throw .noSteps }

        let recipe = Recipe(
            id: "ai-" + UUID().uuidString.lowercased(),
            title: limited(cleanText(dto.title), to: maxTitleLength) ?? fallbackTitle,
            summary: cleanText(dto.description) ?? "",
            category: recipeCategory(dto.category),
            cookingTimeMinutes: clamped(dto.cookingTimeMinutes?.value, to: cookingTimeRange, default: defaultCookingTime),
            difficulty: difficulty(dto.difficulty),
            servings: clamped(dto.servings?.value, to: servingsRange, default: defaultServings),
            ingredients: ingredients.map(\.ingredient),
            steps: steps,
            isAiGenerated: true
        )
        let missing = ingredients.filter { $0.isMissing && !$0.ingredient.isOptional }.map(\.ingredient.name)
        return ChefParseResult(recipe: recipe, missingIngredients: missing, warnings: warnings)
    }

    /// Convenience when only the recipe is needed.
    public static func parseRecipe(_ text: String, pantry: [String]? = nil) throws(AIResponseParsingError) -> Recipe {
        try parseChef(text, pantry: pantry).recipe
    }

    struct ParsedIngredient {
        let ingredient: RecipeIngredient
        let isMissing: Bool
    }

    static func recipeIngredients(_ dtos: [ChefIngredientDTO], pantry: Set<String>?) -> [ParsedIngredient] {
        var seen: Set<String> = []
        var result: [ParsedIngredient] = []
        for dto in dtos {
            guard let source = cleanText(dto.normalizedName) ?? cleanText(dto.name) else { continue }
            let name = TextNormalizer.normalizeIngredient(source)
            guard isUsableName(name), !seen.contains(name) else { continue }
            seen.insert(name)
            let amount = sanitizedAmount(quantity: dto.quantity?.value, unitText: dto.unit)
            let ingredient = RecipeIngredient(
                name: name,
                quantity: amount.quantity,
                unit: amount.quantity == nil ? nil : amount.unit,
                isOptional: dto.optional ?? false
            )
            result.append(ParsedIngredient(ingredient: ingredient, isMissing: isMissing(name, source: dto.source, pantry: pantry)))
            if result.count == maxIngredients { break }
        }
        return result
    }

    /// Availability is decided here, not by the model (AI_SPEC §9, §11).
    static func isMissing(_ name: String, source: String?, pantry: Set<String>?) -> Bool {
        if pantryStaples.contains(name) { return false }
        if let pantry {
            return !pantry.contains(name)
        }
        // Without a pantry snapshot only an explicit "inventory" claim counts as owned;
        // "pantry_assumption" for anything but the basic staples is treated as missing.
        return source.map(TextNormalizer.normalize) != "inventory"
    }

    static func recipeSteps(_ dtos: [ChefStepDTO]) -> [RecipeStep] {
        let ordered: [ChefStepDTO]
        if dtos.allSatisfy({ $0.order != nil }) {
            ordered = dtos.enumerated()
                .sorted { ($0.element.order ?? 0, $0.offset) < ($1.element.order ?? 0, $1.offset) }
                .map { $0.element }
        } else {
            ordered = dtos
        }
        let steps = ordered.compactMap { dto -> RecipeStep? in
            guard let instruction = cleanText(dto.instruction) else { return nil }
            return RecipeStep(instruction: instruction, timerSeconds: timerSeconds(dto.timerSeconds))
        }
        return Array(steps.prefix(maxSteps))
    }

    static func timerSeconds(_ value: Double?) -> Int? {
        guard let value, value.isFinite, value >= 1, value <= Double(maxTimerSeconds) else { return nil }
        return Int(value.rounded())
    }

    static func recipeCategory(_ text: String?) -> RecipeCategory {
        guard let text else { return .anaYemek }
        let key = foldedKey(text).replacingOccurrences(of: " ", with: "_")
        if let category = RecipeCategory(rawValue: key) { return category }
        let synonyms: [String: RecipeCategory] = [
            "breakfast": .kahvalti, "soup": .corba, "main": .anaYemek, "main_course": .anaYemek,
            "main_dish": .anaYemek, "dinner": .anaYemek, "lunch": .anaYemek, "salad": .salata,
            "pasta": .makarna, "snack": .atistirmalik, "dessert": .tatli, "drink": .icecek,
            "beverage": .icecek, "aperatif": .atistirmalik
        ]
        return synonyms[key] ?? .anaYemek
    }

    static func difficulty(_ text: String?) -> Difficulty {
        guard let text else { return .medium }
        switch foldedKey(text) {
        case "easy", "kolay": return .easy
        case "hard", "zor", "difficult": return .hard
        default: return .medium
        }
    }

    static func clamped(_ value: Double?, to range: ClosedRange<Int>, default fallback: Int) -> Int {
        guard let value, value.isFinite, value > 0 else { return fallback }
        let rounded = value.rounded()
        if rounded <= Double(range.lowerBound) { return range.lowerBound }
        if rounded >= Double(range.upperBound) { return range.upperBound }
        return Int(rounded)
    }

    // MARK: - Units & quantities

    /// Maps unit words (Turkish, English, abbreviations, enum raw values) to `MeasureUnit`.
    public static func unit(from text: String?) -> MeasureUnit? {
        guard let text else { return nil }
        let key = foldedKey(text)
        guard !key.isEmpty else { return nil }
        if let unit = unitAliases[key] { return unit }
        if key.hasSuffix("s"), let unit = unitAliases[String(key.dropLast())] { return unit }
        return nil
    }

    static let unitAliases: [String: MeasureUnit] = {
        var table: [String: MeasureUnit] = [:]
        let groups: [(MeasureUnit, [String])] = [
            (.litre, ["l", "lt", "ltr", "litre", "liter", "litresi", "litro"]),
            (.mililitre, ["ml", "mililitre", "millilitre", "milliliter", "mililiter", "cc"]),
            (.gram, ["g", "gr", "grm", "gram", "gramm", "gramme"]),
            (.kilogram, ["kg", "kgs", "kilo", "kilogram", "kilogramme"]),
            (.adet, ["adet", "tane", "ad", "piece", "pc", "pcs", "count", "unit", "item", "x"]),
            (.paket, ["paket", "pk", "pack", "package", "packet", "kutu", "box"]),
            (.demet, ["demet", "bunch"]),
            (.yemekKasigi, ["yemek kasigi", "yk", "tbsp", "tablespoon"]),
            (.tatliKasigi, ["tatli kasigi", "tk", "dessertspoon", "dessert spoon"]),
            (.cayKasigi, ["cay kasigi", "ck", "tsp", "teaspoon"]),
            (.suBardagi, ["su bardagi", "sb", "bardak", "cup"]),
            (.cayBardagi, ["cay bardagi", "cb"]),
            (.tutam, ["tutam", "pinch"]),
            (.dis, ["dis", "clove"])
        ]
        for (unit, words) in groups {
            for word in words { table[word] = unit }
        }
        for unit in MeasureUnit.allCases {
            table[AIResponseParser.foldedKey(unit.rawValue)] = unit
            table[AIResponseParser.foldedKey(unit.displayName)] = unit
        }
        return table
    }()

    /// Validates a model quantity. Unknown unit text → quantity dropped; no unit text and a
    /// whole number → a count (`adet`); fractional amounts without a unit → dropped.
    static func sanitizedAmount(quantity: Double?, unitText: String?) -> (quantity: Double?, unit: MeasureUnit?) {
        guard let quantity else { return (nil, nil) }
        if let unit = unit(from: unitText) {
            return sanitizedAmount(quantity: quantity, unit: unit)
        }
        let hasUnitText = !(unitText.map { foldedKey($0) } ?? "").isEmpty && !isNullWord(unitText)
        guard !hasUnitText, quantity.rounded() == quantity else { return (nil, nil) }
        return sanitizedAmount(quantity: quantity, unit: .adet)
    }

    static func sanitizedAmount(quantity: Double, unit: MeasureUnit?) -> (quantity: Double?, unit: MeasureUnit?) {
        guard let unit, quantity.isFinite, quantity > 0, quantity <= maxQuantity else { return (nil, nil) }
        let (canonical, canonicalUnit) = QuantityParser.canonicalize(quantity, unit)
        return (canonical, canonicalUnit)
    }

    static func baseUnit(_ unit: MeasureUnit?) -> MeasureUnit? {
        switch unit {
        case .litre: return .mililitre
        case .kilogram: return .gram
        default: return unit
        }
    }

    static func toBase(_ quantity: Double, _ unit: MeasureUnit?) -> (quantity: Double, unit: MeasureUnit?) {
        switch unit {
        case .litre: return (quantity * 1000, .mililitre)
        case .kilogram: return (quantity * 1000, .gram)
        default: return (quantity, unit)
        }
    }

    // MARK: - Text helpers

    static func category(from text: String?, name: String) -> FoodCategory {
        if let text, let category = FoodCategory(rawValue: TextNormalizer.normalize(text)), category != .diger {
            return category
        }
        return CategoryGuesser.guess(name)
    }

    static func confidence(_ value: Double?) -> Double {
        guard let value, value.isFinite else { return defaultConfidence }
        // Some answers use a 0–100 scale.
        let scaled = value > 1 && value <= 100 ? value / 100 : value
        return min(max(scaled, 0), 1)
    }

    static func removingBrand(_ brand: String?, from name: String) -> String {
        guard let brand else { return name }
        let brandTokens = Set(TextNormalizer.normalize(brand).split(separator: " "))
        let kept = TextNormalizer.normalize(name).split(separator: " ").filter { !brandTokens.contains($0) }
        return kept.isEmpty ? name : kept.joined(separator: " ")
    }

    static func isUsableName(_ name: String) -> Bool {
        !name.isEmpty && name.count <= maxNameLength && name.contains(where: \.isLetter)
    }

    /// Trimmed text, or nil for empty / "null"-like values.
    static func cleanText(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isNullWord(trimmed) else { return nil }
        return trimmed
    }

    static func isNullWord(_ text: String?) -> Bool {
        guard let text else { return true }
        return ["null", "nil", "none", "n/a", "yok", "-"].contains(TextNormalizer.normalize(text))
    }

    static func limited(_ text: String?, to length: Int) -> String? {
        guard let text else { return nil }
        return text.count <= length ? text : String(text.prefix(length)).trimmingCharacters(in: .whitespaces)
    }

    static func uniqueTexts(_ texts: [String]) -> [String] {
        var seen: Set<String> = []
        return texts.compactMap { cleanText($0) }.filter { seen.insert(TextNormalizer.normalize($0)).inserted }
    }

    /// Lowercase (Turkish rules), ASCII-folded, punctuation-free key: "Yemek Kaşığı" → "yemek kasigi".
    static func foldedKey(_ text: String) -> String {
        let folded = String(TextNormalizer.normalize(text).map { character -> Character in
            switch character {
            case "ç": return "c"
            case "ğ": return "g"
            case "ı": return "i"
            case "ö": return "o"
            case "ş": return "s"
            case "ü": return "u"
            case "_", "-", "/": return " "
            default: return character
            }
        })
        let cleaned = folded.filter { $0.isLetter || $0.isNumber || $0 == " " }
        return cleaned.split(separator: " ").joined(separator: " ")
    }

    // MARK: - JSON extraction

    /// Strips ```json fences / surrounding prose and returns the outermost JSON value.
    public static func extractJSON(_ text: String) -> String? {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let fenceStart = body.range(of: "```") {
            let afterFence = body[fenceStart.upperBound...]
            let contentStart = afterFence.firstIndex(of: "\n") ?? afterFence.startIndex
            let inner = body[contentStart...]
            let contentEnd = inner.range(of: "```")?.lowerBound ?? inner.endIndex
            body = String(inner[..<contentEnd]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let start = body.firstIndex(where: { $0 == "{" || $0 == "[" }) else { return nil }
        let closing: Character = body[start] == "{" ? "}" : "]"
        guard let end = body.lastIndex(of: closing), end > start else { return nil }
        return String(body[start...end])
    }

    static func jsonData(from text: String) throws(AIResponseParsingError) -> Data {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw .emptyResponse }
        guard let json = extractJSON(text), let data = json.data(using: .utf8) else { throw .invalidJSON }
        return data
    }
}

// MARK: - Lenient DTOs

/// A number that may arrive as a JSON number or a numeric string ("2", "1,5").
struct FlexibleNumber: Decodable {
    let value: Double?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = nil
        } else if let number = try? container.decode(Double.self) {
            value = number
        } else if let text = try? container.decode(String.self) {
            value = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
        } else {
            value = nil
        }
    }
}

/// Decodes an array, skipping elements that fail instead of failing the whole answer.
struct LossyArray<Element: Decodable>: Decodable {
    let values: [Element]

    private struct Skip: Decodable {
        init(from decoder: Decoder) throws {}
    }

    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var values: [Element] = []
        while !container.isAtEnd {
            if let value = try? container.decode(Element.self) {
                values.append(value)
            } else if (try? container.decode(Skip.self)) == nil {
                break
            }
        }
        self.values = values
    }
}

struct ScanEnvelopeDTO: Decodable {
    let items: LossyArray<ScanItemDTO>?
}

struct ScanItemDTO: Decodable {
    let name: String?
    let normalizedName: String?
    let quantity: FlexibleNumber?
    let unit: String?
    let brand: String?
    let category: String?
    let confidence: FlexibleNumber?
}

struct ChefDTO: Decodable {
    let title: String?
    let description: String?
    let category: String?
    let servings: FlexibleNumber?
    let cookingTimeMinutes: FlexibleNumber?
    let difficulty: String?
    let ingredients: LossyArray<ChefIngredientDTO>?
    let steps: LossyArray<ChefStepDTO>?
    let warnings: LossyArray<String>?
}

struct ChefIngredientDTO: Decodable {
    let name: String?
    let normalizedName: String?
    let quantity: FlexibleNumber?
    let unit: String?
    let source: String?
    let optional: Bool?
}

/// A step given either as `{"order":1,"instruction":"…","timerSeconds":60}` or a plain string.
struct ChefStepDTO: Decodable {
    let order: Double?
    let instruction: String?
    let timerSeconds: Double?

    private enum CodingKeys: String, CodingKey {
        case order, instruction, timerSeconds
    }

    init(from decoder: Decoder) throws {
        if let text = try? decoder.singleValueContainer().decode(String.self) {
            order = nil
            instruction = text
            timerSeconds = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        order = (try? container.decodeIfPresent(FlexibleNumber.self, forKey: .order))?.value
        instruction = try? container.decodeIfPresent(String.self, forKey: .instruction)
        timerSeconds = (try? container.decodeIfPresent(FlexibleNumber.self, forKey: .timerSeconds))?.value
    }
}
