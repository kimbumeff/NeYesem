import Foundation
import Testing
@testable import NeYesemCore

// Extra coverage for RecipeEngine.swift: match summaries and tiers, ranking tie-breaks,
// inventory merging, the shopping-list builder, time buckets and the recipe filter.

private enum EngineFixtures {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static func recipe(
        _ id: String,
        title: String,
        _ ingredients: [RecipeIngredient],
        category: RecipeCategory = .anaYemek,
        minutes: Int = 20,
        tags: [DietaryTag] = [],
        isAi: Bool = false
    ) -> Recipe {
        Recipe(
            id: id,
            title: title,
            summary: "Test tarifi",
            category: category,
            cookingTimeMinutes: minutes,
            difficulty: .easy,
            servings: 2,
            dietaryTags: tags,
            ingredients: ingredients,
            steps: [RecipeStep(instruction: "Pişir.")],
            isAiGenerated: isAi
        )
    }

    static func names(_ names: String...) -> [RecipeIngredient] {
        names.map { RecipeIngredient(name: $0) }
    }

    static func item(_ name: String, _ quantity: Double? = nil, _ unit: MeasureUnit? = nil, brand: String? = nil) -> InventoryItem {
        InventoryItem(
            normalizedName: name,
            displayName: TextNormalizer.capitalizedTurkish(name),
            quantity: quantity,
            unit: unit,
            category: CategoryGuesser.guess(name),
            brand: brand,
            source: .manual,
            createdAt: now,
            updatedAt: now
        )
    }

    static func pantry(_ names: String...) -> [InventoryItem] {
        names.map { item($0) }
    }
}

@Suite("RecipeMatcher – extra cases")
struct RecipeMatcherExtraTests {
    private let matcher = RecipeMatcher()

    @Test("Water, salt and optional ingredients never count")
    func freeAndOptional() {
        let ingredients = [RecipeIngredient(name: "domates"), RecipeIngredient(name: "yumurta"),
                           RecipeIngredient(name: "tuz"), RecipeIngredient(name: "su"),
                           RecipeIngredient(name: "maydanoz", isOptional: true)]
        let match = matcher.match(EngineFixtures.recipe("m", title: "Menemen", ingredients),
                                  inventory: EngineFixtures.pantry("domates"))
        #expect(match.owned.map(\.name) == ["domates"])
        #expect(match.missing.map(\.name) == ["yumurta"])
        #expect(match.score == 0.5)
        #expect(match.tier == .oneMissing)
        #expect(match.summaryText == "1 malzemen var · 1 malzeme eksik")
        #expect(match.isOwned(RecipeIngredient(name: "domates")))
        #expect(!match.isOwned(RecipeIngredient(name: "yumurta")))
    }

    @Test("A recipe of free ingredients is always cookable")
    func onlyFreeIngredients() {
        let match = matcher.match(EngineFixtures.recipe("s", title: "Tuzlu su", EngineFixtures.names("su", "tuz")),
                                  inventory: [])
        #expect(match.score == 1)
        #expect(match.tier == .canCookNow)
        #expect(match.summaryText == "Tüm malzemeler dolabında")
    }

    @Test("Nothing owned")
    func nothingOwned() {
        let match = matcher.match(EngineFixtures.recipe("o", title: "Omlet", EngineFixtures.names("yumurta", "süt")),
                                  inventory: [])
        #expect(match.score == 0)
        #expect(match.tier == .moreMissing)
        #expect(match.summaryText == "2 malzeme eksik")
    }

    @Test("Alternatives, pantry aliases and generic varieties satisfy ingredients")
    func flexibleOwnership() {
        let ingredients = [RecipeIngredient(name: "tereyağı", alternatives: ["zeytinyağı"]),
                           RecipeIngredient(name: "süt"),
                           RecipeIngredient(name: "kırmızı mercimek")]
        let inventory = EngineFixtures.pantry("zeytinyağı", "tam yağlı süt", "mercimek")
        let match = matcher.match(EngineFixtures.recipe("c", title: "Çorba", ingredients), inventory: inventory)
        #expect(match.missing.isEmpty)
        #expect(match.tier == .canCookNow)
    }

    @Test("Custom always-available set replaces water and salt")
    func customAlwaysAvailable() {
        let custom = RecipeMatcher(alwaysAvailable: ["karabiber"])
        #expect(custom.alwaysAvailable == ["karabiber"])
        let match = custom.match(EngineFixtures.recipe("k", title: "Kıtır", EngineFixtures.names("tuz", "karabiber")),
                                 inventory: [])
        #expect(match.missing.map(\.name) == ["tuz"])
    }

    @Test("Ranking: fewer missing, then higher score, then Turkish title order")
    func rankingTieBreaks() {
        let recipes = [
            EngineFixtures.recipe("kek", title: "Kek", EngineFixtures.names("un", "süt", "yumurta")),
            EngineFixtures.recipe("omlet", title: "Omlet", EngineFixtures.names("yumurta", "süt")),
            EngineFixtures.recipe("menemen", title: "Menemen", EngineFixtures.names("yumurta", "domates")),
            EngineFixtures.recipe("bulgur", title: "Bulgur pilavı", EngineFixtures.names("bulgur", "domates", "soğan")),
            EngineFixtures.recipe("cilbir", title: "Çılbır", EngineFixtures.names("yumurta"))
        ]
        let ranked = matcher.rank(recipes, inventory: EngineFixtures.pantry("yumurta", "domates"))
        #expect(ranked.map(\.id) == ["cilbir", "menemen", "omlet", "bulgur", "kek"])
    }

    @Test("Same number missing: the higher share owned wins over the title")
    func rankingScoreBeforeTitle() {
        let recipes = [
            EngineFixtures.recipe("a", title: "Ayran aşı", EngineFixtures.names("pirinç", "yumurta")),
            EngineFixtures.recipe("z", title: "Zeytinli kahvaltı", EngineFixtures.names("pirinç", "yumurta", "domates"))
        ]
        let ranked = matcher.rank(recipes, inventory: EngineFixtures.pantry("yumurta", "domates"))
        #expect(ranked.map(\.id) == ["z", "a"])
    }
}

@Suite("InventoryMerger – extra cases")
struct InventoryMergerExtraTests {
    private let later = EngineFixtures.now.addingTimeInterval(3_600)

    @Test("A new product is appended")
    func appends() {
        let result = InventoryMerger.adding(EngineFixtures.item("süt", 1, .litre), to: [], at: later)
        #expect(result.count == 1)
    }

    @Test("Litres and millilitres are summed in the existing unit; identity is kept")
    func mergesMetricSiblings() {
        let existing = EngineFixtures.item("süt", 1, .litre)
        let result = InventoryMerger.adding(EngineFixtures.item("süt", 500, .mililitre), to: [existing], at: later)
        #expect(result.count == 1)
        #expect(result[0].id == existing.id)
        #expect(result[0].quantity == 1.5)
        #expect(result[0].unit == .litre)
        #expect(result[0].createdAt == later)
        #expect(result[0].updatedAt == later)
    }

    @Test("Floating-point noise is cleaned")
    func cleansNoise() {
        let result = InventoryMerger.adding(EngineFixtures.item("süt", 0.3, .litre),
                                            to: [EngineFixtures.item("süt", 0.7, .litre)], at: later)
        #expect(result[0].quantity == 1)
    }

    @Test("Incompatible units stay separate rows")
    func incompatibleUnits() {
        let result = InventoryMerger.adding(EngineFixtures.item("süt", 2, .adet),
                                            to: [EngineFixtures.item("süt", 1, .litre)], at: later)
        #expect(result.count == 2)
    }

    @Test("An unknown amount takes the known one; the brand is filled in")
    func unknownSide() {
        let existing = EngineFixtures.item("yumurta")
        let result = InventoryMerger.adding(EngineFixtures.item("yumurta", 3, .adet, brand: "Köy"),
                                            to: [existing], at: later)
        #expect(result.count == 1)
        #expect(result[0].quantity == 3)
        #expect(result[0].unit == .adet)
        #expect(result[0].brand == "Köy")
    }

    @Test("The input array is not changed")
    func immutable() {
        let original = [EngineFixtures.item("süt", 1, .litre)]
        _ = InventoryMerger.adding(EngineFixtures.item("süt", 1, .litre), to: original, at: later)
        #expect(original[0].quantity == 1)
    }

    @Test("convert only links metric siblings")
    func convert() {
        #expect(InventoryMerger.convert(2, from: .kilogram, to: .gram) == 2000)
        #expect(InventoryMerger.convert(250, from: .mililitre, to: .litre) == 0.25)
        #expect(InventoryMerger.convert(1, from: .adet, to: .adet) == 1)
        #expect(InventoryMerger.convert(1, from: .gram, to: .litre) == nil)
    }
}

@Suite("ShoppingListBuilder – extra cases")
struct ShoppingListBuilderExtraTests {
    private let now = EngineFixtures.now

    private func match(isAi: Bool = false) -> RecipeMatch {
        RecipeMatcher().match(
            EngineFixtures.recipe("o", title: "Omlet", EngineFixtures.names("yumurta", "süt"), isAi: isAi),
            inventory: []
        )
    }

    @Test("Missing ingredients are added once, with the recipe as the source")
    func addsMissingSkippingPending() {
        let pending = ShoppingItem(normalizedName: "süt", displayName: "Süt", source: .manual, createdAt: now)
        let list = ShoppingListBuilder.addingMissing(of: match(), to: [pending], at: now)
        #expect(list.map(\.normalizedName) == ["süt", "yumurta"])
        #expect(list[1].displayName == "Yumurta")
        #expect(list[1].source == .recipe)
        #expect(list[1].recipeTitle == "Omlet")
    }

    @Test("Checked items do not block re-adding; AI recipes are marked")
    func checkedItemsDoNotBlock() {
        let bought = ShoppingItem(normalizedName: "süt", displayName: "Süt", isChecked: true,
                                  source: .manual, createdAt: now)
        let list = ShoppingListBuilder.addingMissing(of: match(isAi: true), to: [bought], at: now)
        #expect(list.count == 3)
        #expect(list.dropFirst().allSatisfy { $0.source == .aiRecipe })
    }

    @Test("Manual text is parsed and de-duplicated")
    func manual() {
        let list = ShoppingListBuilder.addingManual("2L süt", to: [], at: now)
        #expect(list.count == 1)
        #expect(list[0].normalizedName == "süt")
        #expect(list[0].displayName == "Süt")
        #expect(list[0].quantity == 2)
        #expect(list[0].unit == .litre)
        #expect(list[0].source == .manual)
        #expect(ShoppingListBuilder.addingManual("süt", to: list, at: now).count == 1)
        #expect(ShoppingListBuilder.addingManual("   ", to: list, at: now).count == 1)
        #expect(ShoppingListBuilder.addingManual("ıspanak", to: [], at: now).first?.displayName == "Ispanak")
    }

    @Test("A bought item becomes a pantry item with a guessed category")
    func toInventory() {
        let shopping = ShoppingItem(normalizedName: "süt", displayName: "Süt", quantity: 2, unit: .litre,
                                    isChecked: true, source: .manual, createdAt: now)
        let item = ShoppingListBuilder.inventoryItem(from: shopping, at: now)
        #expect(item.normalizedName == "süt")
        #expect(item.quantity == 2)
        #expect(item.unit == .litre)
        #expect(item.category == .sutUrunleri)
        #expect(item.source == .shoppingList)
    }

    @Test("A recipe measure is not carried into the pantry, so the item merges with the existing row")
    func recipeMeasureDropped() {
        let shopping = ShoppingItem(normalizedName: "tereyağı", displayName: "Tereyağı", quantity: 2, unit: .yemekKasigi,
                                    isChecked: true, source: .recipe, createdAt: now)
        let item = ShoppingListBuilder.inventoryItem(from: shopping, at: now)
        #expect(item.quantity == nil)
        #expect(item.unit == nil)

        let butter = InventoryItem(normalizedName: "tereyağı", displayName: "Tereyağı", quantity: 250, unit: .gram,
                                   category: .sutUrunleri, source: .manual, createdAt: now, updatedAt: now)
        let pantry = InventoryMerger.adding(item, to: [butter], at: now)
        #expect(pantry.count == 1)
        #expect(pantry[0].quantity == 250)
        #expect(pantry[0].unit == .gram)
    }

    @Test("A pantry unit (or none) keeps its amount")
    func pantryUnitKept() {
        let eggs = ShoppingItem(normalizedName: "yumurta", displayName: "Yumurta", quantity: 10, unit: .adet,
                                isChecked: true, source: .manual, createdAt: now)
        #expect(ShoppingListBuilder.inventoryItem(from: eggs, at: now).quantity == 10)
        let bread = ShoppingItem(normalizedName: "ekmek", displayName: "Ekmek", quantity: 1, unit: nil,
                                 isChecked: true, source: .manual, createdAt: now)
        #expect(ShoppingListBuilder.inventoryItem(from: bread, at: now).quantity == 1)
    }
}

@Suite("TimeFilter and RecipeFilter – extra cases")
struct RecipeFilterExtraTests {
    @Test("Bucket edges")
    func bucketEdges() {
        #expect(TimeFilter.upTo10.accepts(10))
        #expect(!TimeFilter.upTo10.accepts(11))
        #expect(TimeFilter.upTo30.accepts(30))
        #expect(!TimeFilter.fortyFivePlus.accepts(30))
        #expect(TimeFilter.fortyFivePlus.accepts(31))
        #expect(TimeFilter.fortyFivePlus.displayName == "30+ dk")
    }

    @Test("Every duration fits at least one bucket")
    func contiguous() {
        for minutes in 0...240 {
            #expect(TimeFilter.allCases.contains { $0.accepts(minutes) }, "\(minutes) dk fits no filter")
        }
    }

    private func matches() -> [RecipeMatch] {
        let recipes = [
            EngineFixtures.recipe("salata", title: "Çoban salata", EngineFixtures.names("domates", "salatalık"),
                                  category: .salata, minutes: 10, tags: [.vegan, .saglikli]),
            EngineFixtures.recipe("kek", title: "Kek", EngineFixtures.names("un", "süt", "yumurta"),
                                  category: .tatli, minutes: 45, tags: [.vejetaryen]),
            EngineFixtures.recipe("piyaz", title: "Piyaz", EngineFixtures.names("kuru fasulye", "kuru soğan"),
                                  category: .salata, minutes: 25, tags: [.vegan])
        ]
        return RecipeMatcher().rank(recipes, inventory: [])
    }

    private func ids(_ filter: RecipeFilter, _ preferences: UserPreferences = UserPreferences()) -> Set<String> {
        Set(filter.apply(matches(), preferences: preferences).map(\.id))
    }

    @Test("Category, time and tag filters combine")
    func combined() {
        #expect(ids(RecipeFilter(category: .salata)) == ["salata", "piyaz"])
        #expect(ids(RecipeFilter(category: .salata, time: .upTo20)) == ["salata"])
        #expect(ids(RecipeFilter(tags: [.vegan, .saglikli])) == ["salata"])
        #expect(ids(RecipeFilter(time: .fortyFivePlus)) == ["kek"])
    }

    @Test("Allergies hide recipes unless the filter is turned off")
    func allergies() {
        let preferences = UserPreferences(allergies: [.sut])
        #expect(ids(RecipeFilter(), preferences) == ["salata", "piyaz"])
        #expect(ids(RecipeFilter(excludeAllergens: false), preferences) == ["salata", "piyaz", "kek"])
    }

    @Test("Disliked ingredients only hide recipes when asked")
    func disliked() {
        let preferences = UserPreferences(dislikedIngredients: ["Soğan"])
        #expect(ids(RecipeFilter(), preferences).contains("piyaz"))
        #expect(!ids(RecipeFilter(excludeDisliked: true), preferences).contains("piyaz"))
    }

    @Test("Search folds Turkish letters and also looks at ingredients")
    func search() {
        #expect(ids(RecipeFilter(searchText: "coban")) == ["salata"])
        #expect(ids(RecipeFilter(searchText: "FASULYE")) == ["piyaz"])
        #expect(ids(RecipeFilter(searchText: "zzqq")).isEmpty)
    }
}
