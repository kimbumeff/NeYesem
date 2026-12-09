import Foundation

// MARK: - Model

/// The AI's estimate for a photographed, cooked plate. Values are rough guesses for one portion;
/// the UI always labels them as estimates.
public struct DishAnalysis: Codable, Hashable, Sendable {
    public let dishName: String
    /// Human portion text, e.g. "1 porsiyon (yaklaşık 300 g)".
    public let portion: String
    public let estimatedGrams: Int?
    public let nutrition: Nutrition
    /// 0...1.
    public let confidence: Double
    /// Short, friendly Turkish suggestions (max 4).
    public let tips: [String]
    /// Normalized ingredient names the model saw, used to find similar recipes.
    public let mainIngredients: [String]

    public static let maxTips = 4
    public static let maxIngredients = 10

    public init(
        dishName: String,
        portion: String,
        estimatedGrams: Int? = nil,
        nutrition: Nutrition,
        confidence: Double,
        tips: [String] = [],
        mainIngredients: [String] = []
    ) {
        self.dishName = dishName
        self.portion = portion
        self.estimatedGrams = estimatedGrams.flatMap { $0 > 0 ? $0 : nil }
        self.nutrition = nutrition
        self.confidence = confidence.isFinite ? min(max(confidence, 0), 1) : 0.5
        self.tips = Array(tips.prefix(Self.maxTips))
        self.mainIngredients = Array(mainIngredients.prefix(Self.maxIngredients))
    }

    public enum ConfidenceLevel: String, Sendable {
        case low, medium, high

        public var displayName: String {
            switch self {
            case .low: return "Düşük güven"
            case .medium: return "Orta güven"
            case .high: return "Yüksek güven"
            }
        }
    }

    public var confidenceLevel: ConfidenceLevel {
        if confidence >= 0.7 { return .high }
        if confidence >= 0.4 { return .medium }
        return .low
    }

    /// Share of energy from each macro (4/4/9 kcal per gram); all zero when there are no macros.
    public var macroEnergyShares: MacroEnergyShares {
        let protein = nutrition.protein * 4
        let carbs = nutrition.carbs * 4
        let fat = nutrition.fat * 9
        let total = protein + carbs + fat
        guard total > 0 else { return MacroEnergyShares(protein: 0, carbs: 0, fat: 0) }
        return MacroEnergyShares(protein: protein / total, carbs: carbs / total, fat: fat / total)
    }
}

public struct MacroEnergyShares: Equatable, Sendable {
    public let protein: Double
    public let carbs: Double
    public let fat: Double

    public init(protein: Double, carbs: Double, fat: Double) {
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
    }
}

// MARK: - Parsing

/// Validates the dish-analysis model answer. Numbers are clamped to plausible ranges; when the
/// calories are missing they are derived from the macros.
public enum DishAnalysisParser {
    static let maxKcal = 5000.0
    static let maxMacroGrams = 500.0
    static let maxGrams = 5000.0
    static let maxNameLength = 80
    static let maxTipLength = 200
    static let defaultPortion = "1 porsiyon"

    /// Throws `.invalidJSON` for unusable JSON and `.emptyResponse` when no dish was recognized.
    public static func parse(_ text: String) throws(AIResponseParsingError) -> DishAnalysis {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw .emptyResponse }
        guard let json = AIResponseParser.extractJSON(text), let data = json.data(using: .utf8),
              let dto = try? JSONDecoder().decode(DishDTO.self, from: data) else { throw .invalidJSON }
        guard let rawName = AIResponseParser.cleanText(dto.dishName) else { throw .emptyResponse }

        let protein = clamped(dto.protein?.value, max: maxMacroGrams)
        let carbs = clamped(dto.carbs?.value, max: maxMacroGrams)
        let fat = clamped(dto.fat?.value, max: maxMacroGrams)
        let fiber = clamped(dto.fiber?.value, max: maxMacroGrams)
        var kcal = clamped(dto.kcal?.value, max: maxKcal)
        if kcal == 0 { kcal = min(protein * 4 + carbs * 4 + fat * 9, maxKcal) }
        let grams = clamped(dto.estimatedGrams?.value, max: maxGrams)

        let ingredients = (dto.mainIngredients?.values ?? [])
            .compactMap { AIResponseParser.cleanText($0) }
            .map(TextNormalizer.normalizeIngredient)
            .filter { !$0.isEmpty }
        return DishAnalysis(
            dishName: String(rawName.prefix(maxNameLength)),
            portion: AIResponseParser.cleanText(dto.portion).map { String($0.prefix(maxNameLength)) } ?? defaultPortion,
            estimatedGrams: grams > 0 ? Int(grams.rounded()) : nil,
            nutrition: Nutrition(
                kcal: Int(kcal.rounded()),
                protein: rounded(protein),
                carbs: rounded(carbs),
                fat: rounded(fat),
                fiber: rounded(fiber)
            ),
            confidence: dto.confidence?.value ?? AIResponseParser.defaultConfidence,
            tips: AIResponseParser.uniqueTexts(dto.tips?.values ?? []).map { String($0.prefix(maxTipLength)) },
            mainIngredients: unique(ingredients)
        )
    }

    static func clamped(_ value: Double?, max upper: Double) -> Double {
        guard let value, value.isFinite, value > 0 else { return 0 }
        return min(value, upper)
    }

    /// One decimal place.
    static func rounded(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    static func unique(_ names: [String]) -> [String] {
        var seen: Set<String> = []
        return names.filter { seen.insert($0).inserted }
    }
}

struct DishDTO: Decodable {
    let dishName: String?
    let portion: String?
    let estimatedGrams: FlexibleNumber?
    let kcal: FlexibleNumber?
    let protein: FlexibleNumber?
    let carbs: FlexibleNumber?
    let fat: FlexibleNumber?
    let fiber: FlexibleNumber?
    let confidence: FlexibleNumber?
    let tips: LossyArray<String>?
    let mainIngredients: LossyArray<String>?
}

// MARK: - Similar recipes

/// Finds catalog recipes that look like the analysed dish: title words first, ingredients second.
public enum DishRecipeMatcher {
    static let titleWeight = 3
    static let exactTitleBonus = 10
    static let minimumScore = 2
    static let stopWords: Set<String> = ["ile", "ve", "usulu", "ev", "yapimi", "tabak", "tabagi", "porsiyon", "bir"]

    public static func similarRecipes(to analysis: DishAnalysis, in recipes: [Recipe], limit: Int = 6) -> [Recipe] {
        let dishTokens = titleTokens(analysis.dishName)
        let foldedName = TextSearch.fold(analysis.dishName)
        let scored = recipes.compactMap { recipe -> (Recipe, Int)? in
            let value = score(recipe, dishTokens: dishTokens, foldedName: foldedName, ingredients: analysis.mainIngredients)
            return value >= minimumScore ? (recipe, value) : nil
        }
        return scored
            .sorted { lhs, rhs in
                lhs.1 != rhs.1 ? lhs.1 > rhs.1 : TurkishCollation.areInIncreasingOrder(lhs.0.title, rhs.0.title)
            }
            .prefix(max(0, limit))
            .map { $0.0 }
    }

    static func score(_ recipe: Recipe, dishTokens: [String], foldedName: String, ingredients: [String]) -> Int {
        var score = 0
        if !foldedName.isEmpty, TextSearch.fold(recipe.title) == foldedName { score += exactTitleBonus }
        let recipeTokens = titleTokens(recipe.title)
        for token in dishTokens where recipeTokens.contains(where: { related($0, token) }) {
            score += titleWeight
        }
        let recipeNames = recipe.ingredients.map(\.name)
        for name in ingredients where recipeNames.contains(where: {
            $0 == name || IngredientMatcher.matches(pantry: name, recipe: $0)
        }) {
            score += 1
        }
        return score
    }

    /// Folded words of three letters or more, without filler words.
    static func titleTokens(_ title: String) -> [String] {
        TextSearch.fold(title)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count >= 3 && !stopWords.contains($0) }
    }

    /// Same word, or one is the other plus a suffix ("corba" / "corbasi", "mercimek" / "mercimekli").
    static func related(_ lhs: String, _ rhs: String) -> Bool {
        if lhs == rhs { return true }
        let (short, long) = lhs.count <= rhs.count ? (lhs, rhs) : (rhs, lhs)
        return short.count >= 4 && long.hasPrefix(short)
    }
}

// MARK: - Recipes like this one

/// "Benzer tarifler" under a recipe: other recipes sharing its main ingredients (Jaccard overlap
/// of non-staple ingredient names), same category first on ties.
public enum RecipeSimilarity {
    /// Pantry staples every recipe has; they say nothing about likeness.
    static let staples: Set<String> = [
        "su", "tuz", "karabiber", "pul biber", "sıvı yağ", "zeytinyağı", "tereyağı", "şeker", "un",
        "soğan", "sarımsak", "domates salçası", "biber salçası", "kimyon", "nane", "kekik"
    ]
    /// Below this overlap two recipes are not "similar".
    static let minimumOverlap = 0.25

    public static func similar(to recipe: Recipe, in recipes: [Recipe], limit: Int = 6) -> [Recipe] {
        let base = keyIngredients(recipe)
        guard !base.isEmpty else { return [] }
        let scored = recipes.compactMap { other -> (recipe: Recipe, score: Double)? in
            guard other.id != recipe.id else { return nil }
            let names = keyIngredients(other)
            let union = base.union(names).count
            guard union > 0 else { return nil }
            let overlap = Double(base.intersection(names).count) / Double(union)
            guard overlap >= minimumOverlap else { return nil }
            return (other, overlap + (other.category == recipe.category ? 0.05 : 0))
        }
        return scored
            .sorted { lhs, rhs in
                lhs.score != rhs.score
                    ? lhs.score > rhs.score
                    : TurkishCollation.areInIncreasingOrder(lhs.recipe.title, rhs.recipe.title)
            }
            .prefix(max(0, limit))
            .map(\.recipe)
    }

    static func keyIngredients(_ recipe: Recipe) -> Set<String> {
        Set(recipe.ingredients
            .filter { !$0.isOptional }
            .map { TextNormalizer.normalizeIngredient($0.name) }
            .filter { !$0.isEmpty && !staples.contains($0) })
    }
}
