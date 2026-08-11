import XCTest
import Combine
import FirebaseAuth
import FirebaseFunctions
import FirebaseFirestore
@testable import NeYesem

@MainActor
final class AIChefViewModelTests: XCTestCase {
    var viewModel: AIChefViewModel!
    var mockAuthManager: AuthManager!
    var mockInventoryViewModel: MockInventoryViewModel!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        mockAuthManager = AuthManager.shared
        mockInventoryViewModel = MockInventoryViewModel()
        cancellables = Set<AnyCancellable>()

        viewModel = AIChefViewModel()
        viewModel.setDependencies(authManager: mockAuthManager, inventoryViewModel: mockInventoryViewModel)
    }

    override func tearDown() {
        viewModel = nil
        mockAuthManager = nil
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
        category: Category = .main
    ) -> Recipe {
        return Recipe(
            id: id,
            title: title,
            summary: "Test summary",
            cookTimeMinutes: cookTimeMinutes,
            servings: servings,
            difficulty: difficulty,
            category: category,
            dietTags: [],
            ingredients: [
                RecipeIngredient(name: "Tomato", quantity: 2, unit: "piece", normalizedName: "tomato"),
                RecipeIngredient(name: "Onion", quantity: 1, unit: "piece", normalizedName: "onion")
            ],
            steps: ["Step 1", "Step 2"],
            allergens: [],
            nutritionInfo: nil,
            expiryAlert: false
        )
    }

    private func setMockAuthUser(uid: String = "user123", email: String = "test@example.com") {
        let mockUser = MockFirebaseUser(uid: uid, email: email)
        mockAuthManager.currentUser = mockUser
        mockAuthManager.isSignedIn = true
    }

    private func createMockInventoryItems() -> [InventoryItem] {
        return [
            InventoryItem(
                id: UUID(),
                displayName: "Tomato",
                normalizedName: "tomato",
                quantity: 3,
                unit: "piece",
                category: "Vegetables",
                brand: nil,
                source: .manual,
                ownerType: .user,
                ownerId: "user123",
                createdBy: "test@example.com",
                createdAt: Date(),
                updatedAt: Date(),
                documentID: nil,
                barcode: nil,
                storageLocation: .pantry,
                nutritionalScore: nil,
                expiryDate: Date().addingTimeInterval(86400 * 3)
            ),
            InventoryItem(
                id: UUID(),
                displayName: "Onion",
                normalizedName: "onion",
                quantity: 2,
                unit: "piece",
                category: "Vegetables",
                brand: nil,
                source: .manual,
                ownerType: .user,
                ownerId: "user123",
                createdBy: "test@example.com",
                createdAt: Date(),
                updatedAt: Date(),
                documentID: nil,
                barcode: nil,
                storageLocation: .pantry,
                nutritionalScore: nil,
                expiryDate: Date().addingTimeInterval(86400 * 5)
            )
        ]
    }

    // MARK: - Initial State Tests

    func test_initialState_generatedRecipeNil() {
        XCTAssertNil(viewModel.generatedRecipe, "Generated recipe should be nil initially")
    }

    func test_initialState_isGeneratingFalse() {
        XCTAssertFalse(viewModel.isGenerating, "isGenerating should be false initially")
    }

    func test_initialState_errorMessageNil() {
        XCTAssertNil(viewModel.errorMessage, "Error message should be nil initially")
    }

    func test_initialState_customQueryEmpty() {
        XCTAssertEqual(viewModel.customQuery, "", "Custom query should be empty initially")
    }

    func test_initialState_preferencesDefault() {
        XCTAssertTrue(viewModel.preferences.dietaryPreferences.isEmpty)
        XCTAssertTrue(viewModel.preferences.dislikedIngredients.isEmpty)
        XCTAssertTrue(viewModel.preferences.allergies.isEmpty)
    }

    // MARK: - Generate Recipe Tests

    func test_generateRecipe_emptyQuery_showsError() {
        viewModel.customQuery = ""
        viewModel.generateRecipe(query: "")

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("sorgu girin") == true)
        XCTAssertFalse(viewModel.isGenerating)
    }

    func test_generateRecipe_whitespaceQuery_showsError() {
        viewModel.customQuery = "   "
        viewModel.generateRecipe(query: "   ")

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isGenerating)
    }

    func test_generateRecipe_validQuery_setsIsGenerating() {
        setMockAuthUser()
        mockInventoryViewModel.items = createMockInventoryItems()

        viewModel.generateRecipe(query: "Tomato pasta recipe")

        XCTAssertTrue(viewModel.isGenerating)
        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - Save Recipe Tests

    func test_saveRecipe_noUser_showsError() {
        mockAuthManager.currentUser = nil
        mockAuthManager.isSignedIn = false
        let recipe = createMockRecipe()

        viewModel.saveRecipe(recipe)

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("oturum açmamış") == true)
    }

    func test_saveRecipe_withUser_noImmediateError() {
        setMockAuthUser()
        let recipe = createMockRecipe()

        viewModel.saveRecipe(recipe)

        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - Preferences Tests

    func test_preferences_dietaryPreference_toggle() {
        viewModel.preferences.dietaryPreferences = []

        // Add
        viewModel.preferences.dietaryPreferences.append(.vegetarian)
        XCTAssertTrue(viewModel.preferences.dietaryPreferences.contains(.vegetarian))

        // Remove
        viewModel.preferences.dietaryPreferences.removeAll { $0 == .vegetarian }
        XCTAssertFalse(viewModel.preferences.dietaryPreferences.contains(.vegetarian))
    }

    func test_preferences_allergies_toggle() {
        viewModel.preferences.allergies = []

        // Add
        viewModel.preferences.allergies.append("nuts")
        XCTAssertTrue(viewModel.preferences.allergies.contains("nuts"))

        // Remove
        viewModel.preferences.allergies.removeAll { $0 == "nuts" }
        XCTAssertFalse(viewModel.preferences.allergies.contains("nuts"))
    }

    func test_preferences_dislikedIngredients_addAndRemove() {
        viewModel.preferences.dislikedIngredients = []

        viewModel.preferences.dislikedIngredients.append("mushroom")
        XCTAssertEqual(viewModel.preferences.dislikedIngredients.count, 1)

        viewModel.preferences.dislikedIngredients.removeAll { $0 == "mushroom" }
        XCTAssertEqual(viewModel.preferences.dislikedIngredients.count, 0)
    }

    // MARK: - Clear Error Tests

    func test_clearError_clearsErrorMessage() {
        viewModel.errorMessage = "Test error"

        viewModel.errorMessage = nil

        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - Memory Management Tests

    func test_viewModelDeallocated_cancelsSubscriptions() {
        weak var weakViewModel: AIChefViewModel?
        weak var weakAuth: AuthManager?
        weak var weakInventory: MockInventoryViewModel?

        autoreleasepool {
            let auth = AuthManager.shared
            let inventory = MockInventoryViewModel()
            weakAuth = auth
            weakInventory = inventory

            let vm = AIChefViewModel()
            vm.setDependencies(authManager: auth, inventoryViewModel: inventory)
            weakViewModel = vm
            XCTAssertNotNil(weakViewModel)
            XCTAssertNotNil(weakAuth)
            XCTAssertNotNil(weakInventory)
        }

        XCTAssertNil(weakViewModel)
        XCTAssertNil(weakAuth)
        XCTAssertNil(weakInventory)
    }

    // MARK: - Published Property Tests

    func test_generatedRecipePublisher_emitsChanges() {
        let expectation = XCTestExpectation(description: "Generated recipe published")
        var receivedRecipes: [Recipe?] = []

        viewModel.$generatedRecipe
            .dropFirst()
            .sink { recipe in
                receivedRecipes.append(recipe)
                if receivedRecipes.count >= 1 { expectation.fulfill() }
            }
            .store(in: &cancellables)

        let recipe = createMockRecipe()
        viewModel.generatedRecipe = recipe

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(receivedRecipes.count, 1)
        XCTAssertEqual(receivedRecipes.last??.id, recipe.id)
    }

    func test_isGeneratingPublisher_emitsChanges() {
        let expectation = XCTestExpectation(description: "IsGenerating published")
        var receivedValues: [Bool] = []

        viewModel.$isGenerating
            .dropFirst()
            .sink { value in
                receivedValues.append(value)
                if receivedValues.count >= 1 { expectation.fulfill() }
            }
            .store(in: &cancellables)

        viewModel.isGenerating = true

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(receivedValues.count, 1)
        XCTAssertTrue(receivedValues.last == true)
    }
}

// MARK: - Mock Classes

final class MockFirebaseUser: User {
    private let _uid: String
    private let _email: String?

    init(uid: String, email: String?) {
        self._uid = uid
        self._email = email
        super.init()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var uid: String { _uid }
    override var email: String? { _email }
}

final class MockInventoryViewModel: ObservableObject {
    @Published var items: [InventoryItem] = []

    init(items: [InventoryItem] = []) {
        self.items = items
    }
}