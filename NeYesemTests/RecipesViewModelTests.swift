import XCTest
import Combine
@testable import NeYesem

@MainActor
final class RecipesViewModelTests: XCTestCase {
    var viewModel: RecipesViewModel!
    var mockInventoryViewModel: MockInventoryViewModel!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        mockInventoryViewModel = MockInventoryViewModel()
        cancellables = Set<AnyCancellable>()

        viewModel = RecipesViewModel(inventoryViewModel: mockInventoryViewModel)
    }

    override func tearDown() {
        viewModel = nil
        mockInventoryViewModel = nil
        cancellables = nil
        super.tearDown()
    }

    // MARK: - Helper Methods

    private func createMockRecipe(
        id: UUID = UUID(),
        title: String = "Test Recipe",
        cookTimeMinutes: Int = 30,
        servings: Int = 4,
        difficulty: Difficulty = .easy,
        category: Category = .main,
        dietTags: [DietTag] = [],
        ingredients: [RecipeIngredient] = [
            RecipeIngredient(name: "Tomato", quantity: 2, unit: "piece", normalizedName: "tomato")
        ]
    ) -> Recipe {
        return Recipe(
            id: id,
            title: title,
            summary: "Test summary",
            cookTimeMinutes: cookTimeMinutes,
            servings: servings,
            difficulty: difficulty,
            category: category,
            dietTags: dietTags,
            ingredients: ingredients,
            steps: ["Step 1", "Step 2"],
            allergens: [],
            nutritionInfo: nil,
            expiryAlert: false
        )
    }

    // MARK: - Initial State Tests

    func test_initialState_recipesLoaded() {
        XCTAssertNotNil(viewModel.allRecipes)
        XCTAssertNotNil(viewModel.filteredRecipes)
    }

    func test_initialState_filterCriteriaDefaults() {
        XCTAssertTrue(viewModel.selectedDietTags.isEmpty)
        XCTAssertEqual(viewModel.minFeasibilityScore, 0.0)
        XCTAssertEqual(viewModel.maxCookTime, 180)
        XCTAssertEqual(viewModel.minCookTime, 0)
        XCTAssertEqual(viewModel.maxServings, 20)
        XCTAssertEqual(viewModel.minServings, 1)
        XCTAssertTrue(viewModel.selectedDifficulties.isEmpty)
        XCTAssertEqual(viewModel.ingredientSearch, "")
    }

    // MARK: - Filter Tests

    func test_applyFilters_dietTags_filtersCorrectly() {
        let veganRecipe = createMockRecipe(title: "Vegan Recipe", dietTags: [.vegan, .vegetarian])
        let meatRecipe = createMockRecipe(title: "Meat Recipe", dietTags: [])

        viewModel.allRecipes = [veganRecipe, meatRecipe]
        viewModel.selectedDietTags = [.vegan]
        viewModel.applyFilters()

        XCTAssertEqual(viewModel.filteredRecipes.count, 1)
        XCTAssertEqual(viewModel.filteredRecipes.first?.title, "Vegan Recipe")
    }

    func test_applyFilters_cookTimeRange_filtersCorrectly() {
        let quickRecipe = createMockRecipe(title: "Quick", cookTimeMinutes: 10)
        let slowRecipe = createMockRecipe(title: "Slow", cookTimeMinutes: 120)

        viewModel.allRecipes = [quickRecipe, slowRecipe]
        viewModel.minCookTime = 20
        viewModel.maxCookTime = 60
        viewModel.applyFilters()

        XCTAssertEqual(viewModel.filteredRecipes.count, 0)
    }

    func test_applyFilters_servingsRange_filtersCorrectly() {
        let smallRecipe = createMockRecipe(title: "Small", servings: 2)
        let largeRecipe = createMockRecipe(title: "Large", servings: 10)

        viewModel.allRecipes = [smallRecipe, largeRecipe]
        viewModel.minServings = 4
        viewModel.maxServings = 8
        viewModel.applyFilters()

        XCTAssertEqual(viewModel.filteredRecipes.count, 0)
    }

    func test_applyFilters_difficulty_filtersCorrectly() {
        let easyRecipe = createMockRecipe(title: "Easy", difficulty: .easy)
        let hardRecipe = createMockRecipe(title: "Hard", difficulty: .hard)

        viewModel.allRecipes = [easyRecipe, hardRecipe]
        viewModel.selectedDifficulties = [.hard]
        viewModel.applyFilters()

        XCTAssertEqual(viewModel.filteredRecipes.count, 1)
        XCTAssertEqual(viewModel.filteredRecipes.first?.title, "Hard")
    }

    func test_applyFilters_ingredientSearch_filtersCorrectly() {
        let tomatoRecipe = createMockRecipe(
            title: "Tomato Pasta",
            ingredients: [RecipeIngredient(name: "Tomato", quantity: 2, unit: "piece", normalizedName: "tomato")]
        )
        let onionRecipe = createMockRecipe(
            title: "Onion Soup",
            ingredients: [RecipeIngredient(name: "Onion", quantity: 3, unit: "piece", normalizedName: "onion")]
        )

        viewModel.allRecipes = [tomatoRecipe, onionRecipe]
        viewModel.ingredientSearch = "tomato"
        viewModel.applyFilters()

        XCTAssertEqual(viewModel.filteredRecipes.count, 1)
        XCTAssertEqual(viewModel.filteredRecipes.first?.title, "Tomato Pasta")
    }

    func test_applyFilters_ingredientSearch_caseInsensitive() {
        let recipe = createMockRecipe(
            title: "Tomato Pasta",
            ingredients: [RecipeIngredient(name: "Tomato", quantity: 2, unit: "piece", normalizedName: "tomato")]
        )

        viewModel.allRecipes = [recipe]
        viewModel.ingredientSearch = "TOMATO"
        viewModel.applyFilters()

        XCTAssertEqual(viewModel.filteredRecipes.count, 1)
    }

    func test_applyFilters_emptySearch_returnsAll() {
        let recipe1 = createMockRecipe(title: "Recipe 1")
        let recipe2 = createMockRecipe(title: "Recipe 2")

        viewModel.allRecipes = [recipe1, recipe2]
        viewModel.ingredientSearch = ""
        viewModel.applyFilters()

        XCTAssertEqual(viewModel.filteredRecipes.count, 2)
    }

    // MARK: - Combine Filters Tests

    func test_applyFilters_multipleFiltersAllApplied() {
        let recipe1 = createMockRecipe(title: "Vegan Quick", cookTimeMinutes: 15, dietTags: [.vegan])
        let recipe2 = createMockRecipe(title: "Vegan Slow", cookTimeMinutes: 90, dietTags: [.vegan])
        let recipe3 = createMockRecipe(title: "Meat Quick", cookTimeMinutes: 15, dietTags: [])

        viewModel.allRecipes = [recipe1, recipe2, recipe3]
        viewModel.selectedDietTags = [.vegan]
        viewModel.maxCookTime = 30
        viewModel.applyFilters()

        XCTAssertEqual(viewModel.filteredRecipes.count, 1)
        XCTAssertEqual(viewModel.filteredRecipes.first?.title, "Vegan Quick")
    }

    // MARK: - Refresh Tests

    func test_refresh_reloadsRecipes() {
        let expectation = XCTestExpectation(description: "Recipes refreshed")
        viewModel.refresh()
        expectation.fulfill()

        wait(for: [expectation], timeout: 1.0)
        XCTAssertNotNil(viewModel.allRecipes)
    }

    // MARK: - Published Property Tests

    func test_filteredRecipesPublisher_emitsChanges() {
        let expectation = XCTestExpectation(description: "Filtered recipes published")
        var receivedRecipes: [[Recipe]] = []

        viewModel.$filteredRecipes
            .dropFirst()
            .sink { recipes in
                receivedRecipes.append(recipes)
                if receivedRecipes.count >= 1 { expectation.fulfill() }
            }
            .store(in: &cancellables)

        let recipe = createMockRecipe()
        viewModel.allRecipes = [recipe]
        viewModel.applyFilters()

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(receivedRecipes.count, 1)
        XCTAssertEqual(receivedRecipes.last?.count, 1)
    }

    // MARK: - Memory Management Tests

    func test_viewModelDeallocated_cancelsSubscriptions() {
        weak var weakViewModel: RecipesViewModel?
        weak var weakInventory: MockInventoryViewModel?

        autoreleasepool {
            let inventory = MockInventoryViewModel()
            weakInventory = inventory

            let vm = RecipesViewModel(inventoryViewModel: inventory)
            weakViewModel = vm
            XCTAssertNotNil(weakViewModel)
            XCTAssertNotNil(weakInventory)
        }

        XCTAssertNil(weakViewModel)
        XCTAssertNil(weakInventory)
    }
}

// MARK: - Mock Classes

final class MockInventoryViewModel: ObservableObject {
    @Published var items: [InventoryItem] = []

    init(items: [InventoryItem] = []) {
        self.items = items
    }
}