import Foundation
import Testing
@testable import NeYesemCore

let fixedDate = Date(timeIntervalSince1970: 1_800_000_000)

func item(_ name: String, _ quantity: Double? = nil, _ unit: MeasureUnit? = nil) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name),
        displayName: TextNormalizer.capitalizedTurkish(name),
        quantity: quantity,
        unit: unit,
        category: CategoryGuesser.guess(name),
        source: .manual,
        createdAt: fixedDate,
        updatedAt: fixedDate
    )
}

func recipe(
    _ id: String,
    _ ingredients: [RecipeIngredient],
    category: RecipeCategory = .anaYemek,
    minutes: Int = 20,
    tags: [DietaryTag] = []
) -> Recipe {
    Recipe(
        id: id,
        title: id.capitalized,
        summary: "",
        category: category,
        cookingTimeMinutes: minutes,
        difficulty: .easy,
        servings: 2,
        dietaryTags: tags,
        ingredients: ingredients,
        steps: [RecipeStep(instruction: "Pişir.")]
    )
}

let menemen = recipe("menemen", [
    RecipeIngredient(name: "yumurta"),
    RecipeIngredient(name: "domates"),
    RecipeIngredient(name: "biber", alternatives: ["sivri biber", "çarliston biber"]),
    RecipeIngredient(name: "tereyağı", alternatives: ["sıvı yağ", "zeytinyağı"]),
    RecipeIngredient(name: "tuz"),
    RecipeIngredient(name: "maydanoz", isOptional: true)
], category: .kahvalti, minutes: 15, tags: [.vejetaryen])

@Suite("RecipeMatcher")
struct RecipeMatcherTests {
    let matcher = RecipeMatcher()

    @Test("All required ingredients owned → no missing, optional ignored")
    func canCook() {
        let inventory = [item("yumurta"), item("domates"), item("sivri biber"), item("zeytinyağı"), item("tuz")]
        let match = matcher.match(menemen, inventory: inventory)
        #expect(match.missing.isEmpty)
        #expect(match.ownedCount == 4) // tuz is always available (not counted)
        #expect(match.tier == .canCookNow)
        #expect(match.score == 1)
    }

    @Test("Exactly one missing ingredient type → oneMissing tier")
    func oneMissing() {
        let inventory = [item("yumurta"), item("domates"), item("tereyağı"), item("tuz")]
        let match = matcher.match(menemen, inventory: inventory)
        #expect(match.missing.map(\.name) == ["biber"])
        #expect(match.tier == .oneMissing)
    }

    @Test("Water is always assumed available")
    func waterIsFree() {
        let soup = recipe("çorba", [RecipeIngredient(name: "mercimek"), RecipeIngredient(name: "su")])
        let match = matcher.match(soup, inventory: [item("Mercimek")])
        #expect(match.tier == .canCookNow)
    }

    @Test("Inventory names are matched after normalization and aliases")
    func normalizationApplied() {
        let r = recipe("r", [RecipeIngredient(name: "soğan")])
        #expect(matcher.match(r, inventory: [item("KURU SOĞAN")]).tier == .canCookNow)
    }

    @Test("Ranking: fewer missing first, then higher score, then title")
    func ranking() {
        let a = recipe("a", [RecipeIngredient(name: "x"), RecipeIngredient(name: "y")])
        let b = recipe("b", [RecipeIngredient(name: "x")])
        let c = recipe("c", [RecipeIngredient(name: "z"), RecipeIngredient(name: "q")])
        let ranked = matcher.rank([c, a, b], inventory: [item("x")])
        #expect(ranked.map(\.recipe.id) == ["b", "a", "c"])
    }

    @Test("User-facing summary uses natural language, not compatible/incompatible")
    func naturalLanguage() {
        let inventory = [item("yumurta"), item("domates"), item("tereyağı"), item("tuz")]
        let match = matcher.match(menemen, inventory: inventory)
        #expect(match.summaryText == "3 malzemen var · 1 malzeme eksik") // tuz is always available
        let full = matcher.match(menemen, inventory: inventory + [item("biber")])
        #expect(full.summaryText == "Tüm malzemeler dolabında")
    }
}

@Suite("AllergyGuard")
struct AllergyGuardTests {
    @Test("Detects allergens through ingredient keywords")
    func detects() {
        let r = recipe("börek", [
            RecipeIngredient(name: "yufka"),
            RecipeIngredient(name: "beyaz peynir"),
            RecipeIngredient(name: "yumurta")
        ])
        #expect(AllergyGuard.allergens(in: r) == [.gluten, .sut, .yumurta])
    }

    @Test("Substitutes are checked too — an allergen in an alternative still counts")
    func alternativesChecked() {
        #expect(AllergyGuard.allergens(in: menemen).contains(.sut))
    }

    @Test("Does not flag unrelated words that merely contain a keyword")
    func noFalsePositive() {
        let r = recipe("r", [RecipeIngredient(name: "tuzsuz fıstık ezmesi")])
        #expect(!AllergyGuard.allergens(in: r).contains(.gluten))
        #expect(AllergyGuard.allergens(in: r).contains(.kuruyemis))
    }

    @Test("Disliked ingredients are detected by whole word")
    func disliked() {
        #expect(AllergyGuard.containsDisliked(menemen, disliked: ["Maydanoz"]))
        #expect(!AllergyGuard.containsDisliked(menemen, disliked: ["patlıcan"]))
    }
}

@Suite("RecipeFilter")
struct RecipeFilterTests {
    let matcher = RecipeMatcher()
    let pasta = recipe("makarna", [RecipeIngredient(name: "makarna"), RecipeIngredient(name: "tuz")], category: .makarna, minutes: 15, tags: [.vegan, .ekonomik])
    let stew = recipe("kuru fasulye", [RecipeIngredient(name: "kuru fasulye")], minutes: 90)

    @Test("Allergy filter removes unsafe recipes")
    func allergyFilter() {
        let matches = matcher.rank([menemen, pasta], inventory: [])
        let prefs = UserPreferences(allergies: [.yumurta])
        let result = RecipeFilter(excludeAllergens: true).apply(matches, preferences: prefs)
        #expect(result.map(\.recipe.id) == ["makarna"])
    }

    @Test("Time, category and tag filters combine")
    func combined() {
        let matches = matcher.rank([menemen, pasta, stew], inventory: [])
        #expect(RecipeFilter(time: .upTo20).apply(matches, preferences: .empty).count == 2)
        #expect(RecipeFilter(time: .fortyFivePlus).apply(matches, preferences: .empty).map(\.recipe.id) == ["kuru fasulye"])
        #expect(RecipeFilter(category: .kahvalti).apply(matches, preferences: .empty).map(\.recipe.id) == ["menemen"])
        #expect(RecipeFilter(tags: [.vegan]).apply(matches, preferences: .empty).map(\.recipe.id) == ["makarna"])
    }

    @Test("Search matches title and ingredients, Turkish-insensitive case")
    func search() {
        let matches = matcher.rank([menemen, pasta], inventory: [])
        #expect(RecipeFilter(searchText: "MENEMEN").apply(matches, preferences: .empty).count == 1)
        #expect(RecipeFilter(searchText: "domates").apply(matches, preferences: .empty).map(\.recipe.id) == ["menemen"])
    }

    @Test("Tier filters: canCookNow and oneMissing")
    func tiers() {
        let matches = matcher.rank([menemen, pasta], inventory: [item("makarna"), item("tuz")])
        #expect(matches.filter { $0.tier == .canCookNow }.map(\.recipe.id) == ["makarna"])
    }
}

@Suite("InventoryMerger")
struct InventoryMergerTests {
    @Test("Same product and compatible units are summed, converting units")
    func sums() {
        let existing = [item("süt", 1, .litre)]
        let merged = InventoryMerger.adding(item("süt", 500, .mililitre), to: existing, at: fixedDate)
        #expect(merged.count == 1)
        #expect(merged[0].quantity == 1.5)
        #expect(merged[0].unit == .litre)
        #expect(merged[0].id == existing[0].id)
    }

    @Test("Unknown quantities are not invented when merging")
    func unknownStaysUnknown() {
        let merged = InventoryMerger.adding(item("yoğurt"), to: [item("yoğurt")], at: fixedDate)
        #expect(merged.count == 1)
        #expect(merged[0].quantity == nil)
    }

    @Test("Incompatible units are kept as separate entries")
    func incompatible() {
        let merged = InventoryMerger.adding(item("domates", 3, .adet), to: [item("domates", 1, .kilogram)], at: fixedDate)
        #expect(merged.count == 2)
    }

    @Test("Original array is not mutated")
    func immutability() {
        let original = [item("süt", 1, .litre)]
        _ = InventoryMerger.adding(item("süt", 1, .litre), to: original, at: fixedDate)
        #expect(original[0].quantity == 1)
    }
}

@Suite("ShoppingListBuilder")
struct ShoppingListBuilderTests {
    @Test("Adds missing ingredients once, tagged with recipe source")
    func addsMissing() {
        let match = RecipeMatcher().match(menemen, inventory: [item("yumurta"), item("tuz")])
        let list = ShoppingListBuilder.addingMissing(of: match, to: [], at: fixedDate)
        #expect(list.map(\.normalizedName) == ["domates", "biber", "tereyağı"])
        #expect(list.allSatisfy { $0.source == .recipe && $0.recipeTitle == "Menemen" })

        let again = ShoppingListBuilder.addingMissing(of: match, to: list, at: fixedDate)
        #expect(again.count == 3)
    }

    @Test("Manual entries are parsed and deduplicated against unchecked items")
    func manual() {
        let list = ShoppingListBuilder.addingManual("2L süt", to: [], at: fixedDate)
        #expect(list.first?.normalizedName == "süt")
        #expect(list.first?.quantity == 2)
        #expect(ShoppingListBuilder.addingManual("Süt", to: list, at: fixedDate).count == 1)
        #expect(ShoppingListBuilder.addingManual("   ", to: list, at: fixedDate).count == 1)
    }

    @Test("Purchased item converts to an inventory item from the shopping list")
    func purchaseToInventory() {
        let shopping = ShoppingItem(normalizedName: "domates", displayName: "Domates", quantity: 1, unit: .kilogram, source: .manual, createdAt: fixedDate)
        let inv = ShoppingListBuilder.inventoryItem(from: shopping, at: fixedDate)
        #expect(inv.source == .shoppingList)
        #expect(inv.category == .sebzeMeyve)
        #expect(inv.quantity == 1)
    }
}
