import Foundation

// Shared contract for the AI features. The Gemini adapter lives in the app target;
// everything here is pure and tested on Linux.

/// AI features that count against usage limits.
public enum AIFeature: String, CaseIterable, Codable, Sendable {
    case photoScan
    case chef
    /// Reading a grocery receipt photo into pantry items.
    case receiptScan
    /// Turning a pasted recipe text / web page into a structured recipe.
    case recipeImport
    /// A multi-day meal plan built from the pantry.
    case mealPlan
    /// One message in the conversational chef.
    case chefChat
    /// Estimating a cooked dish (name, nutrition) from a photo.
    case dishAnalysis
}

/// A product the vision model believes is visible. Never written to the pantry directly:
/// the user reviews, edits and confirms first (AI_SPEC §8).
public struct ScannedItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    /// Canonical ingredient name (normalized), e.g. "süt".
    public let normalizedName: String
    public let displayName: String
    /// `nil` unless explicitly readable on the package — never invented.
    public let quantity: Double?
    public let unit: MeasureUnit?
    public let brand: String?
    public let category: FoodCategory
    /// 0...1, internal only; used to pre-deselect doubtful items.
    public let confidence: Double

    public init(
        id: UUID = UUID(),
        normalizedName: String,
        displayName: String,
        quantity: Double?,
        unit: MeasureUnit?,
        brand: String?,
        category: FoodCategory,
        confidence: Double
    ) {
        self.id = id
        self.normalizedName = normalizedName
        self.displayName = displayName
        self.quantity = quantity
        self.unit = quantity == nil ? nil : unit
        self.brand = brand
        self.category = category
        self.confidence = min(max(confidence, 0), 1)
    }
}

/// What the user asks the AI Chef for. Only the context the model needs (AI_SPEC §10).
public struct ChefRequest: Equatable, Sendable {
    /// Normalized names of pantry items the user wants to cook with.
    public let ingredients: [String]
    /// Free text from the user, e.g. "hafif bir akşam yemeği". Trimmed and length-limited.
    public let note: String
    public let maxMinutes: Int?
    public let servings: Int
    public let dietaryTags: Set<DietaryTag>
    public let allergies: Set<Allergen>
    public let dislikedIngredients: [String]
    /// When true the recipe may only use `ingredients` plus basic staples.
    public let onlyWhatIHave: Bool
    /// Pantry items about to go off: the recipe should be built around them.
    public let useSoon: [String]
    /// Cooked leftovers (e.g. "pilav", "haşlanmış tavuk") to turn into a new dish. Count as available.
    public let leftovers: [String]
    /// In-season produce for the current month, preferred when it fits.
    public let seasonalProduce: [String]
    /// Cheap, everyday ingredients and as few purchases as possible.
    public let budgetFriendly: Bool
    /// Child-friendly: mild, no alcohol, no whole nuts, soft textures.
    public let forKids: Bool
    /// Regional cuisine style to lean on; `nil` = any.
    public let region: CuisineRegion?
    /// Short, already compact summary of what the user tends to like (see `TasteProfile`).
    public let tasteSummary: String

    public static let maxNoteLength = 300
    public static let maxListLength = 20
    public static let maxTasteSummaryLength = 280

    public init(
        ingredients: [String],
        note: String = "",
        maxMinutes: Int? = nil,
        servings: Int = 2,
        dietaryTags: Set<DietaryTag> = [],
        allergies: Set<Allergen> = [],
        dislikedIngredients: [String] = [],
        onlyWhatIHave: Bool = false,
        useSoon: [String] = [],
        leftovers: [String] = [],
        seasonalProduce: [String] = [],
        budgetFriendly: Bool = false,
        forKids: Bool = false,
        region: CuisineRegion? = nil,
        tasteSummary: String = ""
    ) {
        self.ingredients = ingredients
        self.note = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxNoteLength))
        self.maxMinutes = maxMinutes
        self.servings = min(max(servings, 1), 12)
        self.dietaryTags = dietaryTags
        self.allergies = allergies
        self.dislikedIngredients = dislikedIngredients
        self.onlyWhatIHave = onlyWhatIHave
        self.useSoon = Self.cleanList(useSoon)
        self.leftovers = Self.cleanList(leftovers)
        self.seasonalProduce = Self.cleanList(seasonalProduce)
        self.budgetFriendly = budgetFriendly
        self.forKids = forKids
        self.region = region
        self.tasteSummary = String(
            tasteSummary.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTasteSummaryLength)
        )
    }

    /// Trimmed, non-empty, de-duplicated (case-insensitive) and capped at `maxListLength`.
    static func cleanList(_ values: [String]) -> [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for value in values {
            let trimmed = String(value.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
            let key = TextNormalizer.normalize(trimmed)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            result.append(trimmed)
            if result.count == maxListLength { break }
        }
        return result
    }
}

/// An AI recipe the user chose to keep. Synced like pantry items.
public struct SavedRecipe: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let recipe: Recipe
    public let createdAt: Date
    public let updatedAt: Date

    public init(id: UUID = UUID(), recipe: Recipe, createdAt: Date, updatedAt: Date? = nil) {
        self.id = id
        self.recipe = recipe
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}

extension SavedRecipe: SyncRecord {}
