import Foundation
import Testing
@testable import NeYesemCore

private let searchDate = Date(timeIntervalSince1970: 1_800_000_000)

private func dish(
    _ id: String,
    _ category: RecipeCategory,
    minutes: Int,
    difficulty: Difficulty = .easy,
    tags: [DietaryTag] = [],
    occasions: [RecipeOccasion] = [],
    region: CuisineRegion? = nil,
    _ ingredients: [RecipeIngredient]
) -> Recipe {
    Recipe(
        id: id, title: id, summary: "", category: category, cookingTimeMinutes: minutes,
        difficulty: difficulty, servings: 2, dietaryTags: tags, ingredients: ingredients,
        steps: [RecipeStep(instruction: "Pişir.")], occasions: occasions, region: region
    )
}

private func shelf(_ name: String) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name), displayName: name, quantity: nil, unit: nil,
        category: CategoryGuesser.guess(name), source: .manual, createdAt: searchDate, updatedAt: searchDate
    )
}

private let lentilSoup = dish("mercimek", .corba, minutes: 30, tags: [.vegan], occasions: [.kis, .butce],
                              region: .icAnadolu, [
    RecipeIngredient(name: "kırmızı mercimek"),
    RecipeIngredient(name: "soğan"),
    RecipeIngredient(name: "tereyağı", alternatives: ["sıvı yağ"]),
    RecipeIngredient(name: "tuz")
])

private let scrambledEggs = dish("menemen", .kahvalti, minutes: 15, tags: [.vejetaryen], occasions: [.hizli],
                                 region: .genel, [
    RecipeIngredient(name: "yumurta"),
    RecipeIngredient(name: "domates"),
    RecipeIngredient(name: "biber"),
    RecipeIngredient(name: "maydanoz", isOptional: true)
])

private let stuffedAubergine = dish("karniyarik", .anaYemek, minutes: 60, difficulty: .medium,
                                    occasions: [.misafir, .yaz], [
    RecipeIngredient(name: "patlıcan"),
    RecipeIngredient(name: "kıyma"),
    RecipeIngredient(name: "domates")
])

private let allDishes = [lentilSoup, scrambledEggs, stuffedAubergine]

private func ids(_ filter: RecipeSearchFilter, pantry: [InventoryItem] = []) -> Set<String> {
    Set(filter.apply(to: allDishes, pantry: pantry).map(\.recipe.id))
}

@Suite("RecipeSearchFilter")
struct RecipeSearchFilterTests {
    @Test("An empty filter keeps everything")
    func emptyFilter() {
        #expect(RecipeSearchFilter.empty.isEmpty)
        #expect(RecipeSearchFilter().activeCount == 0)
        #expect(ids(RecipeSearchFilter()) == ["mercimek", "menemen", "karniyarik"])
    }

    @Test("Time, category, difficulty and tags")
    func basicConstraints() {
        #expect(ids(RecipeSearchFilter(maxMinutes: 30)) == ["mercimek", "menemen"])
        #expect(ids(RecipeSearchFilter(categories: [.corba, .kahvalti])) == ["mercimek", "menemen"])
        #expect(ids(RecipeSearchFilter(difficulties: [.medium])) == ["karniyarik"])
        #expect(ids(RecipeSearchFilter(dietaryTags: [.vejetaryen])) == ["menemen"])
    }

    @Test("Occasions match any; regions match any and skip recipes without a region")
    func occasionsAndRegions() {
        #expect(ids(RecipeSearchFilter(occasions: [.hizli, .misafir])) == ["menemen", "karniyarik"])
        #expect(ids(RecipeSearchFilter(regions: [.icAnadolu])) == ["mercimek"])
        #expect(ids(RecipeSearchFilter(regions: [.icAnadolu, .genel])) == ["mercimek", "menemen"])
    }

    @Test("Included ingredients must all be used; varieties count")
    func includeIngredients() {
        #expect(ids(RecipeSearchFilter(includeIngredients: ["Kıyma"])) == ["karniyarik"])
        #expect(ids(RecipeSearchFilter(includeIngredients: ["mercimek"])) == ["mercimek"])
        #expect(ids(RecipeSearchFilter(includeIngredients: ["domates", "yumurta"])) == ["menemen"])
    }

    @Test("Excluded ingredients drop recipes that cannot do without them")
    func excludeIngredients() {
        #expect(ids(RecipeSearchFilter(excludeIngredients: ["kıyma"])) == ["mercimek", "menemen"])
        #expect(ids(RecipeSearchFilter(excludeIngredients: ["domates"])) == ["mercimek"])
        // Optional ingredients and ingredients with an alternative do not exclude.
        #expect(ids(RecipeSearchFilter(excludeIngredients: ["maydanoz"])).count == 3)
        #expect(ids(RecipeSearchFilter(excludeIngredients: ["tereyağı"])).contains("mercimek"))
    }

    @Test("Only cookable keeps recipes the pantry covers")
    func onlyCookable() {
        let pantry = [shelf("yumurta"), shelf("domates"), shelf("sivri biber")]
        #expect(ids(RecipeSearchFilter(onlyCookable: true), pantry: pantry) == ["menemen"])
        #expect(ids(RecipeSearchFilter(onlyCookable: true)).isEmpty)
    }

    @Test("Results are ranked like RecipeMatcher")
    func ranking() {
        let pantry = [shelf("yumurta"), shelf("domates"), shelf("sivri biber")]
        let matches = RecipeSearchFilter().apply(to: allDishes, pantry: pantry)
        #expect(matches.first?.recipe.id == "menemen")
    }

    @Test("Ingredient names are canonicalized and active constraints counted")
    func canonicalization() {
        let filter = RecipeSearchFilter(maxMinutes: 20, excludeIngredients: ["Kuru Soğan", " "])
        #expect(filter.excludeIngredients == ["soğan"])
        #expect(filter.activeCount == 2)
        #expect(!filter.isEmpty)
    }
}
