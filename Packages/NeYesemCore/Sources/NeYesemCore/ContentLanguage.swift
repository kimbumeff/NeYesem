import Foundation

/// Language the bundled content (recipes, guides, ingredient names) is shown in.
/// Data and matching always stay Turkish; only the `display…` / `localized…` accessors change.
public enum ContentLanguage: String, CaseIterable, Codable, Sendable {
    case tr
    case en
}

/// The current content language, set by the app at launch and whenever the user switches.
public enum ContentLocale {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var stored: ContentLanguage = .tr

    public static var current: ContentLanguage {
        get {
            lock.lock()
            defer { lock.unlock() }
            return stored
        }
        set {
            lock.lock()
            stored = newValue
            lock.unlock()
        }
    }
}

/// English text for the bundled Turkish content (`content_en.json`). Entries carry the Turkish
/// title they were translated from (`source`), so an edited recipe falls back to Turkish instead
/// of showing a stale translation.
struct EnglishContent: Decodable, Sendable {
    struct RecipeText: Decodable, Sendable {
        let source: String
        let title: String
        let summary: String
        let steps: [String]
    }

    struct TechniqueText: Decodable, Sendable {
        let source: String
        let title: String
        let summary: String
        let steps: [TechniqueStep]
        let mistakes: [String]
    }

    struct GuideText: Decodable, Sendable {
        let choose: String?
        let store: String?
    }

    struct CollectionText: Decodable, Sendable {
        let source: String
        let title: String
        let subtitle: String?
    }

    let recipes: [String: RecipeText]
    let techniques: [String: TechniqueText]
    let guides: [String: GuideText]
    let collections: [String: CollectionText]
    /// Turkish canonical name → English display name ("domates" → "tomato").
    let names: [String: String]
    /// Turkish ingredient note → English ("olgun" → "ripe").
    let notes: [String: String]
    /// Turkish substitution note → English.
    let swaps: [String: String]

    static let resourceName = "content_en"

    static let empty = EnglishContent(recipes: [:], techniques: [:], guides: [:], collections: [:], names: [:], notes: [:], swaps: [:])

    /// Loaded once on first use; a missing or broken file leaves everything in Turkish.
    static let shared: EnglishContent = {
        guard let url = Bundle.module.url(forResource: resourceName, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let content = try? JSONDecoder().decode(EnglishContent.self, from: data) else {
            return .empty
        }
        return content
    }()

    /// The English table when English is selected, otherwise nil.
    static var active: EnglishContent? { table(for: ContentLocale.current) }

    static func table(for language: ContentLanguage) -> EnglishContent? {
        language == .en ? shared : nil
    }
}

// MARK: - Ingredient names

public enum IngredientNames {
    /// Display form of a Turkish ingredient or product name in the current language:
    /// "domates" → "Domates" (tr) / "Tomato" (en). Unknown names are shown as written.
    public static func display(_ name: String) -> String {
        display(name, in: ContentLocale.current)
    }

    public static func display(_ name: String, in language: ContentLanguage) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let english = EnglishContent.table(for: language), !trimmed.isEmpty else {
            return TextNormalizer.capitalizedTurkish(trimmed)
        }
        let plain = TextNormalizer.normalize(trimmed)
        if let hit = english.names[plain] ?? english.names[TextNormalizer.normalizeIngredient(trimmed)] {
            return capitalizedFirst(hit)
        }
        return TextNormalizer.capitalizedTurkish(trimmed)
    }

    /// Display form of a stored pantry/shopping name: translated only when it is a known
    /// product name, so a user's own wording ("Annemin turşusu") is never altered.
    public static func displayStored(_ displayName: String) -> String {
        displayStored(displayName, in: ContentLocale.current)
    }

    public static func displayStored(_ displayName: String, in language: ContentLanguage) -> String {
        guard let english = EnglishContent.table(for: language) else { return displayName }
        let plain = TextNormalizer.normalize(displayName)
        guard let hit = english.names[plain] else { return displayName }
        return capitalizedFirst(hit)
    }

    static func capitalizedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}

// MARK: - Display accessors

extension Recipe {
    func englishText(in language: ContentLanguage) -> EnglishContent.RecipeText? {
        guard !isAiGenerated, let text = EnglishContent.table(for: language)?.recipes[id], text.source == title else {
            return nil
        }
        return text
    }

    /// Title in the current language (bundled recipes only; AI and imported ones as written).
    public var displayTitle: String { displayTitle(in: ContentLocale.current) }

    public func displayTitle(in language: ContentLanguage) -> String {
        englishText(in: language)?.title ?? title
    }

    public var displaySummary: String { englishText(in: ContentLocale.current)?.summary ?? summary }

    /// Step text in the current language; falls back to the original when counts differ.
    public func displayInstruction(at index: Int) -> String {
        displayInstruction(at: index, in: ContentLocale.current)
    }

    public func displayInstruction(at index: Int, in language: ContentLanguage) -> String {
        guard steps.indices.contains(index) else { return "" }
        if let text = englishText(in: language), text.steps.count == steps.count { return text.steps[index] }
        return steps[index].instruction
    }
}

extension RecipeIngredient {
    /// Ingredient name in the current language ("Domates" / "Tomato"). `displayName` stays
    /// Turkish because it is also written to the shopping list and pantry.
    public var localizedName: String { IngredientNames.display(name) }

    public var displayNote: String? {
        guard let note else { return nil }
        return EnglishContent.active?.notes[note] ?? note
    }
}

extension InventoryItem {
    public var localizedName: String { IngredientNames.displayStored(displayName) }
}

extension ShoppingItem {
    public var localizedName: String { IngredientNames.displayStored(displayName) }
}

extension IngredientGuide {
    public var localizedName: String { IngredientNames.display(name) }
    public var displayChoose: String? { EnglishContent.active?.guides[name]?.choose ?? choose }
    public var displayStore: String? { EnglishContent.active?.guides[name]?.store ?? store }
}

extension TechniqueGuide {
    private var englishText: EnglishContent.TechniqueText? {
        guard let text = EnglishContent.active?.techniques[id], text.source == title else { return nil }
        return text
    }

    public var displayTitle: String { englishText?.title ?? title }
    public var displaySummary: String { englishText?.summary ?? summary }

    public var displaySteps: [TechniqueStep] {
        guard let text = englishText, text.steps.count == steps.count else { return steps }
        return text.steps
    }

    public var displayMistakes: [String] {
        guard let text = englishText, text.mistakes.count == mistakes.count else { return mistakes }
        return text.mistakes
    }
}

extension IngredientSubstitution {
    /// Substitute in the current language ("Süt + limon suyu" / "Milk + lemon juice").
    public var displaySubstitute: String { IngredientNames.display(substitute) }
    public var displayNote: String { EnglishContent.active?.swaps[note] ?? note }
}

extension CuratedCollection {
    private var englishText: EnglishContent.CollectionText? {
        guard let text = EnglishContent.active?.collections[id], text.source == title else { return nil }
        return text
    }

    public var displayTitle: String { englishText?.title ?? title }
    public var displaySubtitle: String { englishText?.subtitle ?? subtitle }
}
