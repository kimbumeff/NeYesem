import Foundation

// MARK: - Matching

public enum MatchTier: Sendable {
    /// "Dolabımdakilerle" — nothing required is missing.
    case canCookNow
    /// "1 Malzeme Al" — exactly one ingredient type is missing.
    case oneMissing
    case moreMissing
}

public struct RecipeMatch: Identifiable, Hashable, Sendable {
    public let recipe: Recipe
    public let owned: [RecipeIngredient]
    public let missing: [RecipeIngredient]

    public var id: String { recipe.id }
    public var ownedCount: Int { owned.count }
    public var missingCount: Int { missing.count }

    /// Share of required ingredients the user already has (0...1).
    public var score: Double {
        let total = owned.count + missing.count
        return total == 0 ? 1 : Double(owned.count) / Double(total)
    }

    public var tier: MatchTier {
        switch missing.count {
        case 0: return .canCookNow
        case 1: return .oneMissing
        default: return .moreMissing
        }
    }

    /// Natural-language summary per spec ("3 malzemen var", "1 malzeme eksik").
    public var summaryText: String {
        if missing.isEmpty { return "Tüm malzemeler dolabında" }
        if owned.isEmpty { return "\(missing.count) malzeme eksik" }
        return "\(owned.count) malzemen var · \(missing.count) malzeme eksik"
    }

    /// True if the given ingredient is satisfied by the user's inventory.
    public func isOwned(_ ingredient: RecipeIngredient) -> Bool {
        owned.contains(ingredient)
    }
}

/// Deterministic, presence-based recipe matching. No AI call involved.
/// Pantry names satisfy recipe names through `IngredientMatcher` (exact name, or a generic/specific
/// variety of it: pantry "mercimek" cooks "kırmızı mercimek", pantry "tavuk göğsü" cooks "tavuk").
public struct RecipeMatcher: Sendable {
    /// Ingredients every kitchen is assumed to have (water and salt by default).
    public let alwaysAvailable: Set<String>
    private let freeNames: Set<String>

    public init(alwaysAvailable: Set<String> = ["su", "tuz"]) {
        self.alwaysAvailable = alwaysAvailable
        self.freeNames = Set(alwaysAvailable.map(TextNormalizer.normalizeIngredient))
    }

    public func match(_ recipe: Recipe, inventory: [InventoryItem]) -> RecipeMatch {
        match(recipe, ownedNames: Self.ownedNames(inventory))
    }

    public func rank(_ recipes: [Recipe], inventory: [InventoryItem]) -> [RecipeMatch] {
        // One lookup for the whole catalog: the pantry does not change during a ranking, so each
        // distinct ingredient name is normalized and checked against the pantry only once.
        var lookup = RecipeMatchLookup(ownedNames: Self.ownedNames(inventory), freeNames: freeNames)
        var matches: [RecipeMatch] = []
        matches.reserveCapacity(recipes.count)
        for recipe in recipes {
            matches.append(lookup.match(recipe))
        }
        return matches
            .sorted { lhs, rhs in
                if lhs.missingCount != rhs.missingCount { return lhs.missingCount < rhs.missingCount }
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return TurkishCollation.areInIncreasingOrder(lhs.recipe.title, rhs.recipe.title)
            }
    }

    func match(_ recipe: Recipe, ownedNames: Set<String>) -> RecipeMatch {
        var lookup = RecipeMatchLookup(ownedNames: ownedNames, freeNames: freeNames)
        return lookup.match(recipe)
    }

    static func ownedNames(_ inventory: [InventoryItem]) -> Set<String> {
        Set(inventory.map { TextNormalizer.normalizeIngredient($0.normalizedName) })
    }
}

/// Memo for one matching pass of `RecipeMatcher` (a fixed pantry). Recipes share most ingredient
/// names ("soğan", "zeytinyağı"), so normalizing a name and testing it against every pantry name
/// happens once per distinct name instead of once per recipe line. Results are identical to the
/// unmemoized rule: required = not optional and not always available; owned = any accepted name
/// is satisfied by the pantry; both lists keep the recipe's ingredient order.
struct RecipeMatchLookup {
    let ownedNames: Set<String>
    let freeNames: Set<String>
    private var normalizedByRaw: [String: String] = [:]
    private var satisfiedByName: [String: Bool] = [:]

    init(ownedNames: Set<String>, freeNames: Set<String>) {
        self.ownedNames = ownedNames
        self.freeNames = freeNames
    }

    mutating func match(_ recipe: Recipe) -> RecipeMatch {
        var owned: [RecipeIngredient] = []
        var missing: [RecipeIngredient] = []
        for ingredient in recipe.ingredients {
            if ingredient.isOptional { continue }
            if freeNames.contains(normalized(ingredient.name)) { continue }
            if isOwned(ingredient) {
                owned.append(ingredient)
            } else {
                missing.append(ingredient)
            }
        }
        return RecipeMatch(recipe: recipe, owned: owned, missing: missing)
    }

    private mutating func isOwned(_ ingredient: RecipeIngredient) -> Bool {
        for name in ingredient.acceptedNames {
            if isSatisfied(normalized(name)) { return true }
        }
        return false
    }

    private mutating func normalized(_ raw: String) -> String {
        if let cached = normalizedByRaw[raw] { return cached }
        let value = TextNormalizer.normalizeIngredient(raw)
        normalizedByRaw[raw] = value
        return value
    }

    private mutating func isSatisfied(_ name: String) -> Bool {
        if let cached = satisfiedByName[name] { return cached }
        let value = IngredientMatcher.isSatisfied(name, byAnyOf: ownedNames)
        satisfiedByName[name] = value
        return value
    }
}

// MARK: - Allergy & dislikes (deterministic, never delegated to AI)

/// One ingredient a user with allergies should swap or skip.
public struct AllergenSubstitution: Hashable, Sendable {
    /// The recipe's ingredient name that contains an avoided allergen.
    public let ingredient: String
    /// A safe substitute listed by the recipe; `nil` when the ingredient is optional and can be left out.
    public let alternative: String?
    /// The avoided allergens found in `ingredient`.
    public let allergens: Set<Allergen>

    public init(ingredient: String, alternative: String?, allergens: Set<Allergen>) {
        self.ingredient = ingredient
        self.alternative = alternative
        self.allergens = allergens
    }
}

public enum AllergyGuard {
    /// Stems matched word by word: every word but the last must equal a name token exactly, the
    /// last word matches as a token prefix ("süt" → "sütlü", "balığ" → "balığı"). Words of two
    /// letters or fewer ("un") only match exactly.
    static let keywords: [Allergen: [String]] = [
        .gluten: ["un", "buğday", "buğday unu", "tam buğday unu", "ekmek", "ekmeğ", "makarna", "bulgur", "irmik",
                  "yufka", "şehriye", "lavaş", "galeta", "galeta unu", "erişte", "kuskus", "bisküvi", "pide",
                  "simit", "simid", "tortilla", "mantı", "kadayıf", "çavdar", "yulaf", "kraker", "börek", "böreğ",
                  "hamur", "milföy", "gofret", "spagetti", "penne", "lazanya"],
        .sut: ["süt", "yoğurt", "yoğurd", "peynir", "kaşar", "tereyağ", "krema", "kaymak", "labne",
               "ayran", "beşamel", "süzme yoğurt", "kefir", "mozzarella", "parmesan", "krem şanti"],
        .yumurta: ["yumurta", "mayonez"],
        // Still flags peanuts ("fıstık", "yer fıstığı"): users who picked "Kuruyemiş" before
        // `.yerfistigi` existed must not lose a warning.
        .kuruyemis: ["fındık", "fındığ", "ceviz", "badem", "fıstık", "fıstığ", "antep fıstığı", "kaju",
                     "çam fıstığı", "kuruyemiş", "pekan", "yerfıstık", "yerfıstığ"],
        .balik: ["balık", "balığ", "somon", "hamsi", "levrek", "çipura", "uskumru", "sardalya", "sardalye",
                 "alabalık", "alabalığ", "palamut", "lüfer", "ançüez", "mezgit", "istavrit", "orkinos"],
        // Crustaceans, plus the molluscs this category always covered (kept for existing users;
        // mollusc-only allergies use `.yumusakca`).
        .kabuklu: ["karides", "midye", "yengeç", "yengec", "ıstakoz", "kalamar", "ahtapot", "istiridye", "kerevit"],
        .soya: ["soya", "soya sosu", "tofu", "edamame"],
        .susam: ["susam", "tahin", "simit", "simid"],
        // Peanut. Bare "fıstık" is ambiguous in Turkish (peanut or pistachio), so it is matched
        // exactly in `exactKeywords`; named tree nuts are exempted below.
        .yerfistigi: ["yer fıstık", "yer fıstığ", "yerfıstık", "yerfıstığ", "fıstık ezme", "fıstık yağ"],
        // "bulyon": Turkish stock cubes commonly list celery.
        .kereviz: ["kereviz", "bulyon"],
        // Turkish mayonnaise and sauces made with it typically contain mustard.
        .hardal: ["hardal", "mayonez"],
        // Conservative: wine, every vinegar (grape/wine vinegar carries sulphites and many others
        // have them added), sulphured dried apricots and bottled lemon sauce. Sun-dried
        // ("gün kurusu") apricots are not matched because "kurusu" ≠ "kuru".
        .sulfit: ["sülfit", "sülfür", "kükürt", "şarap", "şarab", "sirke", "balzamik", "kuru kayısı",
                  "limon sosu"],
        .acibakla: ["acı bakla", "lupin", "termiye", "termis"],
        .yumusakca: ["midye", "kalamar", "ahtapot", "istiridye", "salyangoz", "deniz tarağ", "mürekkep balığ",
                     "sübye", "deniz kulağ"]
    ]

    /// Whole-token-only keywords whose stems would over-match as prefixes
    /// ("kek" vs "kekik", "arpa" vs "arpacık", "bira" vs "biraz").
    static let exactKeywords: [Allergen: [String]] = [
        .gluten: ["unu", "unlu", "unun", "arpa", "arpası", "kek", "keki", "bira", "birası"],
        .sut: ["lor"],
        // Bare "fıstık" may be peanut; "antep/çam/şam fıstığı" are exempted.
        .yerfistigi: ["fıstık", "fıstığı", "fıstıklı", "fıstıkları"],
        // E-numbers of sulphur dioxide and sulphites.
        .sulfit: ["e220", "e221", "e222", "e223", "e224", "e226", "e227", "e228"]
    ]

    /// Phrases that look like an allergen keyword but are not that allergen ("pirinç unu" is gluten-free).
    static let exemptions: [Allergen: [String]] = [
        .gluten: ["pirinç unu", "pirinç unlu", "pirinç ununu", "pirinç unuyla", "mısır unu", "nohut unu", "badem unu", "patates unu", "karabuğday unu",
                  "hindistan cevizi unu", "lupin unu", "acı bakla unu"],
        .sut: ["hindistan cevizi sütü", "badem sütü", "soya sütü", "yulaf sütü", "pirinç sütü", "fındık sütü",
               "hindistan cevizi kreması"],
        // Kerevitaş is a frozen-vegetable brand, not crayfish.
        .kabuklu: ["kerevitaş"],
        // Tree nuts called "fıstık" are not peanuts (they stay `.kuruyemis`).
        .yerfistigi: ["antep fıstığı", "antep fıstık", "antep fıstıklı", "antep fıstığının", "antep fıstıkları",
                      "çam fıstığı", "çam fıstık", "çam fıstıklı", "şam fıstığı", "şam fıstık", "şam fıstıklı"]
    ]

    /// A name containing one of these words is explicitly free of the allergen ("glutensiz makarna").
    static let freeFromMarkers: [Allergen: [String]] = [
        .gluten: ["glutensiz"],
        .sut: ["sütsüz"],
        .yumurta: ["yumurtasız"],
        .hardal: ["hardalsız"],
        .kereviz: ["kerevizsiz"],
        .sulfit: ["sülfitsiz", "sülfürsüz", "kükürtsüz"]
    ]

    /// STRICT: allergens present in any ingredient, optional ones and substitutes included.
    /// Use this for safety checks of AI-generated recipes and for warnings on the detail screen.
    public static func allergens(in recipe: Recipe) -> Set<Allergen> {
        recipe.ingredients.flatMap(\.acceptedNames).reduce(into: narrativeAllergens(recipe)) { found, name in
            found.formUnion(allergens(inIngredientNamed: name))
        }
    }

    /// Prose is not a list of interchangeable ingredients. A safe alternative in the
    /// shopping list must not hide a contradictory sauce, tip or cooking instruction.
    private static let proseCache = AllergenScanCache()

    private static func narrativeAllergens(_ recipe: Recipe) -> Set<Allergen> {
        var fields = [recipe.title, recipe.summary] + recipe.steps.map(\.instruction)
        if let en = recipe.englishText(in: .en) {
            fields += [en.title, en.summary] + en.steps
        }
        for note in recipe.ingredients.compactMap(\.note) {
            fields.append(note)
            if let translated = EnglishContent.table(for: .en)?.notes[note] { fields.append(translated) }
        }
        let text = fields.joined(separator: "\n")
        if let cached = proseCache.value(for: text) { return cached }
        let result = allergens(inText: text)
        if !recipe.isAiGenerated && text.utf8.count <= 8192 { proseCache.store(result, for: text) }
        return result
    }

    // English words are whole tokens. For example, "eggplant" is not an egg.
    private static let englishWords: [Allergen: Set<String>] = [
        .gluten: ["gluten","wheat","flour","bread","breadcrumbs","pasta","barley","rye","oats","semolina","noodles","bulgur","couscous"],
        .sut: ["milk","ayran","yogurt","yoghurt","cheese","butter","cream","whey","dairy","buttermilk","ghee","feta"],
        .yumurta: ["egg","eggs","yolk","yolks","mayonnaise","mayo"],
        .kuruyemis: ["nut","nuts","almond","almonds","walnut","walnuts","hazelnut","hazelnuts","pistachio","pistachios","cashew","cashews","peanut","peanuts","pecans"],
        .balik: ["fish","salmon","tuna","anchovy","anchovies","trout","sardines","cod"],
        .kabuklu: ["shrimp","prawn","prawns","crab","lobster","shellfish","mussel","mussels","squid","octopus","oysters"],
        .soya: ["soya","soybean","soybeans","tofu","edamame"],
        .susam: ["sesame","tahini","tahina"],
        .yerfistigi: ["peanut","peanuts","groundnut","groundnuts"],
        .kereviz: ["celery","celeriac"],
        .hardal: ["mustard","mayonnaise","mayo"],
        .sulfit: ["sulfite","sulfites","sulphite","sulphites","vinegar","wine"],
        .acibakla: ["lupin","lupine"],
        .yumusakca: ["mollusc","mollusk","mussel","mussels","squid","octopus","oyster","oysters","clams","scallops"]
    ]

    private static func englishAllergens(_ text: String) -> Set<Allergen> {
        let lower = text.lowercased()
        // Remove only the rice-flour phrase. A second flour mention must still count.
        let english = lower.contains("flour")
            ? lower.replacingOccurrences(of: #"\brice[ \t]+flour\b"#, with: " ", options: .regularExpression)
            : lower
        var words = Set(english.split(whereSeparator: { !$0.isLetter }).map(String.init))
        // "Soy" is also the Turkish instruction to peel a vegetable.
        if lower == "soy" || lower.contains("soy ") && ["sauce", "milk", "protein", "beans", "flour", "oil"].contains(where: { lower.contains("soy " + $0) }) {
            words.insert("soya")
        }
        return Set(Allergen.allCases.filter { !(englishWords[$0] ?? []).isDisjoint(with: words) })
    }

    // A conservative index only shortlists groups. The original matcher still
    // checks each phrase and its exemptions before accepting a match.
    private static let proseIndex: [String: Set<Allergen>] = {
        var result: [String: Set<Allergen>] = [:]
        for group in Allergen.allCases {
            for phrase in (keywords[group] ?? []) + (exactKeywords[group] ?? []) {
                if let first = phrase.split(separator: " ").first {
                    result[String(first.prefix(2)), default: []].insert(group)
                }
            }
        }
        return result
    }()

    public static func allergens(inText text: String) -> Set<Allergen> {
        let normalized = TextNormalizer.strippingPunctuation(TextNormalizer.normalize(text))
        let tokens = normalized.split(separator: " ").filter { !$0.hasPrefix("balıkesir") }.map(String.init)
        var found = englishAllergens(text)
        var groups = Set<Allergen>()
        for token in tokens {
            if let candidates = proseIndex[String(token.prefix(2))] { groups.formUnion(candidates) }
        }
        let cleanText = tokens.joined(separator: " ")
        for group in groups where !found.contains(group) {
            // A free-from marker must never exempt a separate ingredient.
            let markers = freeFromMarkers[group] ?? []
            let cleaned = markers.isEmpty ? cleanText : tokens.filter { !markers.contains($0) }.joined(separator: " ")
            if AllergenMatcher.contains(group, in: cleaned) { found.insert(group) }
        }
        return found
    }

    /// Allergens detected in a single ingredient name (Turkish suffixes, brands and punctuation tolerated).
    /// Memoized: the scan is pure, and filtering the catalog asks about the same few hundred names
    /// on every allergy change (uncached, one tap re-scanned ~5000 names on the main thread).
    public static func allergens(inIngredientNamed name: String) -> Set<Allergen> {
        if let cached = cache.value(for: name) { return cached }
        let found = scanAllergens(inIngredientNamed: name)
        cache.store(found, for: name)
        return found
    }

    /// Scans every ingredient name of `recipes` once so later allergy filtering only reads the
    /// cache. Thread-safe; call it off the main thread right after the catalog loads.
    public static func prewarm(_ recipes: [Recipe]) {
        for recipe in recipes {
            _ = narrativeAllergens(recipe)
            for ingredient in recipe.ingredients {
                for name in ingredient.acceptedNames {
                    _ = allergens(inIngredientNamed: name)
                }
            }
        }
    }

    private static let cache = AllergenScanCache()

    static func scanAllergens(inIngredientNamed name: String) -> Set<Allergen> {
        let raw = TextNormalizer.strippingPunctuation(TextNormalizer.normalize(name))
        let rawTokens = raw.split(separator: " ").map(String.init)
        // The canonical form may drop words ("glutensiz makarna" → "makarna"), so free-from
        // markers are read from the raw name and apply to both variants.
        let variants = [raw, TextNormalizer.normalizeIngredient(name)]
        return englishAllergens(name).union(Allergen.allCases.filter { allergen in
            let markers = freeFromMarkers[allergen] ?? []
            if rawTokens.contains(where: { markers.contains($0) }) { return false }
            return variants.contains { AllergenMatcher.contains(allergen, in: $0) }
        })
    }

    /// LENIENT display rule: safe when every required ingredient has at least one accepted name
    /// (main name or a listed alternative) free of `allergies`. Optional ingredients are ignored.
    public static func isSafe(_ recipe: Recipe, for allergies: Set<Allergen>) -> Bool {
        guard !allergies.isEmpty else { return true }
        if recipe.isAiGenerated { return allergens(in: recipe).isDisjoint(with: allergies) }
        guard narrativeAllergens(recipe).isDisjoint(with: allergies) else { return false }
        return recipe.ingredients.allSatisfy { ingredient in
            ingredient.isOptional
                || ingredient.acceptedNames.contains { allergens(inIngredientNamed: $0).isDisjoint(with: allergies) }
        }
    }

    /// Same lenient rule as `isSafe(_:for:)` with the user's allergies.
    public static func isSafe(_ recipe: Recipe, for preferences: UserPreferences) -> Bool {
        isSafe(recipe, for: preferences.allergies)
    }

    /// Ingredients to swap (or skip, when optional) so a lenient-safe recipe is cooked safely.
    /// Required ingredients without a safe alternative are not listed (the recipe is unsafe then).
    public static func substitutions(in recipe: Recipe, avoiding allergies: Set<Allergen>) -> [AllergenSubstitution] {
        guard !allergies.isEmpty else { return [] }
        return recipe.ingredients.compactMap { ingredient -> AllergenSubstitution? in
            let conflicts = allergens(inIngredientNamed: ingredient.name).intersection(allergies)
            guard !conflicts.isEmpty else { return nil }
            let safe = ingredient.alternatives.first { allergens(inIngredientNamed: $0).isDisjoint(with: allergies) }
            if let safe {
                return AllergenSubstitution(ingredient: ingredient.name, alternative: safe, allergens: conflicts)
            }
            if ingredient.isOptional {
                return AllergenSubstitution(ingredient: ingredient.name, alternative: nil, allergens: conflicts)
            }
            return nil
        }
    }

    public static func containsDisliked(_ recipe: Recipe, disliked: [String]) -> Bool {
        let dislikedNames = disliked.map(TextNormalizer.normalizeIngredient).filter { !$0.isEmpty }
        let names = recipe.ingredients.map { TextNormalizer.normalizeIngredient($0.name) }
        return names.contains { name in dislikedNames.contains { TextNormalizer.containsWord(name, $0) } }
    }
}

/// Token-based keyword matching for `AllergyGuard`.
/// Lock-protected memo for `AllergyGuard.allergens(inIngredientNamed:)`. Bounded: user-typed
/// names can add entries, so it starts over when it grows past `limit` (the catalog needs ~1000).
final class AllergenScanCache: @unchecked Sendable {
    static let limit = 8000

    private let lock = NSLock()
    private var storage: [String: Set<Allergen>] = [:]

    func value(for name: String) -> Set<Allergen>? {
        lock.lock()
        defer { lock.unlock() }
        return storage[name]
    }

    func store(_ allergens: Set<Allergen>, for name: String) {
        lock.lock()
        defer { lock.unlock() }
        if storage.count >= Self.limit { storage.removeAll(keepingCapacity: true) }
        storage[name] = allergens
    }

    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return storage.count
    }
}

enum AllergenMatcher {
    /// Keywords this short only match whole tokens.
    static let shortKeywordLength = 2

    static func contains(_ allergen: Allergen, in name: String) -> Bool {
        let tokens = removingExemptions(for: allergen, from: name).split(separator: " ").map(String.init)
        guard !tokens.isEmpty else { return false }
        let markers = AllergyGuard.freeFromMarkers[allergen] ?? []
        if tokens.contains(where: { markers.contains($0) }) { return false }
        let stems = AllergyGuard.keywords[allergen] ?? []
        let exact = AllergyGuard.exactKeywords[allergen] ?? []
        return stems.contains { matches($0, tokens: tokens, prefixLast: true) }
            || exact.contains { matches($0, tokens: tokens, prefixLast: false) }
    }

    static func removingExemptions(for allergen: Allergen, from name: String) -> String {
        let phrases = AllergyGuard.exemptions[allergen] ?? []
        return phrases.reduce(" \(name) ") { padded, phrase in
            padded.replacingOccurrences(of: " \(phrase) ", with: " ")
        }
    }

    /// Consecutive-token match; the keyword's last word may be a prefix of its token.
    static func matches(_ keyword: String, tokens: [String], prefixLast: Bool) -> Bool {
        let words = keyword.split(separator: " ").map(String.init)
        guard let last = words.last, words.count <= tokens.count else { return false }
        let usePrefix = prefixLast && last.count > shortKeywordLength
        for start in 0...(tokens.count - words.count) {
            let isHit = words.enumerated().allSatisfy { offset, word in
                let token = tokens[start + offset]
                if offset == words.count - 1, usePrefix { return token.hasPrefix(word) }
                return token == word
            }
            if isHit { return true }
        }
        return false
    }
}

// MARK: - Filtering

public enum TimeFilter: String, CaseIterable, Sendable {
    case upTo10, upTo20, upTo30, fortyFivePlus

    public var displayName: String {
        switch self {
        case .upTo10: return "10 dk"
        case .upTo20: return "20 dk"
        case .upTo30: return "30 dk"
        case .fortyFivePlus: return "30+ dk"
        }
    }

    public func accepts(_ minutes: Int) -> Bool {
        switch self {
        case .upTo10: return minutes <= 10
        case .upTo20: return minutes <= 20
        case .upTo30: return minutes <= 30
        // Buckets are contiguous: every duration fits at least one filter (31–44 used to fit none).
        // The case name is kept for source/persistence compatibility.
        case .fortyFivePlus: return minutes > 30
        }
    }
}

public struct RecipeFilter: Equatable, Sendable {
    public let category: RecipeCategory?
    public let time: TimeFilter?
    public let tags: Set<DietaryTag>
    public let searchText: String
    public let excludeAllergens: Bool
    public let excludeDisliked: Bool

    public init(
        category: RecipeCategory? = nil,
        time: TimeFilter? = nil,
        tags: Set<DietaryTag> = [],
        searchText: String = "",
        excludeAllergens: Bool = true,
        excludeDisliked: Bool = false
    ) {
        self.category = category
        self.time = time
        self.tags = tags
        self.searchText = searchText
        self.excludeAllergens = excludeAllergens
        self.excludeDisliked = excludeDisliked
    }

    /// Allergy filtering uses `AllergyGuard.isSafe` (lenient display rule): a recipe stays visible
    /// when every required ingredient has a safe accepted name. The detail screen should still warn
    /// with the strict `AllergyGuard.allergens(in:)` and show `AllergyGuard.substitutions(in:avoiding:)`.
    public func apply(_ matches: [RecipeMatch], preferences: UserPreferences) -> [RecipeMatch] {
        let query = TextSearch.fold(searchText)
        return matches.filter { match in
            let recipe = match.recipe
            if let category, recipe.category != category { return false }
            if let time, !time.accepts(recipe.cookingTimeMinutes) { return false }
            if !tags.isSubset(of: Set(recipe.dietaryTags)) { return false }
            // Cheap text search before the allergy scan: while typing, most recipes are rejected
            // here and never reach `AllergyGuard` (same result, the checks are a pure conjunction).
            if !query.isEmpty, !Self.matchesSearch(recipe, query: query) { return false }
            if excludeAllergens, !AllergyGuard.isSafe(recipe, for: preferences) { return false }
            if excludeDisliked, AllergyGuard.containsDisliked(recipe, disliked: preferences.dislikedIngredients) {
                return false
            }
            return true
        }
    }

    /// Diacritic- and case-insensitive ("cig kofte" finds "Çiğ Köfte").
    static func matchesSearch(_ recipe: Recipe, query: String) -> Bool {
        if TextSearch.matches(recipe.title, query: query)
            || recipe.ingredients.contains(where: { TextSearch.matches($0.name, query: query) }) {
            return true
        }
        // In English also match the translated title and ingredient names ("lentil", "egg").
        guard ContentLocale.current == .en else { return false }
        return TextSearch.matches(recipe.displayTitle, query: query)
            || recipe.ingredients.contains { TextSearch.matches($0.localizedName, query: query) }
    }
}

// MARK: - Inventory merging

public enum InventoryMerger {
    /// Adds `newItem` to `items`, merging with an existing entry of the same product when it is safe.
    /// Never mutates the input and never invents quantities:
    /// - both quantities known → summed (units converted to the existing unit),
    /// - only one side known → that known quantity and its unit are kept,
    /// - both unknown → unknown.
    /// A merge is a restock, so `createdAt` (used for "how long has this been waiting") and
    /// `updatedAt` both become `date`. The existing id, name, category and source are kept.
    public static func adding(_ newItem: InventoryItem, to items: [InventoryItem], at date: Date) -> [InventoryItem] {
        guard let index = items.firstIndex(where: { canMerge($0, newItem) }) else {
            return items + [newItem]
        }
        let existing = items[index]
        let amount = mergedAmount(existing, newItem)
        let merged = InventoryItem(
            id: existing.id,
            normalizedName: existing.normalizedName,
            displayName: existing.displayName,
            quantity: amount.quantity,
            unit: amount.unit,
            category: existing.category,
            brand: existing.brand ?? newItem.brand,
            source: existing.source,
            createdAt: date,
            updatedAt: date
        )
        var result = items
        result[index] = merged
        return result
    }

    static func canMerge(_ lhs: InventoryItem, _ rhs: InventoryItem) -> Bool {
        guard lhs.normalizedName == rhs.normalizedName else { return false }
        if lhs.quantity == nil || rhs.quantity == nil { return true }
        guard let l = lhs.unit, let r = rhs.unit else { return lhs.unit == rhs.unit }
        return convert(1, from: r, to: l) != nil
    }

    static func mergedQuantity(_ existing: InventoryItem, _ new: InventoryItem) -> Double? {
        mergedAmount(existing, new).quantity
    }

    static func mergedAmount(_ existing: InventoryItem, _ new: InventoryItem) -> (quantity: Double?, unit: MeasureUnit?) {
        switch (existing.quantity, new.quantity) {
        case (nil, nil):
            return (nil, nil)
        case let (known?, nil):
            return (known, existing.unit)
        case let (nil, known?):
            return (known, new.unit)
        case let (a?, b?):
            guard let from = new.unit, let to = existing.unit else { return (cleaned(a + b), existing.unit) }
            guard let converted = convert(b, from: from, to: to) else { return (a, existing.unit) }
            return (cleaned(a + converted), to)
        }
    }

    /// Removes binary floating-point noise (0.7 + 0.3 = 0.9999999999999999 → 1).
    static func cleaned(_ value: Double) -> Double {
        (value * 1_000_000).rounded() / 1_000_000
    }

    /// Converts between metric siblings; nil when units are incompatible.
    static func convert(_ value: Double, from: MeasureUnit, to: MeasureUnit) -> Double? {
        if from == to { return value }
        switch (from, to) {
        case (.mililitre, .litre), (.gram, .kilogram): return value / 1000
        case (.litre, .mililitre), (.kilogram, .gram): return value * 1000
        default: return nil
        }
    }
}

// MARK: - Shopping list

public enum ShoppingListBuilder {
    /// Adds the match's missing ingredients, skipping anything already waiting (unchecked) on the list.
    public static func addingMissing(of match: RecipeMatch, to list: [ShoppingItem], at date: Date) -> [ShoppingItem] {
        match.missing.reduce(list) { current, ingredient in
            let name = TextNormalizer.normalizeIngredient(ingredient.name)
            guard !hasPending(name, in: current) else { return current }
            let entry = ShoppingItem(
                normalizedName: name,
                displayName: ingredient.displayName,
                quantity: ingredient.quantity,
                unit: ingredient.unit,
                source: match.recipe.isAiGenerated ? .aiRecipe : .recipe,
                recipeTitle: match.recipe.title,
                createdAt: date
            )
            return current + [entry]
        }
    }

    /// Parses free text ("2L süt") and appends it unless an identical unchecked item exists.
    public static func addingManual(_ text: String, to list: [ShoppingItem], at date: Date) -> [ShoppingItem] {
        guard let parsed = QuantityParser.parse(text), !hasPending(parsed.name, in: list) else { return list }
        let entry = ShoppingItem(
            normalizedName: parsed.name,
            displayName: TextNormalizer.capitalizedTurkish(parsed.name),
            quantity: parsed.quantity,
            unit: parsed.unit,
            source: .manual,
            createdAt: date
        )
        return list + [entry]
    }

    /// The pantry entry for a bought shopping item. Recipe measures ("2 yemek kaşığı",
    /// "1 su bardağı") say how much a dish needs, not what was bought: the product goes in without
    /// an amount (never invented), so it merges with the row already in the pantry.
    public static func inventoryItem(from shopping: ShoppingItem, at date: Date) -> InventoryItem {
        let keepsAmount = shopping.unit.map { MeasureUnit.pantryUnits.contains($0) } ?? true
        return InventoryItem(
            normalizedName: shopping.normalizedName,
            displayName: shopping.displayName,
            quantity: keepsAmount ? shopping.quantity : nil,
            unit: keepsAmount ? shopping.unit : nil,
            category: CategoryGuesser.guess(shopping.normalizedName),
            source: .shoppingList,
            createdAt: date,
            updatedAt: date
        )
    }

    static func hasPending(_ name: String, in list: [ShoppingItem]) -> Bool {
        list.contains { !$0.isChecked && $0.normalizedName == name }
    }
}
