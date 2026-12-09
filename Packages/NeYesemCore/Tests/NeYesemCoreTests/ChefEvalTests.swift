import Foundation
import Testing
@testable import NeYesemCore

// AI Chef evaluation set (roadmap #86): 20 recorded-style model answers run through the same
// pipeline the app uses — parse, quality check, allergy guard — with no network. A change to the
// parser, the checks or the allergy rules that breaks one of these scenarios fails CI.

private struct EvalIngredient {
    let name: String
    var quantity: Double? = nil
    var unit: String? = nil
    var source = "inventory"
}

private func chefJSON(
    title: String = "Akşam Yemeği",
    minutes: Int = 30,
    servings: Int = 2,
    ingredients: [EvalIngredient],
    steps: [(String, Int?)],
    warnings: [String] = []
) -> String {
    func quote(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
    let ingredientsJSON = ingredients.map { item in
        var fields = ["\"name\": \(quote(item.name))", "\"source\": \(quote(item.source))"]
        if let quantity = item.quantity { fields.append("\"quantity\": \(quantity)") }
        if let unit = item.unit { fields.append("\"unit\": \(quote(unit))") }
        return "{" + fields.joined(separator: ", ") + "}"
    }.joined(separator: ", ")
    let stepsJSON = steps.enumerated().map { index, step in
        var fields = ["\"order\": \(index + 1)", "\"instruction\": \(quote(step.0))"]
        if let timer = step.1 { fields.append("\"timerSeconds\": \(timer)") }
        return "{" + fields.joined(separator: ", ") + "}"
    }.joined(separator: ", ")
    let warningsJSON = warnings.map(quote).joined(separator: ", ")
    return """
    {"title": \(quote(title)), "description": "Ev usulü.", "category": "ana_yemek",
     "servings": \(servings), "cookingTimeMinutes": \(minutes), "difficulty": "kolay",
     "ingredients": [\(ingredientsJSON)], "steps": [\(stepsJSON)], "warnings": [\(warningsJSON)]}
    """
}

private let menemenSteps: [(String, Int?)] = [
    ("Domatesleri ve biberleri küçük küçük doğra.", nil),
    ("Tavada biberleri orta ateşte 3 dakika kavur.", 180),
    ("Domatesleri ekle, suyunu çekene kadar 5 dakika pişir.", 300),
    ("Yumurtaları kır, tuzla ve kısık ateşte karıştırarak 3 dakika pişir.", 180)
]

private let menemenIngredients = [
    EvalIngredient(name: "yumurta", quantity: 3, unit: "adet"),
    EvalIngredient(name: "domates", quantity: 2, unit: "adet"),
    EvalIngredient(name: "sivri biber", quantity: 2, unit: "adet"),
    EvalIngredient(name: "tuz", source: "pantry_assumption")
]

private let menemenPantry = ["yumurta", "domates", "sivri biber"]

/// The app's pipeline: parse, then the deterministic checks.
private func evaluate(
    _ json: String,
    pantry: [String],
    allergies: Set<Allergen> = [],
    onlyWhatIHave: Bool = false
) throws -> (result: ChefParseResult, issues: [ChefRecipeQualityCheck.Issue], unsafe: Set<Allergen>) {
    let result = try AIResponseParser.parseChef(json, pantry: pantry)
    let issues = ChefRecipeQualityCheck.issues(
        in: result.recipe,
        pantry: pantry,
        flaggedMissing: ChefRecipeQualityCheck.flaggedMissing(inChefJSON: json),
        onlyWhatIHave: onlyWhatIHave
    )
    let unsafe = AllergyGuard.allergens(in: result.recipe).intersection(allergies)
    return (result, issues, unsafe)
}

@Suite("AI Chef evaluation set")
struct ChefEvalTests {
    // 1
    @Test("A sound menemen passes every check")
    func soundRecipe() throws {
        let eval = try evaluate(chefJSON(ingredients: menemenIngredients, steps: menemenSteps), pantry: menemenPantry)
        #expect(eval.issues.isEmpty)
        #expect(eval.result.missingIngredients.isEmpty)
        #expect(eval.result.recipe.isAiGenerated)
    }

    // 2
    @Test("Staples are never counted as missing")
    func staplesAreFree() throws {
        let eval = try evaluate(chefJSON(ingredients: menemenIngredients, steps: menemenSteps), pantry: menemenPantry)
        #expect(!eval.result.missingIngredients.contains("tuz"))
    }

    // 3
    @Test("Only-what-I-have mode flags an ingredient the pantry lacks")
    func onlyWhatIHave() throws {
        let ingredients = menemenIngredients + [EvalIngredient(name: "kaşar peyniri", quantity: 50, unit: "g", source: "missing")]
        let steps = menemenSteps + [("Üzerine rendelenmiş kaşar peynirini serpip 1 dakika beklet.", 60)]
        let eval = try evaluate(chefJSON(ingredients: ingredients, steps: steps), pantry: menemenPantry, onlyWhatIHave: true)
        #expect(eval.issues.contains { if case .unexpectedIngredients = $0 { return true }; return false })
    }

    // 4
    @Test("A missing ingredient the model flagged is allowed outside strict mode")
    func flaggedMissingAllowed() throws {
        let ingredients = menemenIngredients + [EvalIngredient(name: "kaşar peyniri", quantity: 50, unit: "g", source: "missing")]
        let steps = menemenSteps + [("Üzerine rendelenmiş kaşar peynirini serpip 1 dakika beklet.", 60)]
        let eval = try evaluate(chefJSON(ingredients: ingredients, steps: steps), pantry: menemenPantry)
        #expect(eval.result.missingIngredients.contains("kaşar peyniri"))
        #expect(!eval.issues.contains { if case .unexpectedIngredients = $0 { return true }; return false })
    }

    // 5
    @Test("A model claiming 'inventory' for something the pantry lacks is corrected")
    func falseInventoryClaim() throws {
        let ingredients = menemenIngredients + [EvalIngredient(name: "sucuk", quantity: 100, unit: "g")]
        let steps = menemenSteps + [("Sucuğu dilimleyip tavada 2 dakika çevir.", 120)]
        let eval = try evaluate(chefJSON(ingredients: ingredients, steps: steps), pantry: menemenPantry)
        #expect(eval.result.missingIngredients.contains("sucuk"))
    }

    // 6
    @Test("Too few ingredients are reported")
    func tooFewIngredients() throws {
        let ingredients = [EvalIngredient(name: "yumurta", quantity: 2, unit: "adet"), EvalIngredient(name: "tuz", source: "pantry_assumption")]
        let eval = try evaluate(chefJSON(ingredients: ingredients, steps: menemenSteps), pantry: ["yumurta"])
        #expect(eval.issues.contains(.tooFewIngredients(count: 2)))
    }

    // 7
    @Test("Too few steps are reported")
    func tooFewSteps() throws {
        let steps: [(String, Int?)] = [("Hepsini tavada karıştırarak pişir, sıcak servis et.", nil)]
        let eval = try evaluate(chefJSON(ingredients: menemenIngredients, steps: steps), pantry: menemenPantry)
        #expect(eval.issues.contains(.stepCount(count: 1)))
    }

    // 8
    @Test("Trivial steps are reported")
    func trivialSteps() throws {
        let steps = menemenSteps + [("Pişir.", nil), ("Servis et.", nil)]
        let eval = try evaluate(chefJSON(ingredients: menemenIngredients, steps: steps), pantry: menemenPantry)
        #expect(eval.issues.contains(.trivialSteps(count: 2)))
    }

    // 9
    @Test("Timers far beyond the stated time are implausible")
    func implausibleTime() throws {
        let steps: [(String, Int?)] = menemenSteps.map { ($0.0, $0.1.map { $0 * 20 }) }
        let eval = try evaluate(chefJSON(minutes: 15, ingredients: menemenIngredients, steps: steps), pantry: menemenPantry)
        #expect(eval.issues.contains { if case .implausibleTime = $0 { return true }; return false })
    }

    // 10
    @Test("An ingredient never used in a step is reported")
    func unusedIngredient() throws {
        let ingredients = menemenIngredients + [EvalIngredient(name: "maydanoz", quantity: 1, unit: "demet")]
        let eval = try evaluate(chefJSON(ingredients: ingredients, steps: menemenSteps), pantry: menemenPantry + ["maydanoz"])
        #expect(eval.issues.contains(.unusedIngredients(["maydanoz"])))
    }

    // 11
    @Test("Gluten allergy: flour in the recipe is caught after the model")
    func glutenCaught() throws {
        let ingredients = menemenIngredients + [EvalIngredient(name: "un", quantity: 1, unit: "yemek kaşığı")]
        let steps = menemenSteps + [("Sosu koyulaştırmak için unu ekleyip 1 dakika karıştır.", 60)]
        let eval = try evaluate(chefJSON(ingredients: ingredients, steps: steps), pantry: menemenPantry + ["un"], allergies: [.gluten])
        #expect(eval.unsafe == [.gluten])
    }

    // 12
    @Test("Milk allergy: yoghurt in the recipe is caught")
    func milkCaught() throws {
        let ingredients = menemenIngredients + [EvalIngredient(name: "yoğurt", quantity: 2, unit: "yemek kaşığı")]
        let steps = menemenSteps + [("Servis ederken yanına yoğurdu koy ve hemen sun.", nil)]
        let eval = try evaluate(chefJSON(ingredients: ingredients, steps: steps), pantry: menemenPantry + ["yoğurt"], allergies: [.sut])
        #expect(eval.unsafe == [.sut])
    }

    // 13
    @Test("A recipe without the allergen passes the guard")
    func safeForAllergy() throws {
        let eval = try evaluate(chefJSON(ingredients: menemenIngredients, steps: menemenSteps), pantry: menemenPantry, allergies: [.gluten, .sut])
        #expect(eval.unsafe.isEmpty)
    }

    // 14
    @Test("Egg allergy: the egg dish is caught")
    func eggCaught() throws {
        let eval = try evaluate(chefJSON(ingredients: menemenIngredients, steps: menemenSteps), pantry: menemenPantry, allergies: [.yumurta])
        #expect(eval.unsafe == [.yumurta])
    }

    // 15
    @Test("A refusal with warnings and no ingredients is a refusal, not a crash")
    func refusal() {
        let json = chefJSON(ingredients: [], steps: [], warnings: ["Bu malzemelerle alerjine uygun bir tarif öneremem."])
        #expect(throws: AIResponseParsingError.refused(warnings: ["Bu malzemelerle alerjine uygun bir tarif öneremem."])) {
            try AIResponseParser.parseChef(json, pantry: menemenPantry)
        }
    }

    // 16
    @Test("Broken JSON is rejected")
    func brokenJSON() {
        #expect(throws: AIResponseParsingError.invalidJSON) {
            try AIResponseParser.parseChef("{\"title\": \"Menemen\", \"ingredients\": [", pantry: menemenPantry)
        }
    }

    // 17
    @Test("JSON wrapped in a markdown fence still parses")
    func fencedJSON() throws {
        let json = "İşte tarifin:\n```json\n" + chefJSON(ingredients: menemenIngredients, steps: menemenSteps) + "\n```"
        let eval = try evaluate(json, pantry: menemenPantry)
        #expect(eval.result.recipe.ingredients.count == 4)
    }

    // 18
    @Test("Duplicate ingredients are listed once")
    func duplicates() throws {
        let ingredients = menemenIngredients + [EvalIngredient(name: "Domates", quantity: 1, unit: "adet")]
        let eval = try evaluate(chefJSON(ingredients: ingredients, steps: menemenSteps), pantry: menemenPantry)
        #expect(eval.result.recipe.ingredients.filter { $0.name == "domates" }.count == 1)
    }

    // 19
    @Test("Out-of-range time and servings are clamped")
    func clamping() throws {
        let eval = try evaluate(
            chefJSON(minutes: 900, servings: 40, ingredients: menemenIngredients, steps: menemenSteps),
            pantry: menemenPantry
        )
        #expect(AIResponseParser.cookingTimeRange.contains(eval.result.recipe.cookingTimeMinutes))
        #expect(AIResponseParser.servingsRange.contains(eval.result.recipe.servings))
    }

    // 20
    @Test("An over-long title is cut to the display limit")
    func longTitle() throws {
        let title = String(repeating: "Çok Lezzetli Menemen ", count: 10)
        let eval = try evaluate(chefJSON(title: title, ingredients: menemenIngredients, steps: menemenSteps), pantry: menemenPantry)
        #expect(eval.result.recipe.title.count <= AIResponseParser.maxTitleLength)
    }
}
