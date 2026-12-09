import Foundation
import Testing
@testable import NeYesemCore

private let cookDate = Date(timeIntervalSince1970: 1_800_000_000)
private let laterDate = cookDate.addingTimeInterval(3600)

private func stockItem(_ name: String, _ quantity: Double?, _ unit: MeasureUnit?) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name), displayName: TextNormalizer.capitalizedTurkish(name),
        quantity: quantity, unit: unit, category: CategoryGuesser.guess(name), source: .manual,
        createdAt: cookDate, updatedAt: cookDate
    )
}

private func cookRecipe(servings: Int = 2, _ ingredients: [RecipeIngredient]) -> Recipe {
    Recipe(
        id: "pilav", title: "Pilav", summary: "", category: .anaYemek, cookingTimeMinutes: 25,
        difficulty: .easy, servings: servings, ingredients: ingredients, steps: [RecipeStep(instruction: "Pişir.")]
    )
}

private func isNear(_ value: Double?, _ expected: Double) -> Bool {
    guard let value else { return false }
    return abs(value - expected) < 1e-6
}

private let pilav = cookRecipe([
    RecipeIngredient(name: "pirinç", quantity: 1, unit: .suBardagi),
    RecipeIngredient(name: "tereyağı", quantity: 1, unit: .yemekKasigi, alternatives: ["sıvı yağ"]),
    RecipeIngredient(name: "su", quantity: 2, unit: .suBardagi),
    RecipeIngredient(name: "tuz"),
    RecipeIngredient(name: "maydanoz", quantity: 1, unit: .demet, isOptional: true)
])

@Suite("CookLog")
struct CookLogTests {
    @Test("Entry takes the recipe's servings by default and clamps invalid servings")
    func entry() {
        let entry = CookLogEntry(recipe: pilav, cookedAt: cookDate)
        #expect(entry.recipeId == "pilav")
        #expect(entry.title == "Pilav")
        #expect(entry.servings == 2)
        #expect(CookLogEntry(recipe: pilav, servings: 0, cookedAt: cookDate).servings == 1)
    }

    @Test("Entry survives a JSON round trip")
    func entryCodable() throws {
        let entry = CookLogEntry(recipe: pilav, servings: 4, cookedAt: cookDate)
        let decoded = try JSONDecoder().decode(CookLogEntry.self, from: JSONEncoder().encode(entry))
        #expect(decoded == entry)
    }

    @Test("Pieces are estimated against a weighed pantry row (shown for confirmation)")
    func piecesFromWeight() throws {
        let tomatoes = stockItem("domates", 1, .kilogram)
        let recipe = cookRecipe([RecipeIngredient(name: "domates", quantity: 2, unit: .adet)])
        let deduction = try #require(CookDeductionPlanner.plan(for: recipe, inventory: [tomatoes]).deductions.first)
        #expect(isNear(deduction.amount, 0.3)) // 2 × 150 g
        #expect(isNear(deduction.remaining, 0.7))
    }

    @Test("Unknown piece weights still ask for a manual check")
    func unknownPieceWeight() {
        let rice = stockItem("pirinç", 1, .kilogram)
        let recipe = cookRecipe([RecipeIngredient(name: "pirinç", quantity: 2, unit: .adet)])
        let plan = CookDeductionPlanner.plan(for: recipe, inventory: [rice])
        #expect(plan.deductions.isEmpty)
        #expect(plan.manualChecks.first?.reason == .incompatibleUnits)
    }

    @Test("Household measures are converted into the pantry unit")
    func convertsUnits() throws {
        let rice = stockItem("pirinç", 1, .kilogram)
        let plan = CookDeductionPlanner.plan(for: pilav, inventory: [rice])
        let deduction = try #require(plan.deductions.first)
        #expect(deduction.itemId == rice.id)
        #expect(isNear(deduction.amount, 0.17)) // 200 ml × 0,85 g/ml
        #expect(isNear(deduction.remaining, 0.83))
        #expect(plan.removals.isEmpty)
        #expect(plan.manualChecks.isEmpty)
    }

    @Test("Cooking more servings deducts more")
    func scalesWithServings() throws {
        let rice = stockItem("pirinç", 1, .kilogram)
        let plan = CookDeductionPlanner.plan(for: pilav, servings: 4, inventory: [rice])
        #expect(isNear(plan.deductions.first?.remaining, 0.66))
    }

    @Test("Items that run out are listed for removal")
    func removals() throws {
        let rice = stockItem("pirinç", 0.1, .kilogram)
        let plan = CookDeductionPlanner.plan(for: pilav, inventory: [rice])
        #expect(plan.removals == [rice.id])
        #expect(isNear(plan.deductions.first?.amount, 0.1))
        #expect(plan.deductions.first?.remaining == 0)
    }

    @Test("Incompatible units and unknown amounts become manual checks")
    func manualChecks() {
        let butter = stockItem("tereyağı", 250, .gram) // spoon → gram has no density for butter
        let rice = stockItem("pirinç", nil, nil)
        let plan = CookDeductionPlanner.plan(for: pilav, inventory: [butter, rice])
        #expect(plan.deductions.isEmpty)
        #expect(Set(plan.manualChecks.map(\.reason)) == [.incompatibleUnits, .unknownQuantity])
        #expect(plan.manualChecks.contains { $0.itemId == butter.id && $0.reason == .incompatibleUnits })
    }

    @Test("A recipe ingredient without an amount is a manual check")
    func recipeWithoutAmount() {
        let recipe = cookRecipe([RecipeIngredient(name: "domates")])
        let plan = CookDeductionPlanner.plan(for: recipe, inventory: [stockItem("domates", 4, .adet)])
        #expect(plan.manualChecks.map(\.reason) == [.unknownQuantity])
    }

    @Test("Alternatives are used when the main ingredient is missing")
    func alternatives() {
        let oil = stockItem("ayçiçek yağı", 1, .litre)
        let plan = CookDeductionPlanner.plan(for: pilav, inventory: [oil])
        #expect(plan.deductions.map(\.itemId) == [oil.id])
        #expect(isNear(plan.deductions.first?.remaining, 0.985))
    }

    @Test("Pieces: missing units count as adet")
    func pieces() {
        let recipe = cookRecipe([RecipeIngredient(name: "yumurta", quantity: 2, unit: .adet)])
        let eggs = stockItem("yumurta", 6, nil)
        let plan = CookDeductionPlanner.plan(for: recipe, inventory: [eggs])
        #expect(plan.deductions.first?.remaining == 4)
    }

    @Test("Free and optional ingredients are skipped unless asked")
    func freeAndOptional() {
        let inventory = [stockItem("tuz", 1, .paket), stockItem("maydanoz", 2, .demet)]
        #expect(CookDeductionPlanner.plan(for: pilav, inventory: inventory).isEmpty)
        let withOptional = CookDeductionPlanner.plan(for: pilav, inventory: inventory, includeOptional: true)
        #expect(withOptional.deductions.first?.remaining == 1)
    }

    @Test("One pantry item feeding two ingredients is deducted cumulatively")
    func cumulative() {
        let recipe = cookRecipe([
            RecipeIngredient(name: "un", quantity: 1, unit: .suBardagi),
            RecipeIngredient(name: "un", quantity: 1, unit: .suBardagi, note: "serpmek için")
        ])
        let flour = stockItem("un", 200, .gram)
        let plan = CookDeductionPlanner.plan(for: recipe, inventory: [flour])
        #expect(plan.deductions.count == 2)
        #expect(isNear(plan.deductions.last?.amount, 90))
        #expect(plan.removals == [flour.id])
    }

    @Test("Applying a plan updates quantities and removes used-up items without touching the input")
    func applying() {
        let rice = stockItem("pirinç", 1, .kilogram)
        let oil = stockItem("sıvı yağ", 0.01, .litre)
        let onion = stockItem("soğan", 3, .adet)
        let inventory = [rice, oil, onion]
        let plan = CookDeductionPlanner.plan(for: pilav, inventory: inventory)
        let updated = plan.applied(to: inventory, at: laterDate)
        #expect(updated.map(\.id) == [rice.id, onion.id])
        #expect(isNear(updated.first?.quantity, 0.83))
        #expect(updated.first?.updatedAt == laterDate)
        #expect(updated.last == onion)
        #expect(inventory.first?.quantity == 1)
    }
}
