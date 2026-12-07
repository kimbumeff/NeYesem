import Foundation
import Testing
@testable import NeYesemCore

private let legacyRecipeJSON = """
{"id":"r1","title":"Çorba","summary":"","category":"corba","cookingTimeMinutes":20,"difficulty":"easy",\
"servings":2,"ingredients":[{"name":"su"}],"steps":[{"instruction":"Kaynat."}]}
"""

private func recipeJSON(extra: String) -> String {
    """
    {"id":"r1","title":"Çorba","summary":"","category":"corba","cookingTimeMinutes":20,"difficulty":"easy",\
    "servings":2,"ingredients":[{"name":"su"}],"steps":[{"instruction":"Kaynat."}],\(extra)}
    """
}

private func decodeRecipe(_ json: String) throws -> Recipe {
    try JSONDecoder().decode(Recipe.self, from: Data(json.utf8))
}

@Suite("Recipe metadata")
struct RecipeMetadataTests {
    @Test("Recipes written before the metadata existed still decode with empty defaults")
    func legacyDecodes() throws {
        let recipe = try decodeRecipe(legacyRecipeJSON)
        #expect(recipe.nutrition == nil)
        #expect(recipe.occasions.isEmpty)
        #expect(recipe.region == nil)
    }

    @Test("Known metadata decodes; unknown occasions are dropped and duplicates removed")
    func decodesMetadata() throws {
        let json = recipeJSON(extra: """
        "nutrition":{"kcal":350,"protein":12.5,"carbs":40,"fat":9,"fiber":6},\
        "occasions":["hizli","yeni_bir_sey","misafir","hizli"],"region":"ic_anadolu"
        """)
        let recipe = try decodeRecipe(json)
        #expect(recipe.nutrition == Nutrition(kcal: 350, protein: 12.5, carbs: 40, fat: 9, fiber: 6))
        #expect(recipe.occasions == [.hizli, .misafir])
        #expect(recipe.region == .icAnadolu)
    }

    @Test("Unknown region becomes nil instead of failing the recipe")
    func unknownRegion() throws {
        let recipe = try decodeRecipe(recipeJSON(extra: #""region":"atlantis""#))
        #expect(recipe.region == nil)
    }

    @Test("Malformed metadata never fails the recipe")
    func malformedMetadata() throws {
        let recipe = try decodeRecipe(recipeJSON(extra: #""nutrition":"çok","occasions":"hizli","region":5"#))
        #expect(recipe.nutrition == nil)
        #expect(recipe.occasions.isEmpty)
        #expect(recipe.region == nil)
        #expect(recipe.title == "Çorba")
    }

    @Test("Nutrition tolerates decimal kcal and a missing fiber")
    func lenientNutrition() throws {
        let json = #"{"kcal":349.6,"protein":10,"carbs":20,"fat":5}"#
        let nutrition = try JSONDecoder().decode(Nutrition.self, from: Data(json.utf8))
        #expect(nutrition.kcal == 350)
        #expect(nutrition.fiber == 0)
    }

    @Test("Encoding without metadata writes no new keys")
    func legacyEncodingStable() throws {
        let recipe = try decodeRecipe(legacyRecipeJSON)
        let text = String(decoding: try JSONEncoder().encode(recipe), as: UTF8.self)
        #expect(!text.contains("nutrition"))
        #expect(!text.contains("occasions"))
        #expect(!text.contains("region"))
        #expect(text.contains("isAiGenerated"))
    }

    @Test("Metadata survives an encode/decode round trip")
    func roundTrip() throws {
        let recipe = Recipe(
            id: "x", title: "X", summary: "", category: .anaYemek, cookingTimeMinutes: 30,
            difficulty: .medium, servings: 4, ingredients: [RecipeIngredient(name: "kıyma")],
            steps: [RecipeStep(instruction: "Pişir.")],
            nutrition: Nutrition(kcal: 420, protein: 25, carbs: 10, fat: 30),
            occasions: [.misafir, .kis],
            region: .guneydogu
        )
        let decoded = try JSONDecoder().decode(Recipe.self, from: JSONEncoder().encode(recipe))
        #expect(decoded == recipe)
    }

    @Test("Every occasion and region has a Turkish name and an emoji")
    func displayNames() {
        #expect(RecipeOccasion.allCases.allSatisfy { !$0.displayName.isEmpty && !$0.emoji.isEmpty })
        #expect(CuisineRegion.allCases.allSatisfy { !$0.displayName.isEmpty && !$0.emoji.isEmpty })
        #expect(CuisineRegion.icAnadolu.rawValue == "ic_anadolu")
        #expect(CuisineRegion.icAnadolu.displayName == "İç Anadolu")
        #expect(RecipeOccasion.butce.displayName == "Bütçe Dostu")
    }

    @Test("Negative nutrition values are clamped to zero")
    func clampsNutrition() {
        let nutrition = Nutrition(kcal: -5, protein: -1, carbs: 2, fat: 3)
        #expect(nutrition.kcal == 0)
        #expect(nutrition.protein == 0)
    }
}
