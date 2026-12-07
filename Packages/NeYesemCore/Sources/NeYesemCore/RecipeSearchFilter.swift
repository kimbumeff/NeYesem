import Foundation

/// Advanced recipe search ("Filtrele"). Empty sets and `nil` mean "no constraint".
///
/// Composes with the existing engine: matching and ranking come from `RecipeMatcher`, and allergy /
/// dislike filtering stays in `RecipeFilter.apply(_:preferences:)` — run that on the result.
public struct RecipeSearchFilter: Hashable, Sendable {
    public let maxMinutes: Int?
    /// Any of these categories.
    public let categories: Set<RecipeCategory>
    /// All of these tags.
    public let dietaryTags: Set<DietaryTag>
    /// Any of these occasions.
    public let occasions: Set<RecipeOccasion>
    /// Any of these regions; recipes without a region are left out when set.
    public let regions: Set<CuisineRegion>
    /// Any of these difficulties.
    public let difficulties: Set<Difficulty>
    /// Leave out recipes that need one of these (canonicalized on init).
    public let excludeIngredients: Set<String>
    /// Keep only recipes that use all of these (canonicalized on init).
    public let includeIngredients: Set<String>
    /// Keep only recipes the pantry can cook now.
    public let onlyCookable: Bool

    public init(
        maxMinutes: Int? = nil,
        categories: Set<RecipeCategory> = [],
        dietaryTags: Set<DietaryTag> = [],
        occasions: Set<RecipeOccasion> = [],
        regions: Set<CuisineRegion> = [],
        difficulties: Set<Difficulty> = [],
        excludeIngredients: Set<String> = [],
        includeIngredients: Set<String> = [],
        onlyCookable: Bool = false
    ) {
        self.maxMinutes = maxMinutes
        self.categories = categories
        self.dietaryTags = dietaryTags
        self.occasions = occasions
        self.regions = regions
        self.difficulties = difficulties
        self.excludeIngredients = Self.canonical(excludeIngredients)
        self.includeIngredients = Self.canonical(includeIngredients)
        self.onlyCookable = onlyCookable
    }

    public static let empty = RecipeSearchFilter()

    /// True when the filter constrains nothing.
    public var isEmpty: Bool { self == Self.empty }

    /// Number of active constraints, for a "Filtreler (3)" badge.
    public var activeCount: Int {
        [maxMinutes != nil, !categories.isEmpty, !dietaryTags.isEmpty, !occasions.isEmpty, !regions.isEmpty,
         !difficulties.isEmpty, !excludeIngredients.isEmpty, !includeIngredients.isEmpty, onlyCookable]
            .filter { $0 }
            .count
    }

    /// Pantry-independent checks (everything except `onlyCookable`).
    public func accepts(_ recipe: Recipe) -> Bool {
        if let maxMinutes, recipe.cookingTimeMinutes > maxMinutes { return false }
        if !categories.isEmpty, !categories.contains(recipe.category) { return false }
        if !dietaryTags.isSubset(of: Set(recipe.dietaryTags)) { return false }
        if !occasions.isEmpty, occasions.isDisjoint(with: recipe.occasions) { return false }
        if !regions.isEmpty {
            guard let region = recipe.region, regions.contains(region) else { return false }
        }
        if !difficulties.isEmpty, !difficulties.contains(recipe.difficulty) { return false }
        if !includeIngredients.allSatisfy({ uses(recipe, $0) }) { return false }
        if excludeIngredients.contains(where: { needs(recipe, $0) }) { return false }
        return true
    }

    /// Filters `recipes`, matches them against `pantry` and returns them ranked like `RecipeMatcher.rank`.
    public func apply(
        to recipes: [Recipe],
        pantry: [InventoryItem],
        matcher: RecipeMatcher = RecipeMatcher()
    ) -> [RecipeMatch] {
        let ranked = matcher.rank(recipes.filter(accepts), inventory: pantry)
        return onlyCookable ? ranked.filter { $0.tier == .canCookNow } : ranked
    }

    // MARK: Ingredient rules

    /// The recipe lists `name` (main name or a listed alternative, optional ones included).
    func uses(_ recipe: Recipe, _ name: String) -> Bool {
        recipe.ingredients.contains { ingredient in
            ingredient.acceptedNames.contains { Self.sameIngredient($0, name) }
        }
    }

    /// The recipe cannot be cooked without `name`: a required ingredient is `name` and none of its
    /// alternatives avoids it. Optional ingredients can be left out, so they never exclude.
    func needs(_ recipe: Recipe, _ name: String) -> Bool {
        recipe.ingredients.contains { ingredient in
            !ingredient.isOptional && ingredient.acceptedNames.allSatisfy { Self.sameIngredient($0, name) }
        }
    }

    /// Same food or a variety of it, or the filter word appears as a whole word ("biber" in "pul biber").
    static func sameIngredient(_ recipeName: String, _ filterName: String) -> Bool {
        let canonical = TextNormalizer.normalizeIngredient(recipeName)
        return IngredientMatcher.matchesNormalized(canonical, filterName)
            || TextNormalizer.containsWord(canonical, filterName)
    }

    static func canonical(_ names: Set<String>) -> Set<String> {
        Set(names.map(TextNormalizer.normalizeIngredient).filter { !$0.isEmpty })
    }
}
