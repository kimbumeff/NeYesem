import Foundation
import Testing
@testable import NeYesemCore

private func step(_ text: String, timer: Int? = nil) -> RecipeStep {
    RecipeStep(instruction: text, timerSeconds: timer)
}

private func qualityRecipe(
    ingredients: [RecipeIngredient],
    steps: [RecipeStep],
    minutes: Int = 30
) -> Recipe {
    Recipe(
        id: "ai-test", title: "Test", summary: "", category: .anaYemek, cookingTimeMinutes: minutes,
        difficulty: .easy, servings: 2, ingredients: ingredients, steps: steps, isAiGenerated: true
    )
}

private let goodIngredients = [
    RecipeIngredient(name: "yumurta", quantity: 3, unit: .adet),
    RecipeIngredient(name: "domates", quantity: 2, unit: .adet),
    RecipeIngredient(name: "sivri biber", quantity: 2, unit: .adet),
    RecipeIngredient(name: "tuz")
]

private let goodSteps = [
    step("Domatesleri ve biberleri küçük küçük doğra."),
    step("Tavada biberleri orta ateşte 3 dakika kavur.", timer: 180),
    step("Domatesleri ekle, suyunu çekene kadar 5 dakika pişir.", timer: 300),
    step("Yumurtaları kır, tuzla ve kısık ateşte karıştırarak 3 dakika pişir.", timer: 180)
]

private let goodPantry = ["yumurta", "domates", "sivri biber"]

@Suite("ChefRecipeQualityCheck")
struct ChefRecipeQualityCheckTests {
    @Test("A sensible recipe passes")
    func goodRecipePasses() {
        let recipe = qualityRecipe(ingredients: goodIngredients, steps: goodSteps)
        #expect(ChefRecipeQualityCheck.issues(in: recipe, pantry: goodPantry).isEmpty)
    }

    @Test("Too few ingredients and too few steps are reported")
    func tooSmall() {
        let recipe = qualityRecipe(
            ingredients: [RecipeIngredient(name: "yumurta"), RecipeIngredient(name: "tuz")],
            steps: [step("Yumurtayı tuzla çırpıp tavada pişir.")]
        )
        let issues = ChefRecipeQualityCheck.issues(in: recipe, pantry: ["yumurta"])
        #expect(issues.contains(.tooFewIngredients(count: 2)))
        #expect(issues.contains(.stepCount(count: 1)))
    }

    @Test("Too many steps are reported")
    func tooManySteps() {
        let steps = Array(repeating: step("Domatesi, biberi ve yumurtayı karıştırarak pişir."), count: 15)
        let recipe = qualityRecipe(ingredients: goodIngredients, steps: steps)
        #expect(ChefRecipeQualityCheck.issues(in: recipe, pantry: goodPantry).contains(.stepCount(count: 15)))
    }

    @Test("Trivial steps are counted")
    func trivialSteps() {
        let steps = goodSteps + [step("Pişir."), step("Servis et.")]
        let recipe = qualityRecipe(ingredients: goodIngredients, steps: steps)
        #expect(ChefRecipeQualityCheck.issues(in: recipe, pantry: goodPantry).contains(.trivialSteps(count: 2)))
    }

    @Test("Timers far beyond the stated time are implausible")
    func implausibleTime() {
        let steps = goodSteps + [step("Fırında yumurtalı karışımı iyice pişir.", timer: 3600)]
        let recipe = qualityRecipe(ingredients: goodIngredients, steps: steps, minutes: 20)
        let issues = ChefRecipeQualityCheck.issues(in: recipe, pantry: goodPantry)
        #expect(issues.contains(.implausibleTime(statedMinutes: 20, timerMinutes: 71)))
    }

    @Test("Timers within tolerance are fine")
    func plausibleTime() {
        let recipe = qualityRecipe(ingredients: goodIngredients, steps: goodSteps, minutes: 10)
        let issues = ChefRecipeQualityCheck.issues(in: recipe, pantry: goodPantry)
        #expect(!issues.contains { if case .implausibleTime = $0 { return true } else { return false } })
    }

    @Test("Ingredients never used in the steps are reported; staples and optional ones are not")
    func unusedIngredients() {
        let ingredients = goodIngredients + [
            RecipeIngredient(name: "kaşar peyniri", quantity: 50, unit: .gram),
            RecipeIngredient(name: "maydanoz", isOptional: true),
            RecipeIngredient(name: "karabiber")
        ]
        let recipe = qualityRecipe(ingredients: ingredients, steps: goodSteps)
        let issues = ChefRecipeQualityCheck.issues(in: recipe, pantry: goodPantry + ["kaşar peyniri"])
        #expect(issues == [.unusedIngredients(["kaşar peyniri"])])
    }

    @Test("Loose mention matching handles suffixes and Turkish letters")
    func looseMention() {
        let text = " " + TextSearch.fold("Soğanları ve SÜTÜ ekle, domatesleri doğra") + " "
        #expect(ChefRecipeQualityCheck.isMentioned("soğan", in: text))
        #expect(ChefRecipeQualityCheck.isMentioned("süt", in: text))
        #expect(ChefRecipeQualityCheck.isMentioned("domates", in: text))
        #expect(!ChefRecipeQualityCheck.isMentioned("patates", in: text))
    }

    @Test("Unflagged non-pantry ingredients are unexpected; flagged ones are allowed")
    func unexpectedIngredients() {
        let ingredients = goodIngredients + [RecipeIngredient(name: "beyaz peynir", quantity: 50, unit: .gram)]
        let steps = goodSteps + [step("Üzerine beyaz peyniri ufalayıp sıcak servis et.")]
        let recipe = qualityRecipe(ingredients: ingredients, steps: steps)

        let unflagged = ChefRecipeQualityCheck.issues(in: recipe, pantry: goodPantry)
        #expect(unflagged == [.unexpectedIngredients(["beyaz peynir"])])

        let flagged = ChefRecipeQualityCheck.issues(in: recipe, pantry: goodPantry, flaggedMissing: ["Beyaz peynir"])
        #expect(flagged.isEmpty)

        let strict = ChefRecipeQualityCheck.issues(
            in: recipe, pantry: goodPantry, flaggedMissing: ["beyaz peynir"], onlyWhatIHave: true
        )
        #expect(strict == [.unexpectedIngredients(["beyaz peynir"])])
    }

    @Test("Flagged missing names are read from the model JSON")
    func flaggedMissingFromJSON() {
        let json = """
        ```json
        {"ingredients":[{"name":"Yumurta","normalizedName":"yumurta","source":"inventory"},
        {"name":"Beyaz peynir","normalizedName":"beyaz peynir","source":"missing","quantity":"50"}],
        "missingIngredients":["Maydanoz","beyaz peynir"]}
        ```
        """
        #expect(ChefRecipeQualityCheck.flaggedMissing(inChefJSON: json) == ["maydanoz", "beyaz peynir"])
        #expect(ChefRecipeQualityCheck.flaggedMissing(inChefJSON: "no json").isEmpty)
    }

    @Test("Correction prompt lists every issue")
    func correctionPrompt() {
        let prompt = ChefRecipeQualityCheck.correctionPrompt(for: [
            .stepCount(count: 2), .unusedIngredients(["kaşar"])
        ])
        #expect(prompt.contains("2 steps"))
        #expect(prompt.contains("kaşar"))
        #expect(prompt.split(separator: "\n").count == 3)
    }
}
