import Foundation

// MARK: - Matching

public enum MatchTier: Sendable {
    /// "Dolabımdakilerle" — nothing required is missing.
    case canCookNow
    /// "1 Malzeme Al" — exactly one ingredient type is missing.
    case oneMissing
    case moreMissing
}

public struct RecipeMatch: Identifiable, Hashable, Sendable {
    public let recipe: Recipe
    public let owned: [RecipeIngredient]
    public let missing: [RecipeIngredient]

    public var id: String { recipe.id }
    public var ownedCount: Int { owned.count }
    public var missingCount: Int { missing.count }

    /// Share of required ingredients the user already has (0...1).
    public var score: Double {
        let total = owned.count + missing.count
        return total == 0 ? 1 : Double(owned.count) / Double(total)
    }

    public var tier: MatchTier {
        switch missing.count {
        case 0: return .canCookNow
        case 1: return .oneMissing
        default: return .moreMissing
        }
    }

    /// Natural-language summary per spec ("3 malzemen var", "1 malzeme eksik").
    public var summaryText: String {
        if missing.isEmpty { return "Tüm malzemeler dolabında" }
        if owned.isEmpty { return "\(missing.count) malzeme eksik" }
        return "\(owned.count) malzemen var · \(missing.count) malzeme eksik"
    }

    /// True if the given ingredient is satisfied by the user's inventory.
    public func isOwned(_ ingredient: RecipeIngredient) -> Bool {
        owned.contains(ingredient)
    }
}

/// Deterministic, presence-based recipe matching. No AI call involved.
public struct RecipeMatcher: Sendable {
    /// Ingredients every kitchen is assumed to have.
    public let alwaysAvailable: Set<String>

    public init(alwaysAvailable: Set<String> = ["su"]) {
        self.alwaysAvailable = alwaysAvailable
    }

    public func match(_ recipe: Recipe, inventory: [InventoryItem]) -> RecipeMatch {
        match(recipe, ownedNames: Self.ownedNames(inventory))
    }

    public func rank(_ recipes: [Recipe], inventory: [InventoryItem]) -> [RecipeMatch] {
        let names = Self.ownedNames(inventory)
        return recipes
            .map { match($0, ownedNames: names) }
            .sorted { lhs, rhs in
                if lhs.missingCount != rhs.missingCount { return lhs.missingCount < rhs.missingCount }
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.recipe.title < rhs.recipe.title
            }
    }

    func match(_ recipe: Recipe, ownedNames: Set<String>) -> RecipeMatch {
        let required = recipe.ingredients.filter {
            !$0.isOptional && !alwaysAvailable.contains(TextNormalizer.normalizeIngredient($0.name))
        }
        let isOwned: (RecipeIngredient) -> Bool = { ingredient in
            ingredient.acceptedNames.contains { ownedNames.contains(TextNormalizer.normalizeIngredient($0)) }
        }
        return RecipeMatch(
            recipe: recipe,
            owned: required.filter(isOwned),
            missing: required.filter { !isOwned($0) }
        )
    }

    static func ownedNames(_ inventory: [InventoryItem]) -> Set<String> {
        Set(inventory.map { TextNormalizer.normalizeIngredient($0.normalizedName) })
    }
}

// MARK: - Allergy & dislikes (deterministic, never delegated to AI)

public enum AllergyGuard {
    static let keywords: [Allergen: [String]] = [
        .gluten: ["un", "buğday unu", "tam buğday unu", "ekmek", "makarna", "bulgur", "irmik", "yufka", "şehriye", "lavaş", "galeta unu",
                  "erişte", "kuskus", "bisküvi", "arpa", "pide", "simit", "tortilla", "mantı", "kadayıf", "çavdar"],
        .sut: ["süt", "yoğurt", "peynir", "peyniri", "kaşar", "lor", "tereyağı", "krema", "kaymak", "labne",
               "ayran", "beşamel", "süzme yoğurt"],
        .yumurta: ["yumurta", "mayonez"],
        .kuruyemis: ["fındık", "ceviz", "badem", "fıstık", "antep fıstığı", "kaju", "çam fıstığı"],
        .balik: ["balık", "balığı", "somon", "hamsi", "levrek", "çipura", "uskumru", "sardalya"],
        .kabuklu: ["karides", "midye", "yengeç", "ıstakoz", "kalamar"],
        .soya: ["soya", "soya sosu", "tofu"],
        .susam: ["susam", "tahin"]
    ]

    /// Allergens present in any ingredient or its substitutes.
    public static func allergens(in recipe: Recipe) -> Set<Allergen> {
        let names = recipe.ingredients.flatMap(\.acceptedNames).map(TextNormalizer.normalizeIngredient)
        var found: Set<Allergen> = []
        for (allergen, words) in keywords {
            if names.contains(where: { name in words.contains { TextNormalizer.containsWord(name, $0) } }) {
                found.insert(allergen)
            }
        }
        return found
    }

    public static func isSafe(_ recipe: Recipe, for preferences: UserPreferences) -> Bool {
        allergens(in: recipe).isDisjoint(with: preferences.allergies)
    }

    public static func containsDisliked(_ recipe: Recipe, disliked: [String]) -> Bool {
        let dislikedNames = disliked.map(TextNormalizer.normalizeIngredient).filter { !$0.isEmpty }
        let names = recipe.ingredients.map { TextNormalizer.normalizeIngredient($0.name) }
        return names.contains { name in dislikedNames.contains { TextNormalizer.containsWord(name, $0) } }
    }
}

// MARK: - Filtering

public enum TimeFilter: String, CaseIterable, Sendable {
    case upTo10, upTo20, upTo30, fortyFivePlus

    public var displayName: String {
        switch self {
        case .upTo10: return "10 dk"
        case .upTo20: return "20 dk"
        case .upTo30: return "30 dk"
        case .fortyFivePlus: return "45+ dk"
        }
    }

    public func accepts(_ minutes: Int) -> Bool {
        switch self {
        case .upTo10: return minutes <= 10
        case .upTo20: return minutes <= 20
        case .upTo30: return minutes <= 30
        case .fortyFivePlus: return minutes >= 45
        }
    }
}

public struct RecipeFilter: Equatable, Sendable {
    public let category: RecipeCategory?
    public let time: TimeFilter?
    public let tags: Set<DietaryTag>
    public let searchText: String
    public let excludeAllergens: Bool
    public let excludeDisliked: Bool

    public init(
        category: RecipeCategory? = nil,
        time: TimeFilter? = nil,
        tags: Set<DietaryTag> = [],
        searchText: String = "",
        excludeAllergens: Bool = true,
        excludeDisliked: Bool = false
    ) {
        self.category = category
        self.time = time
        self.tags = tags
        self.searchText = searchText
        self.excludeAllergens = excludeAllergens
        self.excludeDisliked = excludeDisliked
    }

    public func apply(_ matches: [RecipeMatch], preferences: UserPreferences) -> [RecipeMatch] {
        let query = TextNormalizer.normalize(searchText)
        return matches.filter { match in
            let recipe = match.recipe
            if let category, recipe.category != category { return false }
            if let time, !time.accepts(recipe.cookingTimeMinutes) { return false }
            if !tags.isSubset(of: Set(recipe.dietaryTags)) { return false }
            if excludeAllergens, !AllergyGuard.isSafe(recipe, for: preferences) { return false }
            if excludeDisliked, AllergyGuard.containsDisliked(recipe, disliked: preferences.dislikedIngredients) {
                return false
            }
            if !query.isEmpty, !Self.matchesSearch(recipe, query: query) { return false }
            return true
        }
    }

    static func matchesSearch(_ recipe: Recipe, query: String) -> Bool {
        TextNormalizer.normalize(recipe.title).contains(query)
            || recipe.ingredients.contains { TextNormalizer.normalize($0.name).contains(query) }
    }
}

// MARK: - Inventory merging

public enum InventoryMerger {
    /// Adds `newItem` to `items`, merging with an existing entry of the same product when it is safe.
    /// Never mutates the input. Never invents quantities: if either side is unknown the result is unknown.
    public static func adding(_ newItem: InventoryItem, to items: [InventoryItem], at date: Date) -> [InventoryItem] {
        guard let index = items.firstIndex(where: { canMerge($0, newItem) }) else {
            return items + [newItem]
        }
        let existing = items[index]
        let merged = existing.updating(
            quantity: mergedQuantity(existing, newItem),
            unit: (existing.quantity == nil || newItem.quantity == nil) ? nil : existing.unit,
            at: date
        )
        var result = items
        result[index] = merged
        return result
    }

    static func canMerge(_ lhs: InventoryItem, _ rhs: InventoryItem) -> Bool {
        guard lhs.normalizedName == rhs.normalizedName else { return false }
        if lhs.quantity == nil || rhs.quantity == nil { return true }
        guard let l = lhs.unit, let r = rhs.unit else { return lhs.unit == rhs.unit }
        return convert(1, from: r, to: l) != nil
    }

    static func mergedQuantity(_ existing: InventoryItem, _ new: InventoryItem) -> Double? {
        guard let a = existing.quantity, let b = new.quantity else { return nil }
        guard let from = new.unit, let to = existing.unit else { return a + b }
        guard let converted = convert(b, from: from, to: to) else { return nil }
        return a + converted
    }

    /// Converts between metric siblings; nil when units are incompatible.
    static func convert(_ value: Double, from: MeasureUnit, to: MeasureUnit) -> Double? {
        if from == to { return value }
        switch (from, to) {
        case (.mililitre, .litre), (.gram, .kilogram): return value / 1000
        case (.litre, .mililitre), (.kilogram, .gram): return value * 1000
        default: return nil
        }
    }
}

// MARK: - Shopping list

public enum ShoppingListBuilder {
    /// Adds the match's missing ingredients, skipping anything already waiting (unchecked) on the list.
    public static func addingMissing(of match: RecipeMatch, to list: [ShoppingItem], at date: Date) -> [ShoppingItem] {
        match.missing.reduce(list) { current, ingredient in
            let name = TextNormalizer.normalizeIngredient(ingredient.name)
            guard !hasPending(name, in: current) else { return current }
            let entry = ShoppingItem(
                normalizedName: name,
                displayName: ingredient.displayName,
                source: match.recipe.isAiGenerated ? .aiRecipe : .recipe,
                recipeTitle: match.recipe.title,
                createdAt: date
            )
            return current + [entry]
        }
    }

    /// Parses free text ("2L süt") and appends it unless an identical unchecked item exists.
    public static func addingManual(_ text: String, to list: [ShoppingItem], at date: Date) -> [ShoppingItem] {
        guard let parsed = QuantityParser.parse(text), !hasPending(parsed.name, in: list) else { return list }
        let entry = ShoppingItem(
            normalizedName: parsed.name,
            displayName: TextNormalizer.capitalizedTurkish(parsed.name),
            quantity: parsed.quantity,
            unit: parsed.unit,
            source: .manual,
            createdAt: date
        )
        return list + [entry]
    }

    public static func inventoryItem(from shopping: ShoppingItem, at date: Date) -> InventoryItem {
        InventoryItem(
            normalizedName: shopping.normalizedName,
            displayName: shopping.displayName,
            quantity: shopping.quantity,
            unit: shopping.unit,
            category: CategoryGuesser.guess(shopping.normalizedName),
            source: .shoppingList,
            createdAt: date,
            updatedAt: date
        )
    }

    static func hasPending(_ name: String, in list: [ShoppingItem]) -> Bool {
        list.contains { !$0.isChecked && $0.normalizedName == name }
    }
}
