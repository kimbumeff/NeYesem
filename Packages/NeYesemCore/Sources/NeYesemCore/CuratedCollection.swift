import Foundation

// MARK: - Rule

/// Which catalog recipes belong to a collection, as a small JSON-friendly subset of
/// `RecipeSearchFilter`. Unknown raw values (written for a newer app version) are dropped on decode.
public struct CuratedCollectionRule: Decodable, Hashable, Sendable {
    public let occasions: [RecipeOccasion]
    public let categories: [RecipeCategory]
    public let regions: [CuisineRegion]
    public let dietaryTags: [DietaryTag]
    public let maxMinutes: Int?

    public init(
        occasions: [RecipeOccasion] = [],
        categories: [RecipeCategory] = [],
        regions: [CuisineRegion] = [],
        dietaryTags: [DietaryTag] = [],
        maxMinutes: Int? = nil
    ) {
        self.occasions = occasions
        self.categories = categories
        self.regions = regions
        self.dietaryTags = dietaryTags
        self.maxMinutes = maxMinutes.flatMap { $0 > 0 ? $0 : nil }
    }

    private enum CodingKeys: String, CodingKey {
        case occasions, categories, regions, dietaryTags, maxMinutes
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func raw(_ key: CodingKeys) -> [String] {
            let values: [String]? = try? c.decodeIfPresent([String].self, forKey: key)
            return values ?? []
        }
        let minutes: Int? = try? c.decodeIfPresent(Int.self, forKey: .maxMinutes)
        self.init(
            occasions: RecipeOccasion.known(fromRawValues: raw(.occasions)),
            categories: raw(.categories).compactMap(RecipeCategory.init(rawValue:)),
            regions: raw(.regions).compactMap(CuisineRegion.init(rawValue:)),
            dietaryTags: raw(.dietaryTags).compactMap(DietaryTag.init(rawValue:)),
            maxMinutes: minutes
        )
    }

    /// True when the rule constrains nothing (such a rule would match the whole catalog).
    public var isEmpty: Bool {
        occasions.isEmpty && categories.isEmpty && regions.isEmpty && dietaryTags.isEmpty && maxMinutes == nil
    }

    public var searchFilter: RecipeSearchFilter {
        RecipeSearchFilter(
            maxMinutes: maxMinutes,
            categories: Set(categories),
            dietaryTags: Set(dietaryTags),
            occasions: Set(occasions),
            regions: Set(regions)
        )
    }
}

// MARK: - Collection

/// An editorial recipe collection ("Hafta içi 30 dk", "Kış çorbaları"). Recipes are the pinned
/// `recipeIds` first (in order), then catalog recipes matching `rule`.
public struct CuratedCollection: Decodable, Identifiable, Hashable, Sendable {
    public static let defaultLimit = 40

    public let id: String
    public let title: String
    public let subtitle: String
    public let emoji: String
    public let recipeIds: [String]
    public let rule: CuratedCollectionRule?
    public let limit: Int?

    public init(
        id: String,
        title: String,
        subtitle: String = "",
        emoji: String = "🍽️",
        recipeIds: [String] = [],
        rule: CuratedCollectionRule? = nil,
        limit: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.emoji = emoji
        self.recipeIds = recipeIds
        self.rule = rule
        self.limit = limit
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, subtitle, emoji, recipeIds, rule, limit
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(String.self, forKey: .id).trimmingCharacters(in: .whitespacesAndNewlines),
            title: try c.decode(String.self, forKey: .title).trimmingCharacters(in: .whitespacesAndNewlines),
            subtitle: try c.decodeIfPresent(String.self, forKey: .subtitle) ?? "",
            emoji: try c.decodeIfPresent(String.self, forKey: .emoji) ?? "🍽️",
            recipeIds: try c.decodeIfPresent([String].self, forKey: .recipeIds) ?? [],
            rule: try c.decodeIfPresent(CuratedCollectionRule.self, forKey: .rule),
            limit: try c.decodeIfPresent(Int.self, forKey: .limit)
        )
    }

    /// Has an id, a title and some way to pick recipes.
    public var isValid: Bool {
        !id.isEmpty && !title.isEmpty && (!recipeIds.isEmpty || !(rule?.isEmpty ?? true))
    }

    /// Recipes of the collection drawn from `catalog`, without duplicates, capped at the limit.
    public func recipes(from catalog: [Recipe]) -> [Recipe] {
        let cap = max(1, limit ?? Self.defaultLimit)
        var byId: [String: Recipe] = [:]
        for recipe in catalog where byId[recipe.id] == nil {
            byId[recipe.id] = recipe
        }
        var seen = Set<String>()
        let pinned = recipeIds.compactMap { id -> Recipe? in
            guard let recipe = byId[id], seen.insert(id).inserted else { return nil }
            return recipe
        }
        guard let rule, !rule.isEmpty else { return Array(pinned.prefix(cap)) }
        let filter = rule.searchFilter
        let matched = catalog.filter { recipe in
            filter.accepts(recipe) && seen.insert(recipe.id).inserted
        }
        return Array((pinned + matched).prefix(cap))
    }
}

// MARK: - Provider

/// Bundled collections with an optional remote override (Remote Config JSON string with the
/// same shape as `curated_collections.json`). Remote content wins only when it yields at least
/// one valid collection; otherwise the bundled list is used.
public enum CuratedContentProvider {
    public static let resourceName = "curated_collections"

    public static func loadBundled() throws(KnowledgeContentError) -> [CuratedCollection] {
        try KnowledgeResources.load([LossyCollection].self, resource: resourceName).validCollections
    }

    /// Lossy decode: malformed entries are skipped, invalid ones and duplicate ids dropped.
    public static func decode(_ data: Data) throws(KnowledgeContentError) -> [CuratedCollection] {
        try KnowledgeResources.decode([LossyCollection].self, from: data).validCollections
    }

    /// Collections to show: the remote override when it is usable, else `bundled`.
    public static func collections(remoteJSON: String?, bundled: [CuratedCollection]) -> [CuratedCollection] {
        guard let remoteJSON else { return bundled }
        let trimmed = remoteJSON.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else { return bundled }
        do {
            let remote = try decode(data)
            return remote.isEmpty ? bundled : remote
        } catch {
            return bundled
        }
    }

    /// Wraps one array element so a single bad entry does not fail the whole list.
    struct LossyCollection: Decodable {
        let value: CuratedCollection?

        init(from decoder: Decoder) throws {
            value = try? CuratedCollection(from: decoder)
        }
    }
}

extension Array where Element == CuratedContentProvider.LossyCollection {
    var validCollections: [CuratedCollection] {
        var seen = Set<String>()
        return compactMap(\.value).filter { $0.isValid && seen.insert($0.id).inserted }
    }
}
