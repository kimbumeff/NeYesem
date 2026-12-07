import Foundation
import Testing
@testable import NeYesemCore

private func recipe(_ id: String, _ title: String, _ ingredients: [String]) -> Recipe {
    Recipe(
        id: id,
        title: title,
        summary: "",
        category: .anaYemek,
        cookingTimeMinutes: 20,
        difficulty: .easy,
        servings: 2,
        ingredients: ingredients.map { RecipeIngredient(name: $0) },
        steps: [RecipeStep(instruction: "Pişir.")]
    )
}

@Suite("DishAnalysisParser")
struct DishAnalysisParserTests {
    @Test("Full answer is parsed and rounded")
    func full() throws {
        let json = """
        ```json
        {"dishName":"Mercimek Çorbası","portion":"1 kase (yaklaşık 300 g)","estimatedGrams":300,
         "kcal":245,"protein":"12.34","carbs":35,"fat":6.06,"fiber":7,"confidence":0.8,
         "tips":["Yanına limon sık.","Yanına limon sık.",""],"mainIngredients":["Kırmızı mercimek","Soğan"]}
        ```
        """
        let analysis = try DishAnalysisParser.parse(json)
        #expect(analysis.dishName == "Mercimek Çorbası")
        #expect(analysis.portion == "1 kase (yaklaşık 300 g)")
        #expect(analysis.estimatedGrams == 300)
        #expect(analysis.nutrition.kcal == 245)
        #expect(analysis.nutrition.protein == 12.3)
        #expect(analysis.nutrition.fat == 6.1)
        #expect(analysis.nutrition.fiber == 7)
        #expect(analysis.confidence == 0.8)
        #expect(analysis.confidenceLevel == .high)
        #expect(analysis.tips == ["Yanına limon sık."])
        #expect(analysis.mainIngredients == ["kırmızı mercimek", "soğan"])
    }

    @Test("Missing calories are derived from macros; bad numbers are clamped")
    func derivedCalories() throws {
        let analysis = try DishAnalysisParser.parse(
            #"{"dishName":"Salata","kcal":null,"protein":10,"carbs":20,"fat":10,"confidence":7,"estimatedGrams":-5}"#
        )
        #expect(analysis.nutrition.kcal == 210)
        #expect(analysis.confidence == 1)
        #expect(analysis.estimatedGrams == nil)
        #expect(analysis.portion == "1 porsiyon")
        #expect(analysis.tips.isEmpty)
    }

    @Test("No dish or broken JSON throws")
    func failures() {
        #expect(throws: AIResponseParsingError.emptyResponse) { try DishAnalysisParser.parse("  ") }
        #expect(throws: AIResponseParsingError.emptyResponse) { try DishAnalysisParser.parse(#"{"dishName":""}"#) }
        #expect(throws: AIResponseParsingError.invalidJSON) { try DishAnalysisParser.parse("yemek yok") }
    }

    @Test("Energy shares add up to one")
    func shares() {
        let analysis = DishAnalysis(
            dishName: "X", portion: "1", nutrition: Nutrition(kcal: 100, protein: 10, carbs: 10, fat: 0), confidence: 0.3
        )
        #expect(analysis.macroEnergyShares == MacroEnergyShares(protein: 0.5, carbs: 0.5, fat: 0))
        #expect(analysis.confidenceLevel == .low)
        let empty = DishAnalysis(dishName: "X", portion: "1", nutrition: Nutrition(kcal: 0, protein: 0, carbs: 0, fat: 0), confidence: 0.5)
        #expect(empty.macroEnergyShares == MacroEnergyShares(protein: 0, carbs: 0, fat: 0))
        #expect(empty.confidenceLevel == .medium)
    }

    @Test("Codable round trip")
    func codable() throws {
        let analysis = DishAnalysis(
            dishName: "Menemen", portion: "1 porsiyon", estimatedGrams: 250,
            nutrition: Nutrition(kcal: 310, protein: 15, carbs: 11, fat: 23, fiber: 2.5),
            confidence: 0.84, tips: ["a"], mainIngredients: ["yumurta"]
        )
        let data = try JSONEncoder().encode(analysis)
        #expect(try JSONDecoder().decode(DishAnalysis.self, from: data) == analysis)
    }
}

@Suite("DishRecipeMatcher")
struct DishRecipeMatcherTests {
    private let catalog = [
        recipe("menemen", "Menemen", ["yumurta", "domates", "sivri biber"]),
        recipe("mercimek", "Mercimek Çorbası", ["kırmızı mercimek", "soğan", "havuç"]),
        recipe("ezogelin", "Ezogelin Çorbası", ["kırmızı mercimek", "bulgur", "pirinç"]),
        recipe("kofte", "Mercimek Köftesi", ["kırmızı mercimek", "bulgur", "taze soğan"]),
        recipe("sutlac", "Sütlaç", ["süt", "pirinç", "şeker"])
    ]

    private func analysis(_ name: String, _ ingredients: [String] = []) -> DishAnalysis {
        DishAnalysis(
            dishName: name, portion: "1 porsiyon",
            nutrition: Nutrition(kcal: 200, protein: 10, carbs: 20, fat: 5),
            confidence: 0.8, mainIngredients: ingredients
        )
    }

    @Test("Exact title comes first, then related titles and ingredients")
    func ranking() {
        let result = DishRecipeMatcher.similarRecipes(
            to: analysis("Mercimek Çorbası", ["kırmızı mercimek", "soğan"]), in: catalog
        ).map(\.id)
        #expect(result.first == "mercimek")
        #expect(result.contains("ezogelin"))
        #expect(result.contains("kofte"))
        #expect(!result.contains("sutlac"))
        #expect(!result.contains("menemen"))
    }

    @Test("Suffixes and accents are tolerated")
    func suffixes() {
        let result = DishRecipeMatcher.similarRecipes(to: analysis("menemen tabağı"), in: catalog).map(\.id)
        #expect(result == ["menemen"])
    }

    @Test("Nothing similar gives an empty list; limit is respected")
    func emptyAndLimit() {
        #expect(DishRecipeMatcher.similarRecipes(to: analysis("Sushi"), in: catalog).isEmpty)
        let limited = DishRecipeMatcher.similarRecipes(to: analysis("Mercimek", ["kırmızı mercimek"]), in: catalog, limit: 1)
        #expect(limited.count == 1)
    }
}
