import Foundation

// MARK: - Units

public enum MeasureUnit: String, Codable, CaseIterable, Sendable {
    case adet
    case gram
    case kilogram
    case mililitre
    case litre
    case paket
    case demet
    case yemekKasigi = "yemek_kasigi"
    case tatliKasigi = "tatli_kasigi"
    case cayKasigi = "cay_kasigi"
    case suBardagi = "su_bardagi"
    case cayBardagi = "cay_bardagi"
    case tutam
    case dis

    public var displayName: String {
        switch self {
        case .adet: return "adet"
        case .gram: return "g"
        case .kilogram: return "kg"
        case .mililitre: return "ml"
        case .litre: return "L"
        case .paket: return "paket"
        case .demet: return "demet"
        case .yemekKasigi: return "yemek kaşığı"
        case .tatliKasigi: return "tatlı kaşığı"
        case .cayKasigi: return "çay kaşığı"
        case .suBardagi: return "su bardağı"
        case .cayBardagi: return "çay bardağı"
        case .tutam: return "tutam"
        case .dis: return "diş"
        }
    }

    /// Units a user can pick when adding pantry items by hand.
    public static let pantryUnits: [MeasureUnit] = [.adet, .gram, .kilogram, .mililitre, .litre, .paket, .demet]
}

// MARK: - Categories

public enum FoodCategory: String, Codable, CaseIterable, Sendable {
    case etTavuk = "et_tavuk"
    case balikDeniz = "balik_deniz"
    case sebzeMeyve = "sebze_meyve"
    case sutUrunleri = "sut_urunleri"
    case kahvaltilik
    case kuruGida = "kuru_gida"
    case bakliyat
    case firin
    case atistirmalik
    case tatliMalzemeleri = "tatli_malzemeleri"
    case icecek
    case temelMalzemeler = "temel_malzemeler"
    case diger

    public var displayName: String {
        switch self {
        case .etTavuk: return "Et & Tavuk"
        case .balikDeniz: return "Balık & Deniz Ürünleri"
        case .sebzeMeyve: return "Sebze & Meyve"
        case .sutUrunleri: return "Süt & Süt Ürünleri"
        case .kahvaltilik: return "Kahvaltılık"
        case .kuruGida: return "Kuru Gıda"
        case .bakliyat: return "Bakliyat"
        case .firin: return "Fırın Ürünleri"
        case .atistirmalik: return "Atıştırmalık"
        case .tatliMalzemeleri: return "Tatlı Malzemeleri"
        case .icecek: return "İçecek"
        case .temelMalzemeler: return "Temel Malzemeler"
        case .diger: return "Diğer"
        }
    }

    public var symbolName: String {
        switch self {
        case .etTavuk: return "fork.knife"
        case .balikDeniz: return "fish"
        case .sebzeMeyve: return "carrot"
        case .sutUrunleri: return "drop"
        case .kahvaltilik: return "sun.horizon"
        case .kuruGida: return "shippingbox"
        case .bakliyat: return "leaf"
        case .firin: return "birthday.cake"
        case .atistirmalik: return "popcorn"
        case .tatliMalzemeleri: return "cup.and.saucer"
        case .icecek: return "waterbottle"
        case .temelMalzemeler: return "takeoutbag.and.cup.and.straw"
        case .diger: return "square.grid.2x2"
        }
    }
}

public enum RecipeCategory: String, Codable, CaseIterable, Sendable {
    case kahvalti
    case corba
    case anaYemek = "ana_yemek"
    case salata
    case makarna
    case atistirmalik
    case tatli
    case icecek

    public var displayName: String {
        switch self {
        case .kahvalti: return "Kahvaltı"
        case .corba: return "Çorba"
        case .anaYemek: return "Ana Yemek"
        case .salata: return "Salata"
        case .makarna: return "Makarna"
        case .atistirmalik: return "Atıştırmalık"
        case .tatli: return "Tatlı"
        case .icecek: return "İçecek"
        }
    }
}

public enum Difficulty: String, Codable, CaseIterable, Sendable {
    case easy, medium, hard

    public var displayName: String {
        switch self {
        case .easy: return "Kolay"
        case .medium: return "Orta"
        case .hard: return "Zor"
        }
    }
}

public enum DietaryTag: String, Codable, CaseIterable, Sendable {
    case saglikli, ekonomik, vejetaryen, vegan

    public var displayName: String {
        switch self {
        case .saglikli: return "Sağlıklı"
        case .ekonomik: return "Ekonomik"
        case .vejetaryen: return "Vejetaryen"
        case .vegan: return "Vegan"
        }
    }
}

/// The 14 major allergens of the Turkish Food Codex / EU Regulation 1169/2011.
///
/// Raw values are persisted (device storage and Firestore `settings/preferences`) and must never
/// change; new cases are appended. Older categories stay supersets for safety: `kuruyemis` still
/// flags peanuts and `kabuklu` still flags the molluscs it always did, so users who picked them
/// before `yerfistigi` / `yumusakca` existed never lose a warning.
public enum Allergen: String, Codable, CaseIterable, Sendable {
    case gluten, sut, yumurta, kuruyemis, balik, kabuklu, soya, susam
    case yerfistigi, kereviz, hardal, sulfit, acibakla, yumusakca

    public var displayName: String {
        switch self {
        case .gluten: return "Gluten"
        case .sut: return "Süt"
        case .yumurta: return "Yumurta"
        case .kuruyemis: return "Kuruyemiş"
        case .balik: return "Balık"
        case .kabuklu: return "Kabuklu deniz ürünleri"
        case .soya: return "Soya"
        case .susam: return "Susam"
        case .yerfistigi: return "Yer fıstığı"
        case .kereviz: return "Kereviz"
        case .hardal: return "Hardal"
        case .sulfit: return "Sülfit"
        case .acibakla: return "Acı bakla (lupin)"
        case .yumusakca: return "Yumuşakçalar (midye, kalamar, ahtapot)"
        }
    }

    /// Known allergens among `rawValues`. Values written by a newer app version are skipped
    /// instead of failing the whole preferences document (which would drop every allergy).
    public static func knownSet(fromRawValues rawValues: [String]) -> Set<Allergen> {
        Set(rawValues.compactMap(Allergen.init(rawValue:)))
    }
}

// MARK: - Inventory

public enum ItemSource: String, Codable, Sendable {
    case manual
    case photoScan = "photo_scan"
    case shoppingList = "shopping_list"
}

public struct InventoryItem: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let normalizedName: String
    public let displayName: String
    public let quantity: Double?
    public let unit: MeasureUnit?
    public let category: FoodCategory
    public let brand: String?
    public let source: ItemSource
    public let createdAt: Date
    public let updatedAt: Date
    /// When the product goes off (estimated with `ShelfLife` or set by the user); `nil` = unknown.
    public let expiresAt: Date?
    /// Where the product is kept; `nil` = unknown (older data).
    public let storage: StorageLocation?
    /// The user said this product has no expiry date ("Tarih yok"): never estimate one.
    /// Different from an unknown product, whose date is simply not known yet.
    public let noExpiry: Bool

    public init(
        id: UUID = UUID(),
        normalizedName: String,
        displayName: String,
        quantity: Double?,
        unit: MeasureUnit?,
        category: FoodCategory,
        brand: String? = nil,
        source: ItemSource,
        createdAt: Date,
        updatedAt: Date,
        expiresAt: Date? = nil,
        storage: StorageLocation? = nil,
        noExpiry: Bool = false
    ) {
        self.id = id
        self.normalizedName = normalizedName
        self.displayName = displayName
        self.quantity = quantity
        self.unit = unit
        self.category = category
        self.brand = brand
        self.source = source
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.expiresAt = expiresAt
        self.storage = storage
        // A real date always wins over "Tarih yok".
        self.noExpiry = noExpiry && expiresAt == nil
    }

    private enum CodingKeys: String, CodingKey {
        case id, normalizedName, displayName, quantity, unit, category, brand, source, createdAt, updatedAt
        case expiresAt, storage, noExpiry
    }

    /// Writes the same keys as before freshness existed; `expiresAt` and `storage` only when set.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(normalizedName, forKey: .normalizedName)
        try c.encode(displayName, forKey: .displayName)
        try c.encodeIfPresent(quantity, forKey: .quantity)
        try c.encodeIfPresent(unit, forKey: .unit)
        try c.encode(category, forKey: .category)
        try c.encodeIfPresent(brand, forKey: .brand)
        try c.encode(source, forKey: .source)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(updatedAt, forKey: .updatedAt)
        try c.encodeIfPresent(expiresAt, forKey: .expiresAt)
        try c.encodeIfPresent(storage, forKey: .storage)
        if noExpiry { try c.encode(true, forKey: .noExpiry) }
    }

    /// Tolerates data written before freshness existed and storage places from newer versions.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedExpiry: Date? = try? c.decodeIfPresent(Date.self, forKey: .expiresAt)
        let rawStorage: String? = try? c.decodeIfPresent(String.self, forKey: .storage)
        self.init(
            id: try c.decode(UUID.self, forKey: .id),
            normalizedName: try c.decode(String.self, forKey: .normalizedName),
            displayName: try c.decode(String.self, forKey: .displayName),
            quantity: try c.decodeIfPresent(Double.self, forKey: .quantity),
            unit: try c.decodeIfPresent(MeasureUnit.self, forKey: .unit),
            category: try c.decode(FoodCategory.self, forKey: .category),
            brand: try c.decodeIfPresent(String.self, forKey: .brand),
            source: try c.decode(ItemSource.self, forKey: .source),
            createdAt: try c.decode(Date.self, forKey: .createdAt),
            updatedAt: try c.decode(Date.self, forKey: .updatedAt),
            expiresAt: decodedExpiry,
            storage: rawStorage.flatMap(StorageLocation.init(rawValue:)),
            noExpiry: (try? c.decodeIfPresent(Bool.self, forKey: .noExpiry)) ?? false
        )
    }

    /// Returns a copy with the given fields replaced; `nil` arguments keep current values
    /// except for quantity/unit which are replaced as a pair. Freshness is kept.
    public func updating(
        displayName: String? = nil,
        quantity: Double?,
        unit: MeasureUnit?,
        category: FoodCategory? = nil,
        at date: Date
    ) -> InventoryItem {
        let newDisplay = displayName ?? self.displayName
        return InventoryItem(
            id: id,
            normalizedName: TextNormalizer.normalizeIngredient(newDisplay),
            displayName: newDisplay,
            quantity: quantity,
            unit: unit,
            category: category ?? self.category,
            brand: brand,
            source: source,
            createdAt: createdAt,
            updatedAt: date,
            expiresAt: expiresAt,
            storage: storage,
            noExpiry: noExpiry
        )
    }

    /// Returns a copy with a new amount; everything else (freshness included) is kept.
    public func withAmount(_ quantity: Double?, unit: MeasureUnit?, at date: Date) -> InventoryItem {
        InventoryItem(
            id: id,
            normalizedName: normalizedName,
            displayName: displayName,
            quantity: quantity,
            unit: unit,
            category: category,
            brand: brand,
            source: source,
            createdAt: createdAt,
            updatedAt: date,
            expiresAt: expiresAt,
            storage: storage,
            noExpiry: noExpiry
        )
    }

    /// Returns a copy with the expiry date and storage place replaced (both may become `nil`).
    /// `date` becomes `updatedAt`, so the change syncs; pass the current `updatedAt` to keep it.
    /// `noExpiry` nil keeps the current choice (a non-nil `expiresAt` always clears it).
    public func withFreshness(
        expiresAt: Date?,
        storage: StorageLocation?,
        noExpiry: Bool? = nil,
        at date: Date
    ) -> InventoryItem {
        InventoryItem(
            id: id,
            normalizedName: normalizedName,
            displayName: displayName,
            quantity: quantity,
            unit: unit,
            category: category,
            brand: brand,
            source: source,
            createdAt: createdAt,
            updatedAt: date,
            expiresAt: expiresAt,
            storage: storage,
            noExpiry: noExpiry ?? self.noExpiry
        )
    }
}

// MARK: - Recipes

public struct RecipeIngredient: Codable, Hashable, Sendable {
    /// Canonical, normalized ingredient name used for matching (e.g. "domates").
    public let name: String
    public let quantity: Double?
    public let unit: MeasureUnit?
    public let note: String?
    /// Optional ingredients (garnish, "isteğe bağlı") never count as missing.
    public let isOptional: Bool
    /// Explicit, recipe-aware substitutes that also satisfy this ingredient.
    public let alternatives: [String]

    public init(
        name: String,
        quantity: Double? = nil,
        unit: MeasureUnit? = nil,
        note: String? = nil,
        isOptional: Bool = false,
        alternatives: [String] = []
    ) {
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.note = note
        self.isOptional = isOptional
        self.alternatives = alternatives
    }

    private enum CodingKeys: String, CodingKey {
        case name, quantity, unit, note, isOptional = "optional", alternatives
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        quantity = try c.decodeIfPresent(Double.self, forKey: .quantity)
        unit = try c.decodeIfPresent(MeasureUnit.self, forKey: .unit)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        isOptional = try c.decodeIfPresent(Bool.self, forKey: .isOptional) ?? false
        alternatives = try c.decodeIfPresent([String].self, forKey: .alternatives) ?? []
    }

    public var displayName: String { TextNormalizer.capitalizedTurkish(name) }

    /// All names (main + substitutes) that satisfy this ingredient.
    public var acceptedNames: [String] { [name] + alternatives }
}

public struct RecipeStep: Codable, Hashable, Sendable {
    public let instruction: String
    public let timerSeconds: Int?

    public init(instruction: String, timerSeconds: Int? = nil) {
        self.instruction = instruction
        self.timerSeconds = timerSeconds
    }
}

public struct Recipe: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let summary: String
    public let category: RecipeCategory
    public let cookingTimeMinutes: Int
    public let difficulty: Difficulty
    public let servings: Int
    public let dietaryTags: [DietaryTag]
    public let ingredients: [RecipeIngredient]
    public let steps: [RecipeStep]
    public let isAiGenerated: Bool
    /// Per-serving nutrition estimate; `nil` when unknown (older data, AI recipes).
    public let nutrition: Nutrition?
    /// Occasions the recipe suits ("Hızlı", "Misafir"…). Unknown raw values are dropped on decode.
    public let occasions: [RecipeOccasion]
    /// Regional cuisine; `nil` when unknown or written by a newer app version.
    public let region: CuisineRegion?

    public init(
        id: String,
        title: String,
        summary: String,
        category: RecipeCategory,
        cookingTimeMinutes: Int,
        difficulty: Difficulty,
        servings: Int,
        dietaryTags: [DietaryTag] = [],
        ingredients: [RecipeIngredient],
        steps: [RecipeStep],
        isAiGenerated: Bool = false,
        nutrition: Nutrition? = nil,
        occasions: [RecipeOccasion] = [],
        region: CuisineRegion? = nil
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.category = category
        self.cookingTimeMinutes = cookingTimeMinutes
        self.difficulty = difficulty
        self.servings = servings
        self.dietaryTags = dietaryTags
        self.ingredients = ingredients
        self.steps = steps
        self.isAiGenerated = isAiGenerated
        self.nutrition = nutrition
        self.occasions = occasions
        self.region = region
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, summary, category, cookingTimeMinutes, difficulty, servings
        case dietaryTags, ingredients, steps, isAiGenerated
        case nutrition, occasions, region
    }

    /// Writes the same keys as before the optional metadata existed; `nutrition`, `occasions`
    /// and `region` are only written when they carry a value.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(summary, forKey: .summary)
        try c.encode(category, forKey: .category)
        try c.encode(cookingTimeMinutes, forKey: .cookingTimeMinutes)
        try c.encode(difficulty, forKey: .difficulty)
        try c.encode(servings, forKey: .servings)
        try c.encode(dietaryTags, forKey: .dietaryTags)
        try c.encode(ingredients, forKey: .ingredients)
        try c.encode(steps, forKey: .steps)
        try c.encode(isAiGenerated, forKey: .isAiGenerated)
        try c.encodeIfPresent(nutrition, forKey: .nutrition)
        if !occasions.isEmpty { try c.encode(occasions, forKey: .occasions) }
        try c.encodeIfPresent(region, forKey: .region)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        summary = try c.decode(String.self, forKey: .summary)
        category = try c.decode(RecipeCategory.self, forKey: .category)
        cookingTimeMinutes = try c.decode(Int.self, forKey: .cookingTimeMinutes)
        difficulty = try c.decode(Difficulty.self, forKey: .difficulty)
        servings = try c.decode(Int.self, forKey: .servings)
        dietaryTags = try c.decodeIfPresent([DietaryTag].self, forKey: .dietaryTags) ?? []
        ingredients = try c.decode([RecipeIngredient].self, forKey: .ingredients)
        steps = try c.decode([RecipeStep].self, forKey: .steps)
        isAiGenerated = try c.decodeIfPresent(Bool.self, forKey: .isAiGenerated) ?? false
        // Optional metadata is decoded tolerantly: malformed or newer values never fail the recipe.
        let decodedNutrition: Nutrition? = try? c.decodeIfPresent(Nutrition.self, forKey: .nutrition)
        nutrition = decodedNutrition
        let rawOccasions: [String]? = try? c.decodeIfPresent([String].self, forKey: .occasions)
        occasions = RecipeOccasion.known(fromRawValues: rawOccasions ?? [])
        let rawRegion: String? = try? c.decodeIfPresent(String.self, forKey: .region)
        region = rawRegion.flatMap(CuisineRegion.init(rawValue:))
    }
}

// MARK: - Shopping

public enum ShoppingSource: String, Codable, Sendable {
    case manual
    case recipe
    case aiRecipe = "ai_recipe"
}

public struct ShoppingItem: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let normalizedName: String
    public let displayName: String
    public let quantity: Double?
    public let unit: MeasureUnit?
    public let isChecked: Bool
    public let source: ShoppingSource
    public let recipeTitle: String?
    public let createdAt: Date
    /// Last change time; resolves conflicts between devices (newest wins).
    public let updatedAt: Date

    public init(
        id: UUID = UUID(),
        normalizedName: String,
        displayName: String,
        quantity: Double? = nil,
        unit: MeasureUnit? = nil,
        isChecked: Bool = false,
        source: ShoppingSource,
        recipeTitle: String? = nil,
        createdAt: Date,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.normalizedName = normalizedName
        self.displayName = displayName
        self.quantity = quantity
        self.unit = unit
        self.isChecked = isChecked
        self.source = source
        self.recipeTitle = recipeTitle
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, normalizedName, displayName, quantity, unit, isChecked, source, recipeTitle, createdAt, updatedAt
    }

    /// Tolerates data written before `updatedAt` existed (v0.1 local files).
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(UUID.self, forKey: .id),
            normalizedName: try c.decode(String.self, forKey: .normalizedName),
            displayName: try c.decode(String.self, forKey: .displayName),
            quantity: try c.decodeIfPresent(Double.self, forKey: .quantity),
            unit: try c.decodeIfPresent(MeasureUnit.self, forKey: .unit),
            isChecked: try c.decodeIfPresent(Bool.self, forKey: .isChecked) ?? false,
            source: try c.decodeIfPresent(ShoppingSource.self, forKey: .source) ?? .manual,
            recipeTitle: try c.decodeIfPresent(String.self, forKey: .recipeTitle),
            createdAt: try c.decode(Date.self, forKey: .createdAt),
            updatedAt: try c.decodeIfPresent(Date.self, forKey: .updatedAt)
        )
    }

    public func toggled(at date: Date) -> ShoppingItem {
        ShoppingItem(
            id: id,
            normalizedName: normalizedName,
            displayName: displayName,
            quantity: quantity,
            unit: unit,
            isChecked: !isChecked,
            source: source,
            recipeTitle: recipeTitle,
            createdAt: createdAt,
            updatedAt: date
        )
    }
}

// MARK: - Preferences

public struct UserPreferences: Codable, Hashable, Sendable {
    public let allergies: Set<Allergen>
    public let dislikedIngredients: [String]
    public let defaultServings: Int
    /// Recipe ids (catalog or saved AI recipes) the user starred.
    public let favoriteRecipeIds: [String]

    public init(
        allergies: Set<Allergen> = [],
        dislikedIngredients: [String] = [],
        defaultServings: Int = 2,
        favoriteRecipeIds: [String] = []
    ) {
        self.allergies = allergies
        self.dislikedIngredients = dislikedIngredients
        self.defaultServings = defaultServings
        self.favoriteRecipeIds = favoriteRecipeIds
    }

    private enum CodingKeys: String, CodingKey {
        case allergies, dislikedIngredients, defaultServings, favoriteRecipeIds
    }

    /// Tolerates data written by older versions (missing keys fall back to defaults).
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Decoded as strings so an allergen unknown to this version cannot fail the whole document.
        let rawAllergies = try c.decodeIfPresent([String].self, forKey: .allergies) ?? []
        self.init(
            allergies: Allergen.knownSet(fromRawValues: rawAllergies),
            dislikedIngredients: try c.decodeIfPresent([String].self, forKey: .dislikedIngredients) ?? [],
            defaultServings: try c.decodeIfPresent(Int.self, forKey: .defaultServings) ?? 2,
            favoriteRecipeIds: try c.decodeIfPresent([String].self, forKey: .favoriteRecipeIds) ?? []
        )
    }

    public static let empty = UserPreferences()

    /// Returns a copy with only the given fields changed.
    public func with(
        allergies: Set<Allergen>? = nil,
        dislikedIngredients: [String]? = nil,
        defaultServings: Int? = nil,
        favoriteRecipeIds: [String]? = nil
    ) -> UserPreferences {
        UserPreferences(
            allergies: allergies ?? self.allergies,
            dislikedIngredients: dislikedIngredients ?? self.dislikedIngredients,
            defaultServings: defaultServings ?? self.defaultServings,
            favoriteRecipeIds: favoriteRecipeIds ?? self.favoriteRecipeIds
        )
    }
}
