import Foundation

// MARK: - Model

/// Section a technique guide is listed under.
public enum TechniqueGroup: String, Codable, CaseIterable, Sendable {
    case hazirlik
    case pisirme
    case hamurTatli
    case temel

    public var displayName: String {
        switch self {
        case .hazirlik: return "Hazırlık"
        case .pisirme: return "Pişirme"
        case .hamurTatli: return "Hamur & Tatlı"
        case .temel: return "Temel Bilgiler"
        }
    }
}

/// One step of a technique guide with an optional practical tip.
public struct TechniqueStep: Codable, Hashable, Sendable {
    public let text: String
    public let tip: String?

    public init(text: String, tip: String? = nil) {
        self.text = text
        self.tip = tip
    }
}

/// A bundled "how to" guide (pirinç pilavı, et mühürleme…).
///
/// `titleKeywords` and `stepKeywords` link the guide to recipes: they are matched at word starts,
/// accent- and case-insensitively, against a recipe's title and its step texts.
public struct TechniqueGuide: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let emoji: String
    public let group: TechniqueGroup
    public let summary: String
    public let steps: [TechniqueStep]
    public let mistakes: [String]
    public let relatedIngredients: [String]
    public let titleKeywords: [String]
    public let stepKeywords: [String]

    public init(
        id: String,
        title: String,
        emoji: String,
        group: TechniqueGroup,
        summary: String,
        steps: [TechniqueStep],
        mistakes: [String] = [],
        relatedIngredients: [String] = [],
        titleKeywords: [String] = [],
        stepKeywords: [String] = []
    ) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.group = group
        self.summary = summary
        self.steps = steps
        self.mistakes = mistakes
        self.relatedIngredients = relatedIngredients
        self.titleKeywords = titleKeywords
        self.stepKeywords = stepKeywords
    }

    /// True when `name` (any spelling) is one of the guide's related ingredients or a variety of one.
    public func mentions(ingredient name: String) -> Bool {
        let written = TextNormalizer.normalize(name)
        guard !written.isEmpty else { return false }
        return relatedIngredients.contains {
            IngredientMatcher.matchesNormalized(TextNormalizer.normalize($0), written)
        }
    }
}

// MARK: - Library

/// Loads, searches and links the bundled technique guides.
public enum TechniqueLibrary {
    public static let resourceName = "techniques"
    /// A keyword found in the recipe title counts this much; one found in the steps counts 1.
    static let titleWeight = 3
    /// Minimum score for a guide to be suggested, so one passing mention in a step is not enough.
    static let minimumScore = 2

    public static func loadBundled() throws(KnowledgeContentError) -> [TechniqueGuide] {
        try KnowledgeResources.load([TechniqueGuide].self, resource: resourceName)
    }

    public static func decode(_ data: Data) throws(KnowledgeContentError) -> [TechniqueGuide] {
        try KnowledgeResources.decode([TechniqueGuide].self, from: data)
    }

    /// Guides whose title, summary or related ingredients contain `query`. Empty query → all.
    public static func search(_ query: String, in guides: [TechniqueGuide]) -> [TechniqueGuide] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return guides }
        return guides.filter { guide in
            let haystack = ([guide.title, guide.summary] + guide.relatedIngredients).joined(separator: " ")
            return TextSearch.matches(haystack, query: trimmed)
        }
    }

    /// The guides most useful while cooking `recipe`, best first (at most `limit`).
    public static func relevant(for recipe: Recipe, in guides: [TechniqueGuide], limit: Int = 2) -> [TechniqueGuide] {
        guard limit > 0 else { return [] }
        let title = searchable(recipe.title)
        let steps = searchable(recipe.steps.map(\.instruction).joined(separator: " "))
        let scored = guides.enumerated().compactMap { index, guide -> (score: Int, index: Int, guide: TechniqueGuide)? in
            let value = score(guide, title: title, steps: steps)
            return value >= minimumScore ? (value, index, guide) : nil
        }
        return scored
            .sorted { $0.score == $1.score ? $0.index < $1.index : $0.score > $1.score }
            .prefix(limit)
            .map { $0.guide }
    }

    static func score(_ guide: TechniqueGuide, title: String, steps: String) -> Int {
        let titleHits = guide.titleKeywords.filter { containsWordStart(title, $0) }.count
        let stepHits = guide.stepKeywords.filter { containsWordStart(steps, $0) }.count
        return titleHits * titleWeight + stepHits
    }

    /// Folded text with punctuation turned into spaces and a leading space, so word starts can be
    /// found with a plain substring search.
    static func searchable(_ text: String) -> String {
        let folded = TextSearch.fold(text)
        let spaced = String(folded.map { $0.isLetter || $0.isNumber || $0 == "°" ? $0 : " " })
        return " " + spaced.split(separator: " ").joined(separator: " ")
    }

    static func containsWordStart(_ searchableText: String, _ keyword: String) -> Bool {
        let needle = searchable(keyword)
        guard needle.count > 1 else { return false }
        return searchableText.contains(needle)
    }
}
