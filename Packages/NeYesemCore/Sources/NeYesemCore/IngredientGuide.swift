import Foundation

/// Encyclopedia entry for an ingredient: how to choose it and how to store it.
/// `choose`/`store` are nil for entries that only carry a name and category.
public struct IngredientGuide: Codable, Identifiable, Hashable, Sendable {
    /// Canonical Turkish name ("kırmızı mercimek").
    public let name: String
    public let category: FoodCategory
    public let choose: String?
    public let store: String?

    public var id: String { name }

    public init(name: String, category: FoodCategory, choose: String? = nil, store: String? = nil) {
        self.name = name
        self.category = category
        self.choose = choose
        self.store = store
    }

    public var displayName: String { TextNormalizer.capitalizedTurkish(name) }

    /// True when the guide has written tips (not only a name).
    public var hasNotes: Bool { choose != nil || store != nil }
}

/// Loads the bundled ingredient encyclopedia and answers "what can I cook with it?".
public enum IngredientGuideLibrary {
    public static let resourceName = "ingredient_guides"

    public static func loadBundled() throws(KnowledgeContentError) -> [IngredientGuide] {
        try KnowledgeResources.load([IngredientGuide].self, resource: resourceName)
    }

    public static func decode(_ data: Data) throws(KnowledgeContentError) -> [IngredientGuide] {
        try KnowledgeResources.decode([IngredientGuide].self, from: data)
    }

    /// The entry for `name` in any spelling: the same written name first ("mor soğan" stays
    /// "mor soğan"), then the canonical name ("Sızma zeytinyağı" → "zeytinyağı"), then a
    /// generic/variety match.
    public static func guide(for name: String, in guides: [IngredientGuide]) -> IngredientGuide? {
        let written = TextNormalizer.normalize(name)
        guard !written.isEmpty else { return nil }
        if let exact = guides.first(where: { TextNormalizer.normalize($0.name) == written }) {
            return exact
        }
        let canonical = TextNormalizer.normalizeIngredient(name)
        guard !canonical.isEmpty else { return nil }
        if let alias = guides.first(where: { TextNormalizer.normalize($0.name) == canonical }) {
            return alias
        }
        return guides.first { IngredientMatcher.matchesNormalized(TextNormalizer.normalize($0.name), canonical) }
    }

    /// Entries whose name contains `query` (accent/case-insensitive), in Turkish alphabetical order.
    public static func search(_ query: String, in guides: [IngredientGuide]) -> [IngredientGuide] {
        guides
            .filter { TextSearch.matches($0.name, query: query) }
            .sorted { TurkishCollation.areInIncreasingOrder($0.name, $1.name) }
    }

    /// Recipes whose main ingredient list contains `name` or a variety of it (alternatives and
    /// distinct foods like "pul biber" for "biber" do not count). Names are compared as written
    /// (lowercased), so "mor soğan" does not pull in every recipe with plain "soğan".
    /// Catalog order is kept.
    public static func recipes(using name: String, in recipes: [Recipe]) -> [Recipe] {
        let written = TextNormalizer.normalize(name)
        guard !written.isEmpty else { return [] }
        return recipes.filter { recipe in
            recipe.ingredients.contains {
                IngredientMatcher.matchesNormalized(TextNormalizer.normalize($0.name), written)
            }
        }
    }
}
