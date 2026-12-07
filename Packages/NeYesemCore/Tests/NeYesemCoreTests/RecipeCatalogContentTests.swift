import Foundation
import Testing
@testable import NeYesemCore

/// Guards the depth of the bundled catalog: cooking mode shows one step per screen,
/// so every recipe needs enough real, followable steps.
@Suite("RecipeCatalog content depth")
struct RecipeCatalogContentTests {
    let recipes: [Recipe]

    init() throws {
        recipes = try RecipeCatalog.loadBundled()
    }

    @Test("Catalog loads with a rich number of recipes")
    func catalogSize() {
        #expect(recipes.count >= 90)
    }

    @Test("Recipe ids and titles are unique")
    func uniqueness() {
        #expect(Set(recipes.map(\.id)).count == recipes.count)
        #expect(Set(recipes.map(\.title)).count == recipes.count)
    }

    @Test("Every recipe has at least five non-empty steps")
    func stepDepth() {
        for recipe in recipes {
            #expect(recipe.steps.count >= 5, "\(recipe.id) has only \(recipe.steps.count) steps")
            for step in recipe.steps {
                #expect(!step.instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(recipe.id) has an empty step")
                if let seconds = step.timerSeconds {
                    #expect(seconds > 0, "\(recipe.id) has a non-positive timer")
                }
            }
        }
    }

    @Test("Every recipe has at least three ingredients")
    func ingredientDepth() {
        for recipe in recipes {
            #expect(recipe.ingredients.count >= 3, "\(recipe.id) has too few ingredients")
        }
    }

    @Test("Cooking time covers the timed steps")
    func timersFitCookingTime() {
        for recipe in recipes {
            let timedMinutes = recipe.steps.compactMap(\.timerSeconds).reduce(0, +) / 60
            #expect(recipe.cookingTimeMinutes >= timedMinutes, "\(recipe.id): \(timedMinutes) timed min > \(recipe.cookingTimeMinutes)")
        }
    }

    @Test("Every category has recipes")
    func categoryCoverage() {
        let present = Set(recipes.map(\.category))
        for category in RecipeCategory.allCases {
            #expect(present.contains(category), "no recipes in \(category.rawValue)")
        }
    }
}
