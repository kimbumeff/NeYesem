import Foundation

/// What the user seems to like, learned only from local signals: recipes they cooked
/// ("Pişirdim" log) and recipes they starred. Used as a soft hint for the AI Chef — never
/// to override allergies, dislikes or diet.
public struct TasteProfile: Equatable, Sendable {
    /// Normalized ingredient names, most liked first.
    public let likedIngredients: [String]
    public let likedCategories: [RecipeCategory]
    public let likedRegions: [CuisineRegion]
    /// How many cook-log entries and favorites the profile was built from.
    public let signalCount: Int

    public init(
        likedIngredients: [String],
        likedCategories: [RecipeCategory],
        likedRegions: [CuisineRegion],
        signalCount: Int
    ) {
        self.likedIngredients = likedIngredients
        self.likedCategories = likedCategories
        self.likedRegions = likedRegions
        self.signalCount = max(0, signalCount)
    }

    public static let empty = TasteProfile(likedIngredients: [], likedCategories: [], likedRegions: [], signalCount: 0)

    public var isEmpty: Bool {
        likedIngredients.isEmpty && likedCategories.isEmpty && likedRegions.isEmpty
    }

    /// One short Turkish line for the chef prompt, e.g.
    /// "Sevdiği malzemeler: nohut, patlıcan. Sık seçtiği: Çorba. Mutfak: Ege." — empty when nothing is known.
    public var promptSummary: String {
        var parts: [String] = []
        if !likedIngredients.isEmpty {
            parts.append("Sevdiği malzemeler: \(likedIngredients.joined(separator: ", ")).")
        }
        if !likedCategories.isEmpty {
            parts.append("Sık seçtiği: \(likedCategories.map(\.displayName).joined(separator: ", ")).")
        }
        if !likedRegions.isEmpty {
            parts.append("Mutfak: \(likedRegions.map(\.displayName).joined(separator: ", ")).")
        }
        return String(parts.joined(separator: " ").prefix(ChefRequest.maxTasteSummaryLength))
    }
}

/// Builds a `TasteProfile`. Pure and deterministic.
public enum TasteProfileBuilder {
    /// A star says more than one cook, a cook in the last `recentDays` more than an old one.
    public static let favoriteWeight = 3
    public static let recentCookWeight = 2
    public static let olderCookWeight = 1
    public static let recentDays = 45
    /// Something must be backed by at least this much weight to count as "liked".
    public static let minimumScore = 3
    public static let maxIngredients = 6
    public static let maxCategories = 2
    public static let maxRegions = 2

    /// Too common to say anything about taste.
    static let neutralIngredients: Set<String> = AIResponseParser.pantryStaples.union([
        "zeytinyağı", "şeker", "un", "soğan", "sarımsak", "tereyağı", "salça", "domates salçası", "pul biber"
    ])

    /// - Parameters:
    ///   - cookLog: cooked entries (any order). Entries whose recipe is unknown are skipped.
    ///   - favoriteRecipeIds: starred recipe ids.
    ///   - recipes: every recipe the ids can refer to (catalog, saved AI and custom recipes).
    ///   - disliked: never reported as liked.
    public static func build(
        cookLog: [CookLogEntry],
        favoriteRecipeIds: [String],
        recipes: [Recipe],
        disliked: [String] = [],
        now: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> TasteProfile {
        var byId: [String: Recipe] = [:]
        for recipe in recipes where byId[recipe.id] == nil { byId[recipe.id] = recipe }

        var weighted: [(recipe: Recipe, weight: Int)] = []
        let recentStart = calendar.date(byAdding: .day, value: -recentDays, to: now) ?? now
        for entry in cookLog {
            guard let recipe = byId[entry.recipeId] else { continue }
            weighted.append((recipe, entry.cookedAt >= recentStart ? recentCookWeight : olderCookWeight))
        }
        for id in Set(favoriteRecipeIds) {
            guard let recipe = byId[id] else { continue }
            weighted.append((recipe, favoriteWeight))
        }
        guard !weighted.isEmpty else { return .empty }

        let dislikedNames = Set(disliked.map(TextNormalizer.normalizeIngredient))
        var ingredientScores: [String: Int] = [:]
        var categoryScores: [RecipeCategory: Int] = [:]
        var regionScores: [CuisineRegion: Int] = [:]
        for (recipe, weight) in weighted {
            categoryScores[recipe.category, default: 0] += weight
            if let region = recipe.region, region != .genel {
                regionScores[region, default: 0] += weight
            }
            let names = Set(recipe.ingredients.filter { !$0.isOptional }.map {
                TextNormalizer.normalizeIngredient($0.name)
            })
            for name in names where isTelling(name, disliked: dislikedNames) {
                ingredientScores[name, default: 0] += weight
            }
        }

        return TasteProfile(
            likedIngredients: top(ingredientScores, limit: maxIngredients) { $0 },
            likedCategories: top(categoryScores, limit: maxCategories) { $0.displayName },
            likedRegions: top(regionScores, limit: maxRegions) { $0.displayName },
            signalCount: weighted.count
        )
    }

    static func isTelling(_ name: String, disliked: Set<String>) -> Bool {
        guard !name.isEmpty, !neutralIngredients.contains(name) else { return false }
        return !disliked.contains { IngredientMatcher.matchesNormalized($0, name) }
    }

    /// Keys scoring at least `minimumScore`, highest first, ties in Turkish alphabetical order.
    static func top<Key: Hashable>(_ scores: [Key: Int], limit: Int, label: (Key) -> String) -> [Key] {
        scores
            .filter { $0.value >= minimumScore }
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return TurkishCollation.areInIncreasingOrder(label(lhs.key), label(rhs.key))
            }
            .prefix(limit)
            .map(\.key)
    }
}
