import Foundation

// MARK: - Collections

/// A user-made recipe collection ("Hafta içi akşam", "Misafir sofrası"…).
/// The default "Favoriler" collection is implicit: it is the favorites list, never stored here.
public struct RecipeCollection: Identifiable, Codable, Hashable, Sendable {
    public static let defaultEmoji = "📒"
    public static let maxNameLength = 40

    public let id: UUID
    public let name: String
    public let emoji: String
    /// Recipe ids in the order they were added (oldest first). No duplicates.
    public let recipeIds: [String]
    public let createdAt: Date

    public init(id: UUID = UUID(), name: String, emoji: String, recipeIds: [String] = [], createdAt: Date) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.recipeIds = recipeIds
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, emoji, recipeIds, createdAt
    }

    /// Tolerant: missing optional keys fall back to defaults instead of failing the library.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        emoji = (try? c.decodeIfPresent(String.self, forKey: .emoji)) ?? Self.defaultEmoji
        recipeIds = (try? c.decodeIfPresent([String].self, forKey: .recipeIds)) ?? []
        createdAt = (try? c.decodeIfPresent(Date.self, forKey: .createdAt)) ?? Date(timeIntervalSince1970: 0)
    }

    public func contains(_ recipeId: String) -> Bool {
        recipeIds.contains(recipeId)
    }

    func with(name: String? = nil, emoji: String? = nil, recipeIds: [String]? = nil) -> RecipeCollection {
        RecipeCollection(
            id: id,
            name: name ?? self.name,
            emoji: emoji ?? self.emoji,
            recipeIds: recipeIds ?? self.recipeIds,
            createdAt: createdAt
        )
    }
}

// MARK: - Notes

/// The user's private note and rating for one recipe.
public struct RecipeNote: Codable, Hashable, Sendable {
    public static let maxLength = 2000
    public static let ratingRange = 1...5

    public let text: String
    /// Personal rating 1–5; `nil` when not rated.
    public let rating: Int?
    public let updatedAt: Date

    public init(text: String, rating: Int?, updatedAt: Date) {
        self.text = text
        self.rating = rating
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case text, rating, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = (try? c.decodeIfPresent(String.self, forKey: .text)) ?? ""
        let rawRating = try? c.decodeIfPresent(Int.self, forKey: .rating)
        rating = Self.clampedRating(rawRating)
        updatedAt = (try? c.decodeIfPresent(Date.self, forKey: .updatedAt)) ?? Date(timeIntervalSince1970: 0)
    }

    /// A note worth keeping has text or a rating.
    public var isEmpty: Bool { text.isEmpty && rating == nil }

    /// Trims surrounding whitespace and caps the length.
    public static func cleanedText(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLength))
    }

    /// Ratings outside 1–5 count as "not rated".
    public static func clampedRating(_ rating: Int?) -> Int? {
        guard let rating, ratingRange.contains(rating) else { return nil }
        return rating
    }
}

// MARK: - Library snapshot

/// Everything in the user's recipe library except favorites (those live in `UserPreferences`
/// so they keep syncing with the kitchen). Pure value type: every change returns a new copy,
/// so a cloud sync can later exchange whole snapshots.
public struct RecipeLibrarySnapshot: Codable, Hashable, Sendable {
    public static let currentVersion = 1
    public static let customRecipePrefix = "custom-"

    public let version: Int
    public let collections: [RecipeCollection]
    /// Notes keyed by recipe id.
    public let notes: [String: RecipeNote]
    /// Recipes the user wrote; ids start with `customRecipePrefix`.
    public let customRecipes: [Recipe]

    public init(
        collections: [RecipeCollection] = [],
        notes: [String: RecipeNote] = [:],
        customRecipes: [Recipe] = []
    ) {
        self.version = Self.currentVersion
        self.collections = collections
        self.notes = notes
        self.customRecipes = customRecipes
    }

    public static let empty = RecipeLibrarySnapshot()

    private enum CodingKeys: String, CodingKey {
        case version, collections, notes, customRecipes
    }

    /// Tolerant decoding: a broken collection, note or recipe is dropped instead of losing the
    /// whole library.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? c.decodeIfPresent(Int.self, forKey: .version)) ?? Self.currentVersion
        let lossyCollections = try? c.decodeIfPresent([Lossy<RecipeCollection>].self, forKey: .collections)
        collections = (lossyCollections ?? []).compactMap(\.value)
        let lossyNotes = try? c.decodeIfPresent([String: Lossy<RecipeNote>].self, forKey: .notes)
        notes = (lossyNotes ?? [:]).compactMapValues(\.value).filter { !$0.value.isEmpty }
        let lossyRecipes = try? c.decodeIfPresent([Lossy<Recipe>].self, forKey: .customRecipes)
        customRecipes = (lossyRecipes ?? []).compactMap(\.value)
    }

    // MARK: Collections

    /// Trimmed, length-capped collection name; `nil` when empty.
    public static func cleanedCollectionName(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(RecipeCollection.maxNameLength))
    }

    /// True when another collection (or the implicit "Favoriler") already uses this name.
    public func isNameTaken(_ name: String, excluding id: UUID? = nil) -> Bool {
        let folded = TextSearch.fold(name)
        if folded == TextSearch.fold(Self.favoritesName) { return true }
        return collections.contains { $0.id != id && TextSearch.fold($0.name) == folded }
    }

    /// Name of the implicit favorites collection.
    public static let favoritesName = "Favoriler"

    public func collection(id: UUID) -> RecipeCollection? {
        collections.first { $0.id == id }
    }

    /// Adds a collection; `nil` when the name is empty or already used.
    public func addingCollection(
        name: String,
        emoji: String,
        id: UUID = UUID(),
        recipeIds: [String] = [],
        at date: Date
    ) -> (snapshot: RecipeLibrarySnapshot, collection: RecipeCollection)? {
        guard let cleaned = Self.cleanedCollectionName(name), !isNameTaken(cleaned) else { return nil }
        let collection = RecipeCollection(
            id: id,
            name: cleaned,
            emoji: Self.cleanedEmoji(emoji),
            recipeIds: Self.unique(recipeIds),
            createdAt: date
        )
        return (with(collections: collections + [collection]), collection)
    }

    /// Renames (and optionally re-emojis) a collection; unchanged when the name is invalid or taken.
    public func renamingCollection(id: UUID, to name: String, emoji: String? = nil) -> RecipeLibrarySnapshot {
        guard let cleaned = Self.cleanedCollectionName(name), !isNameTaken(cleaned, excluding: id) else { return self }
        return updatingCollection(id: id) { $0.with(name: cleaned, emoji: emoji.map(Self.cleanedEmoji)) }
    }

    public func removingCollection(id: UUID) -> RecipeLibrarySnapshot {
        with(collections: collections.filter { $0.id != id })
    }

    public func adding(recipeId: String, toCollection id: UUID) -> RecipeLibrarySnapshot {
        updatingCollection(id: id) { collection in
            collection.contains(recipeId) ? collection : collection.with(recipeIds: collection.recipeIds + [recipeId])
        }
    }

    public func removing(recipeId: String, fromCollection id: UUID) -> RecipeLibrarySnapshot {
        updatingCollection(id: id) { $0.with(recipeIds: $0.recipeIds.filter { $0 != recipeId }) }
    }

    public func togglingMembership(recipeId: String, collection id: UUID) -> RecipeLibrarySnapshot {
        guard let collection = collection(id: id) else { return self }
        return collection.contains(recipeId)
            ? removing(recipeId: recipeId, fromCollection: id)
            : adding(recipeId: recipeId, toCollection: id)
    }

    public func collections(containing recipeId: String) -> [RecipeCollection] {
        collections.filter { $0.contains(recipeId) }
    }

    // MARK: Notes

    public func note(for recipeId: String) -> RecipeNote? {
        notes[recipeId]
    }

    /// Saves the cleaned note; an empty text without a rating deletes the note.
    public func settingNote(text: String, rating: Int?, for recipeId: String, at date: Date) -> RecipeLibrarySnapshot {
        let note = RecipeNote(text: RecipeNote.cleanedText(text), rating: RecipeNote.clampedRating(rating), updatedAt: date)
        var updated = notes
        updated[recipeId] = note.isEmpty ? nil : note
        return with(notes: updated)
    }

    // MARK: Custom recipes

    public static func isCustomRecipeId(_ id: String) -> Bool {
        id.hasPrefix(customRecipePrefix)
    }

    public static func makeCustomRecipeId(_ uuid: UUID = UUID()) -> String {
        customRecipePrefix + uuid.uuidString.lowercased()
    }

    public func customRecipe(id: String) -> Recipe? {
        customRecipes.first { $0.id == id }
    }

    /// Inserts a new custom recipe or replaces the one with the same id (keeping its position).
    /// Recipes without the custom prefix are ignored so catalog ids can never be shadowed.
    public func upsertingCustomRecipe(_ recipe: Recipe) -> RecipeLibrarySnapshot {
        guard Self.isCustomRecipeId(recipe.id) else { return self }
        if customRecipes.contains(where: { $0.id == recipe.id }) {
            return with(customRecipes: customRecipes.map { $0.id == recipe.id ? recipe : $0 })
        }
        return with(customRecipes: customRecipes + [recipe])
    }

    /// Deletes a custom recipe together with its note and collection memberships.
    public func removingCustomRecipe(id: String) -> RecipeLibrarySnapshot {
        var updatedNotes = notes
        updatedNotes[id] = nil
        return RecipeLibrarySnapshot(
            collections: collections.map { $0.with(recipeIds: $0.recipeIds.filter { $0 != id }) },
            notes: updatedNotes,
            customRecipes: customRecipes.filter { $0.id != id }
        )
    }

    // MARK: Helpers

    private func updatingCollection(id: UUID, _ transform: (RecipeCollection) -> RecipeCollection) -> RecipeLibrarySnapshot {
        with(collections: collections.map { $0.id == id ? transform($0) : $0 })
    }

    private func with(
        collections: [RecipeCollection]? = nil,
        notes: [String: RecipeNote]? = nil,
        customRecipes: [Recipe]? = nil
    ) -> RecipeLibrarySnapshot {
        RecipeLibrarySnapshot(
            collections: collections ?? self.collections,
            notes: notes ?? self.notes,
            customRecipes: customRecipes ?? self.customRecipes
        )
    }

    /// First grapheme of the emoji field, or the default when blank.
    static func cleanedEmoji(_ emoji: String) -> String {
        let trimmed = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return RecipeCollection.defaultEmoji }
        return String(first)
    }

    static func unique(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }
}

/// Decodes a value, or `nil` instead of throwing, so one bad element cannot fail a whole array.
private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: Decoder) throws {
        value = try? Value(from: decoder)
    }
}

// MARK: - Custom recipe drafts

/// Editable form state for a custom recipe; turns into a `Recipe` once valid.
public struct CustomRecipeDraft: Hashable, Sendable {
    public struct Ingredient: Identifiable, Hashable, Sendable {
        public var id: UUID
        public var name: String
        /// Free text so "1,5" and "1.5" both work; empty means "no amount".
        public var amount: String
        public var unit: MeasureUnit?
        public var isOptional: Bool

        public init(id: UUID = UUID(), name: String = "", amount: String = "", unit: MeasureUnit? = nil, isOptional: Bool = false) {
            self.id = id
            self.name = name
            self.amount = amount
            self.unit = unit
            self.isOptional = isOptional
        }
    }

    public struct Step: Identifiable, Hashable, Sendable {
        public var id: UUID
        public var instruction: String
        /// Optional timer in whole minutes; `nil` or 0 means no timer.
        public var timerMinutes: Int?

        public init(id: UUID = UUID(), instruction: String = "", timerMinutes: Int? = nil) {
            self.id = id
            self.instruction = instruction
            self.timerMinutes = timerMinutes
        }
    }

    public enum Issue: Hashable, Sendable {
        case missingTitle
        case invalidTime
        case invalidServings
        case noIngredients
        case noSteps
        case invalidAmount(ingredient: String)

        public var message: String {
            switch self {
            case .missingTitle: return "Tarifine bir ad ver."
            case .invalidTime: return "Süre 1 ile 600 dakika arasında olmalı."
            case .invalidServings: return "Porsiyon 1 ile 20 arasında olmalı."
            case .noIngredients: return "En az bir malzeme ekle."
            case .noSteps: return "En az bir adım yaz."
            case let .invalidAmount(ingredient): return "\"\(ingredient)\" için miktar sayı olmalı."
            }
        }
    }

    public static let timeRange = 1...600
    public static let servingsRange = 1...20
    public static let maxTitleLength = 80
    public static let maxSummaryLength = 280

    /// Existing id when editing; `nil` for a new recipe.
    public var recipeId: String?
    public var title: String
    public var summary: String
    public var category: RecipeCategory
    public var cookingTimeMinutes: Int
    public var servings: Int
    public var difficulty: Difficulty
    public var ingredients: [Ingredient]
    public var steps: [Step]

    public init(
        recipeId: String? = nil,
        title: String = "",
        summary: String = "",
        category: RecipeCategory = .anaYemek,
        cookingTimeMinutes: Int = 30,
        servings: Int = 2,
        difficulty: Difficulty = .easy,
        ingredients: [Ingredient] = [Ingredient()],
        steps: [Step] = [Step()]
    ) {
        self.recipeId = recipeId
        self.title = title
        self.summary = summary
        self.category = category
        self.cookingTimeMinutes = cookingTimeMinutes
        self.servings = servings
        self.difficulty = difficulty
        self.ingredients = ingredients
        self.steps = steps
    }

    /// Draft for editing an existing custom recipe.
    public init(recipe: Recipe) {
        self.init(
            recipeId: recipe.id,
            title: recipe.title,
            summary: recipe.summary,
            category: recipe.category,
            cookingTimeMinutes: recipe.cookingTimeMinutes,
            servings: recipe.servings,
            difficulty: recipe.difficulty,
            ingredients: recipe.ingredients.map { ingredient in
                Ingredient(
                    // The user's own wording is kept in `note` when normalization changed it.
                    name: ingredient.note ?? ingredient.displayName,
                    amount: ingredient.quantity.map(Self.formatAmount) ?? "",
                    unit: ingredient.unit,
                    isOptional: ingredient.isOptional
                )
            },
            steps: recipe.steps.map { step in
                Step(instruction: step.instruction, timerMinutes: step.timerSeconds.map { max(1, $0 / 60) })
            }
        )
    }

    /// Rows the user actually filled in.
    var filledIngredients: [Ingredient] {
        ingredients.filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var filledSteps: [Step] {
        steps.filter { !$0.instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    public var issues: [Issue] {
        var found: [Issue] = []
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { found.append(.missingTitle) }
        if !Self.timeRange.contains(cookingTimeMinutes) { found.append(.invalidTime) }
        if !Self.servingsRange.contains(servings) { found.append(.invalidServings) }
        if filledIngredients.isEmpty { found.append(.noIngredients) }
        if filledSteps.isEmpty { found.append(.noSteps) }
        for ingredient in filledIngredients where !ingredient.amount.trimmingCharacters(in: .whitespaces).isEmpty {
            if Self.parseAmount(ingredient.amount) == nil {
                found.append(.invalidAmount(ingredient: ingredient.name.trimmingCharacters(in: .whitespacesAndNewlines)))
            }
        }
        return found
    }

    public var isValid: Bool { issues.isEmpty }

    /// The finished recipe, or `nil` while the draft has issues. A new draft gets `newId`.
    public func makeRecipe(newId: String = RecipeLibrarySnapshot.makeCustomRecipeId()) -> Recipe? {
        guard isValid else { return nil }
        let id = recipeId ?? newId
        return Recipe(
            id: RecipeLibrarySnapshot.isCustomRecipeId(id) ? id : RecipeLibrarySnapshot.customRecipePrefix + id,
            title: String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTitleLength)),
            summary: String(summary.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxSummaryLength)),
            category: category,
            cookingTimeMinutes: cookingTimeMinutes,
            difficulty: difficulty,
            servings: servings,
            ingredients: filledIngredients.map(Self.makeIngredient),
            steps: filledSteps.map { step in
                let minutes = step.timerMinutes ?? 0
                return RecipeStep(
                    instruction: step.instruction.trimmingCharacters(in: .whitespacesAndNewlines),
                    timerSeconds: minutes > 0 ? minutes * 60 : nil
                )
            }
        )
    }

    /// "1,5" / "1.5" / " 2 " → number; empty or non-positive → `nil`.
    public static func parseAmount(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value.isFinite, value > 0 else { return nil }
        return value
    }

    static func formatAmount(_ value: Double) -> String {
        if value == value.rounded() { return String(Int(value)) }
        return String(value).replacingOccurrences(of: ".", with: ",")
    }

    /// Matching uses the normalized name; the user's wording survives in `note` when it differs.
    static func makeIngredient(_ draft: Ingredient) -> RecipeIngredient {
        let typed = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = TextNormalizer.normalizeIngredient(typed)
        let quantity = parseAmount(draft.amount)
        let keepsOriginal = normalized != TextNormalizer.normalize(typed)
        return RecipeIngredient(
            name: normalized.isEmpty ? TextNormalizer.normalize(typed) : normalized,
            quantity: quantity,
            unit: quantity == nil ? nil : draft.unit,
            note: keepsOriginal ? typed : nil,
            isOptional: draft.isOptional
        )
    }
}
