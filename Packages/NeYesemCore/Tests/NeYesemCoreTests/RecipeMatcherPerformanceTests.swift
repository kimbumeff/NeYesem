import Foundation
import Testing
@testable import NeYesemCore

// The memoized `RecipeMatcher` (RecipeMatchLookup) and the reordered `RecipeFilter` must give
// exactly the results of the straightforward rules, and stay fast on the real catalog.

private enum PerfFixtures {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static func pantry(_ names: [String]) -> [InventoryItem] {
        names.map { name in
            InventoryItem(
                normalizedName: TextNormalizer.normalizeIngredient(name),
                displayName: name,
                quantity: nil,
                unit: nil,
                category: CategoryGuesser.guess(name),
                source: .manual,
                createdAt: now,
                updatedAt: now
            )
        }
    }

    /// `count` distinct ingredient names spread evenly over the catalog's sorted ingredient names.
    static func catalogPantry(_ recipes: [Recipe], count: Int) -> [InventoryItem] {
        let all = Array(Set(recipes.flatMap { $0.ingredients.map(\.name) })).sorted()
        guard !all.isEmpty, count > 0 else { return [] }
        let step = max(1, all.count / count)
        let picked = stride(from: 0, to: all.count, by: step).prefix(count).map { all[$0] }
        return pantry(Array(picked))
    }

    /// The rule as it was written before memoization (reference implementation).
    static func referenceMatch(_ recipe: Recipe, ownedNames: Set<String>, free: Set<String>) -> RecipeMatch {
        let required = recipe.ingredients.filter {
            !$0.isOptional && !free.contains(TextNormalizer.normalizeIngredient($0.name))
        }
        let isOwned: (RecipeIngredient) -> Bool = { ingredient in
            ingredient.acceptedNames.contains {
                IngredientMatcher.isSatisfied(TextNormalizer.normalizeIngredient($0), byAnyOf: ownedNames)
            }
        }
        return RecipeMatch(recipe: recipe, owned: required.filter(isOwned), missing: required.filter { !isOwned($0) })
    }

    static func referenceRank(_ recipes: [Recipe], inventory: [InventoryItem]) -> [RecipeMatch] {
        let owned = RecipeMatcher.ownedNames(inventory)
        let free = Set(["su", "tuz"].map(TextNormalizer.normalizeIngredient))
        return recipes
            .map { referenceMatch($0, ownedNames: owned, free: free) }
            .sorted { lhs, rhs in
                if lhs.missingCount != rhs.missingCount { return lhs.missingCount < rhs.missingCount }
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return TurkishCollation.areInIncreasingOrder(lhs.recipe.title, rhs.recipe.title)
            }
    }

    /// The filter with its original check order (allergies before the text search).
    static func referenceFilter(_ filter: RecipeFilter, _ matches: [RecipeMatch], _ preferences: UserPreferences) -> [RecipeMatch] {
        let query = TextSearch.fold(filter.searchText)
        return matches.filter { match in
            let recipe = match.recipe
            if let category = filter.category, recipe.category != category { return false }
            if let time = filter.time, !time.accepts(recipe.cookingTimeMinutes) { return false }
            if !filter.tags.isSubset(of: Set(recipe.dietaryTags)) { return false }
            if filter.excludeAllergens, !AllergyGuard.isSafe(recipe, for: preferences) { return false }
            if filter.excludeDisliked, AllergyGuard.containsDisliked(recipe, disliked: preferences.dislikedIngredients) {
                return false
            }
            if !query.isEmpty, !RecipeFilter.matchesSearch(recipe, query: query) { return false }
            return true
        }
    }
}

@Suite("RecipeMatcher performance")
struct RecipeMatcherPerformanceTests {
    private let recipes: [Recipe]

    init() throws {
        recipes = try RecipeCatalog.loadBundled()
    }

    @Test("Memoized ranking equals the reference rule for many pantries", arguments: [0, 1, 10, 40, 80, 200])
    func rankingIsUnchanged(pantrySize: Int) {
        let inventory = PerfFixtures.catalogPantry(recipes, count: pantrySize)
        let fast = RecipeMatcher().rank(recipes, inventory: inventory)
        let reference = PerfFixtures.referenceRank(recipes, inventory: inventory)
        #expect(fast == reference)
    }

    @Test("Varieties, generics and staples match exactly as before")
    func varietiesUnchanged() {
        let inventory = PerfFixtures.pantry([
            "Tavuk göğsü", "Kırmızı mercimek", "mercimek", "Kırmızı soğan", "pul biber", "biber",
            "Süzme yoğurt", "zeytinyağı", "Tereyağı", "un", "yumurta", "domates", "Su", "tuz"
        ])
        let fast = RecipeMatcher().rank(recipes, inventory: inventory)
        #expect(fast == PerfFixtures.referenceRank(recipes, inventory: inventory))
        for recipe in recipes.prefix(40) {
            let single = RecipeMatcher().match(recipe, inventory: inventory)
            let owned = RecipeMatcher.ownedNames(inventory)
            let free = Set(["su", "tuz"].map(TextNormalizer.normalizeIngredient))
            #expect(single == PerfFixtures.referenceMatch(recipe, ownedNames: owned, free: free))
        }
    }

    @Test("Reordered filter checks give the same results")
    func filterUnchanged() {
        let ranked = RecipeMatcher().rank(recipes, inventory: PerfFixtures.catalogPantry(recipes, count: 30))
        let preferences = UserPreferences(allergies: [.gluten, .sut], dislikedIngredients: ["patlıcan"])
        let filters = [
            RecipeFilter(),
            RecipeFilter(searchText: "mercimek"),
            RecipeFilter(searchText: "cig kofte", excludeDisliked: true),
            RecipeFilter(category: .corba, searchText: "s"),
            RecipeFilter(time: .upTo30, searchText: "domates", excludeAllergens: false, excludeDisliked: true)
        ]
        for filter in filters {
            #expect(filter.apply(ranked, preferences: preferences)
                == PerfFixtures.referenceFilter(filter, ranked, preferences))
        }
    }

    @Test("Ranking the whole catalog against 80 pantry items stays well under the budget")
    func rankingIsFast() {
        let inventory = PerfFixtures.catalogPantry(recipes, count: 80)
        let matcher = RecipeMatcher()
        // Generous bound for unoptimized debug builds on shared CI runners; typical is far lower.
        let budget = Duration.seconds(2)
        var ranked: [RecipeMatch] = []
        let elapsed = ContinuousClock().measure {
            ranked = matcher.rank(recipes, inventory: inventory)
        }
        #expect(recipes.count >= 250)
        #expect(inventory.count >= 70)
        #expect(ranked.count == recipes.count)
        #expect(elapsed < budget, "rank took \(elapsed)")
    }
}
