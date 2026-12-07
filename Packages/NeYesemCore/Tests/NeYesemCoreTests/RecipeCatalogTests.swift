import Foundation
import Testing
@testable import NeYesemCore

/// Validates the bundled dataset so a bad JSON edit can never ship an empty recipe screen again.
@Suite("RecipeCatalog dataset")
struct RecipeCatalogTests {
    let recipes: [Recipe]

    init() throws {
        recipes = try RecipeCatalog.loadBundled()
    }

    @Test("Catalog decodes and has a useful number of recipes")
    func decodes() {
        #expect(recipes.count >= 20)
    }

    @Test("Recipe ids are unique")
    func uniqueIds() {
        #expect(Set(recipes.map(\.id)).count == recipes.count)
    }

    @Test("Every recipe has steps, time and servings")
    func completeness() {
        for recipe in recipes {
            #expect(!recipe.steps.isEmpty, "\(recipe.id) has no steps")
            #expect(recipe.cookingTimeMinutes > 0, "\(recipe.id) has no time")
            #expect(recipe.servings > 0, "\(recipe.id) has no servings")
            #expect(!recipe.ingredients.isEmpty, "\(recipe.id) has no ingredients")
        }
    }

    @Test("Ingredient names are already canonical (normalized + aliased)")
    func canonicalNames() {
        for recipe in recipes {
            for name in recipe.ingredients.flatMap(\.acceptedNames) {
                #expect(name == TextNormalizer.normalizeIngredient(name), "\(recipe.id): '\(name)' is not canonical")
            }
        }
    }

    @Test("Every ingredient gets a real pantry category")
    func categorized() {
        for recipe in recipes {
            for ingredient in recipe.ingredients where ingredient.name != "su" {
                #expect(CategoryGuesser.guess(ingredient.name) != .diger, "\(recipe.id): '\(ingredient.name)' uncategorized")
            }
        }
    }

    @Test("Vegan recipes contain no dairy, egg, meat or fish")
    func veganConsistent() {
        for recipe in recipes where recipe.dietaryTags.contains(.vegan) {
            let allergens = AllergyGuard.allergens(in: recipe)
            #expect(allergens.isDisjoint(with: [.sut, .yumurta, .balik, .kabuklu]), "\(recipe.id) tagged vegan")
            #expect(!containsMeat(recipe), "\(recipe.id) tagged vegan but has meat")
            #expect(recipe.dietaryTags.contains(.vejetaryen), "\(recipe.id) vegan must also be vejetaryen")
        }
    }

    @Test("Vegetarian recipes contain no meat or fish")
    func vegetarianConsistent() {
        for recipe in recipes where recipe.dietaryTags.contains(.vejetaryen) {
            #expect(!containsMeat(recipe), "\(recipe.id) tagged vejetaryen but has meat")
            #expect(AllergyGuard.allergens(in: recipe).isDisjoint(with: [.balik, .kabuklu]))
        }
    }

    @Test("Steps never claim AI authorship for curated recipes")
    func curated() {
        #expect(recipes.allSatisfy { !$0.isAiGenerated })
    }

    private func containsMeat(_ recipe: Recipe) -> Bool {
        recipe.ingredients.flatMap(\.acceptedNames).contains {
            let category = CategoryGuesser.guess($0)
            return category == .etTavuk || category == .balikDeniz
        }
    }
}
