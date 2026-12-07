import Foundation
import Testing
@testable import NeYesemCore

private let omletteForTwo = Recipe(
    id: "omlet",
    title: "Omlet",
    summary: "",
    category: .kahvalti,
    cookingTimeMinutes: 10,
    difficulty: .easy,
    servings: 2,
    ingredients: [
        RecipeIngredient(name: "yumurta", quantity: 3, unit: .adet),
        RecipeIngredient(name: "domates", quantity: 1, unit: .adet),
        RecipeIngredient(name: "un", quantity: 250, unit: .gram),
        RecipeIngredient(name: "süt", quantity: 200, unit: .mililitre),
        RecipeIngredient(name: "tuz"),
        RecipeIngredient(name: "karabiber", quantity: 1, unit: .cayKasigi, isOptional: true)
    ],
    steps: [RecipeStep(instruction: "Pişir.")],
    nutrition: Nutrition(kcal: 300, protein: 18, carbs: 20, fat: 15)
)

private func quantity(of name: String, in recipe: Recipe) -> Double? {
    recipe.ingredients.first { $0.name == name }?.quantity
}

@Suite("ServingScaler")
struct ServingScalerTests {
    @Test("Factor is target over original; invalid servings give 1")
    func factor() {
        #expect(ServingScaler.factor(from: 2, to: 4) == 2)
        #expect(ServingScaler.factor(from: 4, to: 1) == 0.25)
        #expect(ServingScaler.factor(from: 0, to: 4) == 1)
        #expect(ServingScaler.factor(from: 2, to: -1) == 1)
    }

    @Test("Doubling doubles every known quantity and keeps nil quantities nil")
    func doubles() {
        let scaled = ServingScaler.scaled(omletteForTwo, to: 4)
        #expect(scaled.servings == 4)
        #expect(quantity(of: "yumurta", in: scaled) == 6)
        #expect(quantity(of: "un", in: scaled) == 500)
        #expect(quantity(of: "süt", in: scaled) == 400)
        #expect(quantity(of: "tuz", in: scaled) == nil)
        #expect(quantity(of: "karabiber", in: scaled) == 2)
    }

    @Test("Eggs round to whole pieces, other pieces to halves")
    func pieceRounding() {
        let forThree = ServingScaler.scaled(omletteForTwo, to: 3)
        #expect(quantity(of: "yumurta", in: forThree) == 5) // 4,5 → 5
        #expect(quantity(of: "domates", in: forThree) == 1.5)
        let forOne = ServingScaler.scaled(omletteForTwo, to: 1)
        #expect(quantity(of: "yumurta", in: forOne) == 2) // 1,5 → 2
        #expect(quantity(of: "domates", in: forOne) == 0.5)
    }

    @Test("Grams and millilitres round to kitchen steps")
    func metricRounding() {
        let forOne = ServingScaler.scaled(omletteForTwo, to: 1)
        #expect(quantity(of: "un", in: forOne) == 130) // 125 → step 10
        #expect(quantity(of: "süt", in: forOne) == 100)
        let forThree = ServingScaler.scaled(omletteForTwo, to: 3)
        #expect(quantity(of: "un", in: forThree) == 375) // step 25
        #expect(ServingScaler.rounded(37, unit: .mililitre, ingredient: "su") == 35)
        #expect(ServingScaler.rounded(7.4, unit: .gram, ingredient: "tuz") == 7)
        #expect(ServingScaler.rounded(0.75, unit: .kilogram, ingredient: "kıyma") == 0.75)
    }

    @Test("A positive amount never rounds down to zero")
    func neverZero() {
        #expect(ServingScaler.rounded(0.1, unit: .adet, ingredient: "domates") == 0.5)
        #expect(ServingScaler.rounded(0.2, unit: .yemekKasigi, ingredient: "yağ") == 0.5)
        #expect(ServingScaler.rounded(0.3, unit: .dis, ingredient: "sarımsak") == 1)
        #expect(ServingScaler.rounded(0, unit: .gram, ingredient: "un") == 0)
    }

    @Test("Same or invalid servings return the recipe unchanged")
    func unchanged() {
        #expect(ServingScaler.scaled(omletteForTwo, to: 2) == omletteForTwo)
        #expect(ServingScaler.scaled(omletteForTwo, to: 0) == omletteForTwo)
    }

    @Test("Per-serving nutrition and other fields are kept")
    func keepsNutrition() {
        let scaled = ServingScaler.scaled(omletteForTwo, to: 6)
        #expect(scaled.nutrition == omletteForTwo.nutrition)
        #expect(scaled.steps == omletteForTwo.steps)
        #expect(scaled.ingredients.map(\.isOptional) == omletteForTwo.ingredients.map(\.isOptional))
    }
}
