import Foundation
import Testing
@testable import NeYesemCore

private let tasteNow = Date(timeIntervalSince1970: 1_800_000_000)
private let gregorian = Calendar(identifier: .gregorian)

private func tasteRecipe(
    _ id: String,
    category: RecipeCategory,
    region: CuisineRegion? = nil,
    _ names: [String]
) -> Recipe {
    Recipe(
        id: id, title: id.capitalized, summary: "", category: category, cookingTimeMinutes: 30,
        difficulty: .easy, servings: 2, ingredients: names.map { RecipeIngredient(name: $0) },
        steps: [RecipeStep(instruction: "Pişir.")], region: region
    )
}

private let mercimek = tasteRecipe("mercimek", category: .corba, region: .guneydogu,
                                   ["kırmızı mercimek", "soğan", "havuç", "tuz"])
private let ezogelin = tasteRecipe("ezogelin", category: .corba, region: .guneydogu,
                                   ["kırmızı mercimek", "bulgur", "nane", "tuz"])
private let karniyarik = tasteRecipe("karniyarik", category: .anaYemek, region: .genel,
                                     ["patlıcan", "kıyma", "domates", "sivri biber"])
private let allTasteRecipes = [mercimek, ezogelin, karniyarik]

private func cooked(_ recipe: Recipe, daysAgo: Int) -> CookLogEntry {
    CookLogEntry(recipe: recipe, cookedAt: tasteNow.addingTimeInterval(Double(-daysAgo) * 86_400))
}

@Suite("TasteProfile")
struct TasteProfileTests {
    @Test("No signals give an empty profile and an empty summary")
    func empty() {
        let profile = TasteProfileBuilder.build(
            cookLog: [], favoriteRecipeIds: [], recipes: allTasteRecipes, now: tasteNow, calendar: gregorian
        )
        #expect(profile == .empty)
        #expect(profile.isEmpty)
        #expect(profile.promptSummary.isEmpty)
    }

    @Test("Repeated cooks and favorites rank ingredients, categories and regions")
    func ranking() {
        let profile = TasteProfileBuilder.build(
            cookLog: [cooked(mercimek, daysAgo: 2), cooked(ezogelin, daysAgo: 5), cooked(karniyarik, daysAgo: 3)],
            favoriteRecipeIds: ["mercimek"],
            recipes: allTasteRecipes,
            now: tasteNow,
            calendar: gregorian
        )
        // mercimek: 2 + 3 (favorite), ezogelin: 2 → kırmızı mercimek 7, havuç 5, bulgur/nane 2 (below minimum).
        #expect(profile.likedIngredients == ["kırmızı mercimek", "havuç"])
        #expect(profile.likedCategories == [.corba])
        #expect(profile.likedRegions == [.guneydogu])
        #expect(profile.signalCount == 4)
        #expect(profile.promptSummary.contains("kırmızı mercimek"))
        #expect(profile.promptSummary.contains("Çorba"))
        #expect(profile.promptSummary.contains("Güneydoğu"))
    }

    @Test("Staples and disliked ingredients are never liked")
    func excludesNeutralAndDisliked() {
        let profile = TasteProfileBuilder.build(
            cookLog: [cooked(mercimek, daysAgo: 1), cooked(mercimek, daysAgo: 2)],
            favoriteRecipeIds: [],
            recipes: allTasteRecipes,
            disliked: ["Havuç"],
            now: tasteNow,
            calendar: gregorian
        )
        #expect(profile.likedIngredients == ["kırmızı mercimek"])
        #expect(!profile.likedIngredients.contains("tuz"))
        #expect(!profile.likedIngredients.contains("soğan"))
    }

    @Test("Old cooks weigh less than recent ones")
    func recencyWeight() {
        let old = TasteProfileBuilder.build(
            cookLog: [cooked(karniyarik, daysAgo: 200), cooked(karniyarik, daysAgo: 100)],
            favoriteRecipeIds: [], recipes: allTasteRecipes, now: tasteNow, calendar: gregorian
        )
        #expect(old.likedIngredients.isEmpty)
        let recent = TasteProfileBuilder.build(
            cookLog: [cooked(karniyarik, daysAgo: 2), cooked(karniyarik, daysAgo: 10)],
            favoriteRecipeIds: [], recipes: allTasteRecipes, now: tasteNow, calendar: gregorian
        )
        #expect(recent.likedIngredients.contains("patlıcan"))
        // "Türkiye Geneli" says nothing about taste.
        #expect(recent.likedRegions.isEmpty)
    }

    @Test("Unknown recipe ids are ignored")
    func unknownIds() {
        let profile = TasteProfileBuilder.build(
            cookLog: [CookLogEntry(recipeId: "gone", title: "Gone", cookedAt: tasteNow, servings: 2)],
            favoriteRecipeIds: ["missing"], recipes: allTasteRecipes, now: tasteNow, calendar: gregorian
        )
        #expect(profile == .empty)
    }
}
