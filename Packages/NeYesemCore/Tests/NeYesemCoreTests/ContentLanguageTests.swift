import Foundation
import Testing
@testable import NeYesemCore

@Suite("English content")
struct ContentLanguageTests {
    @Test("Every bundled recipe has an English title, summary and the same number of steps")
    func everyRecipeTranslated() throws {
        let recipes = try RecipeCatalog.loadBundled()
        let table = EnglishContent.shared
        #expect(!table.recipes.isEmpty, "content_en.json should load")
        for recipe in recipes {
            let text = try #require(table.recipes[recipe.id], "missing English for \(recipe.id)")
            #expect(text.source == recipe.title, "stale translation for \(recipe.id)")
            #expect(text.steps.count == recipe.steps.count, "step count differs for \(recipe.id)")
            #expect(!text.title.isEmpty && !text.summary.isEmpty)
        }
    }

    @Test("Titles and steps switch with the language; Turkish stays the source")
    func displaySwitches() throws {
        let menemen = try #require(try RecipeCatalog.loadBundled().first { $0.id == "menemen" })
        #expect(menemen.displayTitle(in: .tr) == "Menemen")
        #expect(menemen.displayTitle(in: .en).contains("Scrambled Eggs"))
        #expect(menemen.displayInstruction(at: 0, in: .tr) == menemen.steps[0].instruction)
        #expect(menemen.displayInstruction(at: 0, in: .en) != menemen.steps[0].instruction)
        #expect(menemen.displayInstruction(at: 99, in: .en).isEmpty)
    }

    @Test("A recipe whose Turkish title changed falls back to Turkish")
    func staleFallsBack() {
        let edited = Recipe(
            id: "menemen", title: "Bambaşka bir başlık", summary: "", category: .kahvalti,
            cookingTimeMinutes: 10, difficulty: .easy, servings: 1, ingredients: [],
            steps: [RecipeStep(instruction: "Pişir.")]
        )
        #expect(edited.displayTitle(in: .en) == "Bambaşka bir başlık")
        #expect(edited.displayInstruction(at: 0, in: .en) == "Pişir.")
    }

    @Test("AI recipes are never replaced by a bundled translation")
    func aiRecipesUntouched() {
        let ai = Recipe(
            id: "menemen", title: "Menemen", summary: "", category: .kahvalti,
            cookingTimeMinutes: 10, difficulty: .easy, servings: 1, ingredients: [],
            steps: [], isAiGenerated: true
        )
        #expect(ai.displayTitle(in: .en) == "Menemen")
    }

    @Test("Ingredient names translate; unknown and user-written names stay as written")
    func ingredientNames() {
        #expect(IngredientNames.display("domates", in: .en) == "Tomato")
        #expect(IngredientNames.display("domates", in: .tr) == "Domates")
        #expect(IngredientNames.display("zzz bilinmeyen", in: .en) == "Zzz bilinmeyen")
        #expect(IngredientNames.displayStored("Domates", in: .en) == "Tomato")
        #expect(IngredientNames.displayStored("Annemin turşusu", in: .en) == "Annemin turşusu")
        #expect(IngredientNames.displayStored("Domates", in: .tr) == "Domates")
    }

    @Test("Technique guides and collections are translated with matching shapes")
    func knowledgeTranslated() throws {
        let table = EnglishContent.shared
        for guide in try TechniqueLibrary.loadBundled() {
            let text = try #require(table.techniques[guide.id], "missing English for technique \(guide.id)")
            #expect(text.steps.count == guide.steps.count)
            #expect(text.mistakes.count == guide.mistakes.count)
        }
        for collection in try CuratedContentProvider.loadBundled() {
            #expect(table.collections[collection.id] != nil, "missing English for collection \(collection.id)")
        }
    }

    @Test("Every substitution note and substitute has English")
    func substitutionsTranslated() {
        let table = EnglishContent.shared
        for swap in Substitutions.table {
            #expect(table.swaps[swap.note] != nil, "missing English note for \(swap.original) → \(swap.substitute)")
            #expect(IngredientNames.display(swap.substitute, in: .en) != TextNormalizer.capitalizedTurkish(swap.substitute),
                    "missing English name for \(swap.substitute)")
        }
    }
}
