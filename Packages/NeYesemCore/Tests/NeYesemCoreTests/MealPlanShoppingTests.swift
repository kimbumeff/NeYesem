import Foundation
import Testing
@testable import NeYesemCore

private let shoppingDate = Date(timeIntervalSince1970: 1_800_000_000)

private func dish(_ id: String, _ category: RecipeCategory, servings: Int = 2, _ ingredients: [RecipeIngredient]) -> Recipe {
    Recipe(
        id: id, title: id, summary: "", category: category, cookingTimeMinutes: 20, difficulty: .easy,
        servings: servings, ingredients: ingredients, steps: [RecipeStep(instruction: "Pişir.")],
        nutrition: Nutrition(kcal: 500, protein: 10, carbs: 10, fat: 10)
    )
}

private func stock(_ name: String) -> InventoryItem {
    InventoryItem(
        normalizedName: name, displayName: name, quantity: nil, unit: nil,
        category: .diger, source: .manual, createdAt: shoppingDate, updatedAt: shoppingDate
    )
}

/// One day per recipe, dinner only.
private func plan(_ recipes: [Recipe], servings: Int = 2) -> MealPlan {
    let options = MealPlanOptions(days: max(recipes.count, 1), mealTimes: [.aksam], servings: servings)
    let days = recipes.enumerated().map { index, recipe in
        MealPlanDay(index: index, slots: [MealPlanSlot(key: MealPlanSlotKey(day: index, time: .aksam), recipeId: recipe.id)])
    }
    return MealPlan(options: options, days: days, seed: 1, createdAt: shoppingDate)
}

struct MealPlanShoppingTests {
    @Test func mergesVolumeAndWeightWithDensity() throws {
        let a = dish("a", .anaYemek, [RecipeIngredient(name: "un", quantity: 1, unit: .suBardagi)])
        let b = dish("b", .anaYemek, [RecipeIngredient(name: "un", quantity: 100, unit: .gram)])
        let list = plan([a, b]).shoppingList(recipes: [a, b], pantry: [])
        let flour = try #require(list.first { $0.name == "un" })
        #expect(flour.amounts == [MealPlanAmount(quantity: 210, unit: .gram)])
        #expect(flour.recipeIds == ["a", "b"])
        #expect(flour.shoppingText == "210 g un")
        let parsed = try #require(QuantityParser.parse(flour.shoppingText))
        #expect(parsed.name == "un")
        #expect(parsed.quantity == 210)
        #expect(parsed.unit == .gram)
    }

    @Test func scalesToPlanServingsAndRoundsCountsUp() throws {
        let a = dish("a", .anaYemek, [RecipeIngredient(name: "yumurta", quantity: 3, unit: .adet)])
        let b = dish("b", .anaYemek, servings: 4, [RecipeIngredient(name: "yumurta", quantity: 1, unit: .adet)])
        let list = plan([a, b], servings: 4).shoppingList(recipes: [a, b], pantry: [])
        let eggs = try #require(list.first)
        #expect(eggs.amounts == [MealPlanAmount(quantity: 7, unit: .adet)])
        #expect(eggs.amountText == "7 adet")
        #expect(eggs.shoppingText == "7 adet yumurta")
    }

    @Test func bigVolumesBecomeLitres() throws {
        let a = dish("a", .anaYemek, [RecipeIngredient(name: "süt", quantity: 1, unit: .litre)])
        let b = dish("b", .anaYemek, [RecipeIngredient(name: "süt", quantity: 500, unit: .mililitre)])
        let milk = try #require(plan([a, b]).shoppingList(recipes: [a, b], pantry: []).first)
        #expect(milk.amounts == [MealPlanAmount(quantity: 1.5, unit: .litre)])
        #expect(milk.amountText == "1,5 L")
        let parsed = try #require(QuantityParser.parse(milk.shoppingText))
        #expect(parsed.quantity == 1.5)
        #expect(parsed.unit == .litre)
    }

    @Test func incompatibleUnitsStaySeparateAndTextKeepsOnlyTheName() throws {
        let a = dish("a", .anaYemek, [RecipeIngredient(name: "sarımsak", quantity: 2, unit: .dis)])
        let b = dish("b", .anaYemek, [RecipeIngredient(name: "sarımsak", quantity: 1, unit: .adet)])
        let garlic = try #require(plan([a, b]).shoppingList(recipes: [a, b], pantry: []).first)
        #expect(garlic.amounts.count == 2)
        #expect(garlic.amountText == "2 diş + 1 adet")
        #expect(garlic.shoppingText == "sarımsak")
    }

    @Test func skipsPantryStaplesAndOptionalIngredients() {
        let a = dish("a", .anaYemek, [
            RecipeIngredient(name: "domates", quantity: 2, unit: .adet),
            RecipeIngredient(name: "tuz", quantity: 1, unit: .tutam),
            RecipeIngredient(name: "su", quantity: 1, unit: .suBardagi),
            RecipeIngredient(name: "maydanoz", isOptional: true),
            RecipeIngredient(name: "patlıcan", quantity: 3, unit: .adet)
        ])
        let list = plan([a]).shoppingList(recipes: [a], pantry: [stock("domates")])
        #expect(list.map(\.name) == ["patlıcan"])
    }

    @Test func unknownAmountsStillListTheIngredient() throws {
        let a = dish("a", .anaYemek, [RecipeIngredient(name: "dereotu")])
        let item = try #require(plan([a]).shoppingList(recipes: [a], pantry: []).first)
        #expect(item.amounts.isEmpty)
        #expect(item.amountText == nil)
        #expect(item.shoppingText == "dereotu")
        #expect(item.displayName == "Dereotu")
    }

    @Test func allergicIngredientsUseTheirSafeAlternative() {
        let a = dish("a", .anaYemek, [RecipeIngredient(name: "tereyağı", quantity: 1, unit: .yemekKasigi, alternatives: ["zeytinyağı"])])
        let list = plan([a]).shoppingList(recipes: [a], pantry: [], allergies: [.sut])
        #expect(list.map(\.name) == ["zeytinyağı"])
        #expect(plan([a]).shoppingList(recipes: [a], pantry: []).map(\.name) == ["tereyağı"])
    }

    @Test func emptyAndUnknownRecipesGiveNothing() {
        let empty = MealPlan(options: .standard, days: [], seed: 1, createdAt: shoppingDate)
        #expect(empty.shoppingList(recipes: [], pantry: []).isEmpty)
        let a = dish("a", .anaYemek, [RecipeIngredient(name: "pırasa", quantity: 1, unit: .adet)])
        #expect(plan([a]).shoppingList(recipes: [], pantry: []).isEmpty)
    }
}

struct MealPlanRefinementTests {
    private let recipes: [Recipe] = {
        let salt = [RecipeIngredient(name: "tuz")]
        let breakfasts: [Recipe] = (0..<4).map { dish("kahvalti-\($0)", .kahvalti, salt) }
        let mains: [Recipe] = (0..<6).map { dish("ana-\($0)", .anaYemek, salt) }
        let extras: [Recipe] = [dish("sutlu-ana", .anaYemek, [RecipeIngredient(name: "süt")]), dish("tatli-0", .tatli, salt)]
        return breakfasts + mains + extras
    }()

    private var planner: MealPlanner { MealPlanner(recipes: recipes, pantry: [], preferences: .empty) }

    private var basePlan: MealPlan {
        planner.makePlan(options: MealPlanOptions(days: 2, mealTimes: [.kahvalti, .aksam]), seed: 4, createdAt: shoppingDate)
    }

    private func id(_ plan: MealPlan, _ day: Int, _ time: MealPlanTime) -> String {
        plan.slot(MealPlanSlotKey(day: day, time: time))?.recipeId ?? ""
    }

    @Test func requestCarriesThePlanAndUniqueCandidates() {
        let request = planner.aiRequest(for: basePlan)
        #expect(Set(basePlan.recipeIds).isSubset(of: request.candidateIds))
        #expect(request.candidates.count == request.candidateIds.count)
        #expect(!request.candidateIds.contains("tatli-0"))
        #expect(request.days.count == 2)
        #expect(planner.aiRequest(for: basePlan, maxCandidates: 3).candidates.count == 4)
    }

    @Test func appliesAValidSwapWithReasons() throws {
        let plan = basePlan
        let request = planner.aiRequest(for: plan)
        let response = MealPlanAIResponse(days: [
            .init(day: 0, reason: "  Hafif başla,\nakşam doyur.  ", slots: [.init(meal: "aksam", recipeId: id(plan, 1, .aksam))]),
            .init(day: 1, reason: nil, slots: [.init(meal: "Akşam", recipeId: id(plan, 0, .aksam))])
        ])
        let refined = try MealPlanRefinement.apply(response, to: plan, request: request, recipes: recipes, allergies: [])
        #expect(refined.isAIRefined)
        #expect(id(refined, 0, .aksam) == id(plan, 1, .aksam))
        #expect(id(refined, 1, .aksam) == id(plan, 0, .aksam))
        #expect(id(refined, 0, .kahvalti) == id(plan, 0, .kahvalti))
        #expect(refined.days[0].note == "Hafif başla, akşam doyur.")
        #expect(refined.days[1].note == nil)
    }

    @Test func rejectsInventedOrUnlistedRecipes() {
        let plan = basePlan
        let request = planner.aiRequest(for: plan)
        for bad in ["uydurma-tarif", "tatli-0"] {
            let response = MealPlanAIResponse(days: [.init(day: 0, reason: nil, slots: [.init(meal: "aksam", recipeId: bad)])])
            #expect(throws: MealPlanRefinementError.unknownRecipe(bad)) {
                try MealPlanRefinement.apply(response, to: plan, request: request, recipes: recipes, allergies: [])
            }
        }
    }

    @Test func rejectsUnsuitableDuplicateLockedAndOutOfRangeAnswers() {
        let plan = basePlan
        let request = planner.aiRequest(for: plan)
        let breakfastId = id(plan, 0, .kahvalti)
        let unsuitable = MealPlanAIResponse(days: [.init(day: 0, reason: nil, slots: [.init(meal: "aksam", recipeId: breakfastId)])])
        #expect(throws: MealPlanRefinementError.unsuitableRecipe(breakfastId)) {
            try MealPlanRefinement.apply(unsuitable, to: plan, request: request, recipes: recipes, allergies: [])
        }
        let dinnerId = id(plan, 1, .aksam)
        let duplicate = MealPlanAIResponse(days: [.init(day: 0, reason: nil, slots: [.init(meal: "aksam", recipeId: dinnerId)])])
        #expect(throws: MealPlanRefinementError.duplicateRecipe(dinnerId)) {
            try MealPlanRefinement.apply(duplicate, to: plan, request: request, recipes: recipes, allergies: [])
        }
        let key = MealPlanSlotKey(day: 0, time: .aksam)
        let locked = plan.togglingLock(key)
        let swapLocked = MealPlanAIResponse(days: [
            .init(day: 0, reason: nil, slots: [.init(meal: "aksam", recipeId: dinnerId)]),
            .init(day: 1, reason: nil, slots: [.init(meal: "aksam", recipeId: id(plan, 0, .aksam))])
        ])
        #expect(throws: MealPlanRefinementError.lockedSlotChanged(key.id)) {
            try MealPlanRefinement.apply(swapLocked, to: locked, request: request, recipes: recipes, allergies: [])
        }
        let farDay = MealPlanAIResponse(days: [.init(day: 9, reason: "x", slots: [])])
        #expect(throws: MealPlanRefinementError.invalidDay(9)) {
            try MealPlanRefinement.apply(farDay, to: plan, request: request, recipes: recipes, allergies: [])
        }
        let lunch = MealPlanAIResponse(days: [.init(day: 0, reason: nil, slots: [.init(meal: "ogle", recipeId: dinnerId)])])
        #expect(throws: MealPlanRefinementError.invalidMeal("ogle")) {
            try MealPlanRefinement.apply(lunch, to: plan, request: request, recipes: recipes, allergies: [])
        }
        #expect(throws: MealPlanRefinementError.empty) {
            try MealPlanRefinement.apply(MealPlanAIResponse(days: []), to: plan, request: request, recipes: recipes, allergies: [])
        }
    }

    @Test func rejectsRecipesUnsafeForTheUser() throws {
        let plan = basePlan
        let request = planner.aiRequest(for: plan, maxCandidates: 40)
        try #require(request.candidateIds.contains("sutlu-ana"))
        let otherDinner = id(plan, 1, .aksam) == "sutlu-ana" ? (0, MealPlanTime.aksam) : (1, MealPlanTime.aksam)
        let response = MealPlanAIResponse(days: [
            .init(day: otherDinner.0, reason: nil, slots: [.init(meal: "aksam", recipeId: "sutlu-ana")])
        ])
        #expect(throws: MealPlanRefinementError.unsafeRecipe("sutlu-ana")) {
            try MealPlanRefinement.apply(response, to: plan, request: request, recipes: recipes, allergies: [.sut])
        }
    }

    @Test func parsesFencedAnswers() throws {
        let text = """
        İşte plan:
        ```json
        {"days":[{"day":0,"reason":"Dengeli","slots":[{"meal":"aksam","recipeId":"ana-1"}]}]}
        ```
        """
        let response = try MealPlanRefinement.parse(text)
        #expect(response.days.first?.slots.first?.recipeId == "ana-1")
        #expect(throws: MealPlanRefinementError.invalidJSON) { try MealPlanRefinement.parse("tamam") }
        #expect(throws: MealPlanRefinementError.invalidJSON) { try MealPlanRefinement.parse(#"{"gunler":[]}"#) }
    }

    @Test func reasonsAreOneShortLine() {
        let long = String(repeating: "a", count: 300)
        #expect(MealPlanRefinement.cleanedReason(long)?.count == MealPlanRefinement.maxReasonLength)
        #expect(MealPlanRefinement.cleanedReason("   ") == nil)
        #expect(MealPlanRefinement.cleanedReason(nil) == nil)
    }
}
