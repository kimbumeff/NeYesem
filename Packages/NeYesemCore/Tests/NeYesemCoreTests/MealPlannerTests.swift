import Foundation
import Testing
@testable import NeYesemCore

private let planDate = Date(timeIntervalSince1970: 1_800_000_000)

private func meal(
    _ id: String,
    _ category: RecipeCategory,
    kcal: Int? = 500,
    occasions: [RecipeOccasion] = [],
    tags: [DietaryTag] = [],
    servings: Int = 2,
    _ ingredients: [RecipeIngredient] = [RecipeIngredient(name: "tuz")]
) -> Recipe {
    Recipe(
        id: id,
        title: id.capitalized,
        summary: "",
        category: category,
        cookingTimeMinutes: 20,
        difficulty: .easy,
        servings: servings,
        dietaryTags: tags,
        ingredients: ingredients,
        steps: [RecipeStep(instruction: "Pişir.")],
        nutrition: kcal.map { Nutrition(kcal: $0, protein: 10, carbs: 10, fat: 10) },
        occasions: occasions
    )
}

private func pantryItem(_ name: String) -> InventoryItem {
    InventoryItem(
        normalizedName: name, displayName: name, quantity: nil, unit: nil,
        category: .diger, source: .manual, createdAt: planDate, updatedAt: planDate
    )
}

/// 10 breakfasts, 12 main dishes, 6 soups, 6 salads, 6 pastas: enough for a full week.
private func weekCatalog() -> [Recipe] {
    let groups: [(String, RecipeCategory, Int, Int)] = [
        ("kahvalti", .kahvalti, 10, 350), ("ana", .anaYemek, 12, 600), ("corba", .corba, 6, 250),
        ("salata", .salata, 6, 200), ("makarna", .makarna, 6, 550)
    ]
    var recipes: [Recipe] = []
    for (prefix, category, count, baseKcal) in groups {
        for index in 0..<count {
            recipes.append(meal("\(prefix)-\(index)", category, kcal: baseKcal + index * 10))
        }
    }
    return recipes + [meal("tatli-0", .tatli), meal("icecek-0", .icecek)]
}

private func planner(
    _ recipes: [Recipe],
    pantry: [String] = [],
    preferences: UserPreferences = .empty
) -> MealPlanner {
    MealPlanner(recipes: recipes, pantry: pantry.map(pantryItem), preferences: preferences)
}

private func categories(_ plan: MealPlan, _ recipes: [Recipe]) -> [RecipeCategory?] {
    let byId = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
    return plan.slots.map { $0.recipeId.flatMap { byId[$0]?.category } }
}

private func longestRun(_ sequence: [RecipeCategory?]) -> Int {
    var best = 0
    var run = 0
    var previous: RecipeCategory?
    for category in sequence {
        if let category, category == previous { run += 1 } else { run = category == nil ? 0 : 1 }
        previous = category
        best = max(best, run)
    }
    return best
}

struct MealPlannerGenerationTests {
    @Test func sameSeedGivesSamePlan() {
        let subject = planner(weekCatalog())
        let first = subject.makePlan(options: .standard, seed: 42, createdAt: planDate)
        let second = subject.makePlan(options: .standard, seed: 42, createdAt: planDate)
        #expect(first == second)
    }

    @Test func differentSeedsVaryThePlan() {
        let subject = planner(weekCatalog())
        let plans = (1...5).map { subject.makePlan(options: .standard, seed: UInt64($0), createdAt: planDate).recipeIds }
        #expect(Set(plans).count > 1)
    }

    @Test func fillsEverySlotWithoutRepeats() {
        let plan = planner(weekCatalog()).makePlan(options: .standard, seed: 7, createdAt: planDate)
        #expect(plan.days.count == 7)
        #expect(plan.slots.count == 21)
        #expect(plan.recipeIds.count == 21)
        #expect(Set(plan.recipeIds).count == 21)
    }

    @Test func mealsGetSuitableCategories() {
        let recipes = weekCatalog()
        let plan = planner(recipes).makePlan(options: .standard, seed: 3, createdAt: planDate)
        let byId = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
        for slot in plan.slots {
            let category = slot.recipeId.flatMap { byId[$0]?.category }
            #expect(category != nil)
            if let category {
                #expect(slot.key.time.preferredCategories.contains(category))
            }
        }
    }

    @Test func neverMoreThanTwoOfACategoryInARow() {
        let recipes = weekCatalog()
        let options = MealPlanOptions(days: 7, mealTimes: [.aksam])
        for seed in 1...20 {
            let plan = planner(recipes).makePlan(options: options, seed: UInt64(seed), createdAt: planDate)
            #expect(longestRun(categories(plan, recipes)) <= 2)
        }
    }

    @Test func runRuleIsRelaxedWhenNothingElseFits() {
        let recipes: [Recipe] = (0..<5).map { meal("kahvalti-\($0)", .kahvalti) }
        let plan = planner(recipes).makePlan(options: MealPlanOptions(days: 5, mealTimes: [.kahvalti]), seed: 1, createdAt: planDate)
        #expect(plan.recipeIds.count == 5)
    }

    @Test func runsOutGracefullyWithEmptySlots() {
        let recipes = [meal("kahvalti-0", .kahvalti), meal("ana-0", .anaYemek)]
        let plan = planner(recipes).makePlan(options: .standard, seed: 1, createdAt: planDate)
        #expect(plan.recipeIds.count == 2)
        #expect(plan.slots.filter { $0.recipeId == nil }.count == 19)
        #expect(plan.slots.allSatisfy { $0.recipeId != nil || !$0.isLocked })
    }

    @Test func emptyPoolGivesEmptyPlan() {
        let plan = planner([]).makePlan(options: .standard, seed: 1, createdAt: planDate)
        #expect(plan.isEmpty)
        #expect(plan.slots.count == 21)
    }

    @Test func breakfastFallsBackOnlyWhenNoBreakfastIsLeft() {
        let recipes = [meal("kahvalti-0", .kahvalti), meal("salata-0", .salata), meal("ana-0", .anaYemek)]
        let plan = planner(recipes).makePlan(options: MealPlanOptions(days: 2, mealTimes: [.kahvalti]), seed: 9, createdAt: planDate)
        #expect(plan.recipeIds == ["kahvalti-0", "salata-0"])
    }
}

struct MealPlannerPreferenceTests {
    @Test func allergiesAreNeverPlanned() {
        let milky = meal("sutlu-ana", .anaYemek, [RecipeIngredient(name: "süt")])
        let recipes = weekCatalog() + [milky]
        let preferences = UserPreferences(allergies: [.sut])
        for seed in 1...10 {
            let plan = planner(recipes, preferences: preferences)
                .makePlan(options: .standard, seed: UInt64(seed), createdAt: planDate)
            #expect(!plan.recipeIds.contains("sutlu-ana"))
        }
    }

    @Test func dislikesAreLeftOutWhenAsked() {
        let onion = meal("sogan-ana", .anaYemek, [RecipeIngredient(name: "soğan")])
        let subject = planner([onion], preferences: UserPreferences(dislikedIngredients: ["soğan"]))
        let excluded = subject.makePlan(options: MealPlanOptions(days: 1, mealTimes: [.aksam]), seed: 1, createdAt: planDate)
        #expect(excluded.isEmpty)
        let allowed = subject.makePlan(
            options: MealPlanOptions(days: 1, mealTimes: [.aksam], excludeDisliked: false), seed: 1, createdAt: planDate
        )
        #expect(allowed.recipeIds == ["sogan-ana"])
    }

    @Test func budgetFriendlyPrefersBudgetRecipes() {
        let recipes: [Recipe] = (0..<4).map { meal("pahali-\($0)", .anaYemek, kcal: 650) }
            + [meal("ucuz-0", .anaYemek, kcal: 650, occasions: [.butce]),
               meal("ucuz-1", .anaYemek, kcal: 650, tags: [.ekonomik])]
        let options = MealPlanOptions(days: 2, mealTimes: [.aksam], budgetFriendly: true)
        for seed in 1...10 {
            let plan = planner(recipes).makePlan(options: options, seed: UInt64(seed), createdAt: planDate)
            #expect(Set(plan.recipeIds) == ["ucuz-0", "ucuz-1"])
        }
    }

    @Test func lightPrefersLightRecipes() {
        let recipes = [meal("agir", .anaYemek, kcal: 520), meal("hafif", .anaYemek, kcal: 520, occasions: [.hafif])]
        let options = MealPlanOptions(days: 1, mealTimes: [.aksam], light: true)
        for seed in 1...10 {
            let plan = planner(recipes).makePlan(options: options, seed: UInt64(seed), createdAt: planDate)
            #expect(plan.recipeIds == ["hafif"])
        }
    }

    @Test func pantryPreferenceMinimizesMissingIngredients() {
        let ready = meal("hazir", .anaYemek, [RecipeIngredient(name: "domates"), RecipeIngredient(name: "yumurta")])
        let needy = meal("eksik", .anaYemek, [RecipeIngredient(name: "kuzu eti"), RecipeIngredient(name: "enginar")])
        let options = MealPlanOptions(days: 1, mealTimes: [.aksam])
        for seed in 1...10 {
            let plan = planner([needy, ready], pantry: ["domates", "yumurta"])
                .makePlan(options: options, seed: UInt64(seed), createdAt: planDate)
            #expect(plan.recipeIds == ["hazir"])
        }
    }

    @Test func caloriesStayCloseToTheMealTarget() {
        let recipes = [meal("dev", .anaYemek, kcal: 1400), meal("dengeli", .anaYemek, kcal: 650)]
        for seed in 1...10 {
            let plan = planner(recipes).makePlan(
                options: MealPlanOptions(days: 1, mealTimes: [.aksam]), seed: UInt64(seed), createdAt: planDate
            )
            #expect(plan.recipeIds == ["dengeli"])
        }
    }

    @Test func lightLowersTheCalorieTarget() {
        let options = MealPlanOptions(light: true)
        #expect(options.kcalTarget(for: .aksam) == 520)
        #expect(MealPlanOptions().kcalTarget(for: .aksam) == 650)
    }
}

struct MealPlannerEditingTests {
    @Test func lockedSlotsSurviveRegeneration() throws {
        let subject = planner(weekCatalog())
        let plan = subject.makePlan(options: .standard, seed: 1, createdAt: planDate)
        let key = MealPlanSlotKey(day: 2, time: .aksam)
        let lockedId = try #require(plan.slot(key)?.recipeId)
        let locked = plan.togglingLock(key)
        for seed in 2...8 {
            let next = subject.regenerating(locked, seed: UInt64(seed))
            #expect(next.slot(key)?.recipeId == lockedId)
            #expect(next.slot(key)?.isLocked == true)
            #expect(next.recipeIds.filter { $0 == lockedId }.count == 1)
        }
    }

    @Test func unsafeLockIsDroppedAfterAllergyChange() throws {
        let milky = meal("sutlu-kahvalti", .kahvalti, [RecipeIngredient(name: "süt")])
        let recipes = [milky, meal("kahvalti-1", .kahvalti)]
        let options = MealPlanOptions(days: 1, mealTimes: [.kahvalti])
        let base = planner(recipes).makePlan(options: options, seed: 1, createdAt: planDate)
        let key = MealPlanSlotKey(day: 0, time: .kahvalti)
        let locked = base.replacing(key, recipeId: "sutlu-kahvalti").togglingLock(key)
        let next = planner(recipes, preferences: UserPreferences(allergies: [.sut])).regenerating(locked, seed: 2)
        #expect(next.slot(key)?.recipeId == "kahvalti-1")
    }

    @Test func swapPicksAnUnusedSuitableRecipe() throws {
        let recipes = weekCatalog()
        let subject = planner(recipes)
        let plan = subject.makePlan(options: .standard, seed: 5, createdAt: planDate)
        let key = MealPlanSlotKey(day: 0, time: .kahvalti)
        let before = try #require(plan.slot(key)?.recipeId)
        let swapped = try #require(subject.swapping(key, in: plan))
        let after = try #require(swapped.slot(key)?.recipeId)
        #expect(after != before)
        #expect(after.hasPrefix("kahvalti-"))
        #expect(Set(swapped.recipeIds).count == swapped.recipeIds.count)
        #expect(longestRun(categories(swapped, recipes)) <= 2)
    }

    @Test func swapSkipsRejectedRecipesAndStopsWhenNoneLeft() {
        let recipes = [meal("kahvalti-0", .kahvalti), meal("kahvalti-1", .kahvalti), meal("kahvalti-2", .kahvalti)]
        let subject = planner(recipes)
        let plan = subject.makePlan(options: MealPlanOptions(days: 1, mealTimes: [.kahvalti]), seed: 1, createdAt: planDate)
        let key = MealPlanSlotKey(day: 0, time: .kahvalti)
        let first = plan.slot(key)?.recipeId ?? ""
        let others = Set(recipes.map(\.id)).subtracting([first])
        let second = subject.swapping(key, in: plan)?.slot(key)?.recipeId ?? ""
        #expect(others.contains(second))
        let third = subject.swapping(key, in: plan, skipping: [second])?.slot(key)?.recipeId
        #expect(third == others.subtracting([second]).first)
        #expect(subject.swapping(key, in: plan, skipping: others) == nil)
    }

    @Test func lockedSlotsCannotBeSwapped() {
        let subject = planner(weekCatalog())
        let key = MealPlanSlotKey(day: 0, time: .ogle)
        let plan = subject.makePlan(options: .standard, seed: 1, createdAt: planDate).togglingLock(key)
        #expect(subject.swapping(key, in: plan) == nil)
    }

    @Test func breaksRunLooksAtBothNeighbours() {
        let sequence: [RecipeCategory?] = [.anaYemek, nil, .anaYemek]
        #expect(MealPlanner.breaksRun(sequence, at: 1, with: .anaYemek))
        #expect(!MealPlanner.breaksRun(sequence, at: 1, with: .corba))
        #expect(!MealPlanner.breaksRun([.corba, .anaYemek], at: 2, with: .anaYemek))
        #expect(MealPlanner.breaksRun([.anaYemek, .anaYemek], at: 2, with: .anaYemek))
    }

    @Test func dayCaloriesSumKnownValues() {
        let recipes = [meal("kahvalti-0", .kahvalti, kcal: 400), meal("ana-0", .anaYemek, kcal: 700)]
        let plan = planner(recipes).makePlan(options: MealPlanOptions(days: 1), seed: 1, createdAt: planDate)
        let byId = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
        #expect(plan.kcal(ofDay: 0, recipes: byId) == 1100)
        #expect(plan.kcal(ofDay: 3, recipes: byId) == nil)
    }
}

struct MealPlanOptionsTests {
    @Test func clampsAndSortsOnInit() {
        let options = MealPlanOptions(days: 12, mealTimes: [.aksam, .kahvalti, .aksam], servings: 0)
        #expect(options.days == 7)
        #expect(options.mealTimes == [.kahvalti, .aksam])
        #expect(options.servings == 1)
        #expect(MealPlanOptions(days: 0).days == 1)
    }

    @Test func togglingMealTimes() {
        let options = MealPlanOptions().toggling(.ogle)
        #expect(options.mealTimes == [.kahvalti, .aksam])
        #expect(options.toggling(.ogle).mealTimes == MealPlanTime.allCases)
    }

    @Test func roundTripsThroughJSONAndToleratesUnknownValues() throws {
        let options = MealPlanOptions(days: 3, mealTimes: [.ogle], servings: 4, budgetFriendly: true, light: true)
        let data = try JSONEncoder().encode(options)
        #expect(try JSONDecoder().decode(MealPlanOptions.self, from: data) == options)
        let newer = Data(#"{"days":40,"mealTimes":["aksam","gece"],"servings":3}"#.utf8)
        let decoded = try JSONDecoder().decode(MealPlanOptions.self, from: newer)
        #expect(decoded.days == 7)
        #expect(decoded.mealTimes == [.aksam])
        #expect(decoded.preferPantry)
    }

    @Test func planRoundTripsThroughJSON() throws {
        let plan = planner(weekCatalog()).makePlan(options: .standard, seed: 11, createdAt: planDate)
            .togglingLock(MealPlanSlotKey(day: 1, time: .aksam))
        let data = try JSONEncoder().encode(plan)
        #expect(try JSONDecoder().decode(MealPlan.self, from: data) == plan)
    }

    @Test func lenientMealTimeParsing() {
        #expect(MealPlanTime(lenient: "aksam") == .aksam)
        #expect(MealPlanTime(lenient: "Öğle") == .ogle)
        #expect(MealPlanTime(lenient: "Kahvaltı") == .kahvalti)
        #expect(MealPlanTime(lenient: "akşam yemeği") == .aksam)
        #expect(MealPlanTime(lenient: "gece") == nil)
    }

    @Test func seededRandomIsReproducible() {
        var first = MealPlanRandom(seed: 99)
        var second = MealPlanRandom(seed: 99)
        let a = (0..<5).map { _ in first.next() }
        let b = (0..<5).map { _ in second.next() }
        #expect(a == b)
        #expect(Set(a).count == 5)
    }
}

struct MealPlanBundledCatalogTests {
    @Test func fullWeekFromTheBundledCatalog() throws {
        let recipes = try RecipeCatalog.loadBundled()
        let subject = planner(recipes, pantry: ["yumurta", "domates", "soğan"], preferences: UserPreferences(allergies: [.gluten]))
        for seed in [1, 2, 3] as [UInt64] {
            let plan = subject.makePlan(options: MealPlanOptions(budgetFriendly: true), seed: seed, createdAt: planDate)
            #expect(plan.recipeIds.count == 21)
            #expect(Set(plan.recipeIds).count == 21)
            #expect(longestRun(categories(plan, recipes)) <= 2)
            let byId = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
            #expect(plan.recipeIds.allSatisfy { id in byId[id].map { AllergyGuard.isSafe($0, for: [.gluten]) } == true })
        }
    }
}
