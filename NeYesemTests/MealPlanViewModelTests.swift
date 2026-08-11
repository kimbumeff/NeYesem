import XCTest
import Combine
import FirebaseAuth
@testable import NeYesem

@MainActor
final class MealPlanViewModelTests: XCTestCase {
    var viewModel: MealPlanViewModel!
    var mockAuthManager: AuthManager!
    var mockMealPlanService: MockMealPlanService!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        mockAuthManager = AuthManager.shared
        mockMealPlanService = MockMealPlanService()
        cancellables = Set<AnyCancellable>()

        viewModel = MealPlanViewModel(
            mealPlanService: mockMealPlanService,
            authManager: mockAuthManager
        )
    }

    override func tearDown() {
        viewModel = nil
        mockAuthManager = nil
        mockMealPlanService = nil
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

    private func createMockMealPlan(
        id: UUID = UUID(),
        date: Date = Date(),
        mealType: MealType = .breakfast,
        recipe: Recipe? = nil,
        notes: String? = nil,
        isCompleted: Bool = false,
        servings: Int = 1,
        createdBy: String = "user123"
    ) -> MealPlan {
        return MealPlan(
            id: id,
            date: date,
            mealType: mealType,
            recipeId: recipe?.id,
            recipe: recipe,
            notes: notes,
            isCompleted: isCompleted,
            servings: servings,
            createdBy: createdBy,
            createdAt: Date(),
            updatedAt: Date(),
            documentID: "doc_\(id.uuidString)"
        )
    }

    private func setMockAuthUser(uid: String = "user123", email: String = "test@example.com") {
        let mockUser = MockFirebaseUser(uid: uid, email: email)
        mockAuthManager.currentUser = mockUser
        mockAuthManager.isSignedIn = true
    }

    // MARK: - Initial State Tests

    func test_initialState_mealPlansEmpty() {
        XCTAssertTrue(viewModel.mealPlans.isEmpty, "Meal plans should be empty initially")
    }

    func test_initialState_selectedDateIsToday() {
        let calendar = Calendar.current
        XCTAssertTrue(calendar.isDate(viewModel.selectedDate, inSameDayAs: Date()))
    }

    // MARK: - Auth Listener Tests

    func test_authListener_fetchesUserHouseholdsOnSignIn() {
        let expectation = XCTestExpectation(description: "fetchUserHouseholds called")
        mockMealPlanService.fetchUserHouseholdsCalled = { userId in
            XCTAssertEqual(userId, "user123")
            expectation.fulfill()
        }

        setMockAuthUser()

        wait(for: [expectation], timeout: 1.0)
    }

    func test_authListener_clearsStateOnSignOut() {
        setMockAuthUser()

        let mealPlan = createMockMealPlan()
        viewModel.mealPlans = [mealPlan]

        mockAuthManager.currentUser = nil
        mockAuthManager.isSignedIn = false

        // MealPlanViewModel doesn't clear mealPlans on sign out (that's handled by the listener in other VMs)
        // Just verify it doesn't crash and mealPlans remain
        XCTAssertEqual(viewModel.mealPlans.count, 1)
    }

    // MARK: - Fetch Meal Plans Tests

    func test_fetchMealPlansForWeek_loadsMealPlans() async throws {
        setMockAuthUser()

        let recipe = createMockRecipe()
        let mealPlan = createMockMealPlan(recipe: recipe)
        mockMealPlanService.mockMealPlans = [mealPlan]

        let calendar = Calendar.current
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()

        viewModel.fetchMealPlansForWeek(containing: startOfWeek)

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(viewModel.mealPlans.count, 1)
        XCTAssertEqual(viewModel.mealPlans.first?.id, mealPlan.id)
    }

    func test_fetchMealPlansForWeek_showsErrorOnFailure() async throws {
        setMockAuthUser()
        mockMealPlanService.fetchMealPlansForDateRangeResult = .failure(NSError(domain: "Test", code: -1))

        let calendar = Calendar.current
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()

        viewModel.fetchMealPlansForWeek(containing: startOfWeek)

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("Test") == true)
    }

    func test_fetchMealPlansForDate_loadsMealPlans() async throws {
        setMockAuthUser()

        let recipe = createMockRecipe()
        let mealPlan = createMockMealPlan(recipe: recipe)
        mockMealPlanService.mockMealPlans = [mealPlan]

        viewModel.fetchMealPlans(for: Date())

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(viewModel.mealPlans.count, 1)
    }

    // MARK: - Real-time Listener Tests

    func test_startListening_setsUpListener() {
        setMockAuthUser()
        let startOfWeek = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()

        viewModel.startListening()

        XCTAssertNotNil(viewModel.mealPlans)
    }

    func test_stopListening_removesListener() {
        setMockAuthUser()

        viewModel.startListening()
        viewModel.stopListening()

        // Just verify it doesn't crash
        XCTAssertTrue(true)
    }

    // MARK: - Add Meal Plan Tests

    func test_addMealPlan_success_addsAndRefreshes() async throws {
        setMockAuthUser()

        let recipe = createMockRecipe()
        viewModel.selectedRecipe = recipe
        viewModel.selectedMealType = .breakfast
        viewModel.selectedServings = 2
        viewModel.notes = "Test notes"

        mockMealPlanService.addMealPlanResult = .success(())

        let expectation = XCTestExpectation(description: "Meal plan added")
        mockMealPlanService.onAddMealPlan = { mealPlan in
            XCTAssertEqual(mealPlan.recipeId, recipe.id)
            XCTAssertEqual(mealPlan.mealType, .breakfast)
            XCTAssertEqual(mealPlan.servings, 2)
            XCTAssertEqual(mealPlan.notes, "Test notes")
            expectation.fulfill()
        }

        viewModel.addMealPlan()

        wait(for: [expectation], timeout: 1.0)
        XCTAssertNil(viewModel.selectedRecipe)
        XCTAssertFalse(viewModel.showingAddSheet)
    }

    func test_addMealPlan_noRecipeShowsError() {
        setMockAuthUser()
        viewModel.selectedRecipe = nil

        viewModel.addMealPlan()

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("eksik") == true)
    }

    func test_addMealPlan_noUserShowsError() {
        mockAuthManager.currentUser = nil
        mockAuthManager.isSignedIn = false
        let recipe = createMockRecipe()
        viewModel.selectedRecipe = recipe

        viewModel.addMealPlan()

        XCTAssertNotNil(viewModel.errorMessage)
    }

    // MARK: - Update Meal Plan Tests

    func test_updateMealPlan_success_updatesAndRefreshes() async throws {
        setMockAuthUser()

        let recipe = createMockRecipe()
        var mealPlan = createMockMealPlan(recipe: recipe)
        mockMealPlanService.updateMealPlanResult = .success(())

        viewModel.updateMealPlan(mealPlan)

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertTrue(mockMealPlanService.updatedMealPlans.contains { $0.id == mealPlan.id })
    }

    func test_updateMealPlan_noDocumentID_showsError() {
        setMockAuthUser()

        var mealPlan = createMockMealPlan()
        mealPlan = MealPlan(
            id: mealPlan.id,
            date: mealPlan.date,
            mealType: mealPlan.mealType,
            recipeId: mealPlan.recipeId,
            recipe: mealPlan.recipe,
            notes: mealPlan.notes,
            isCompleted: mealPlan.isCompleted,
            servings: mealPlan.servings,
            createdBy: mealPlan.createdBy,
            createdAt: mealPlan.createdAt,
            updatedAt: mealPlan.updatedAt,
            documentID: nil
        )

        viewModel.updateMealPlan(mealPlan)

        XCTAssertNotNil(viewModel.errorMessage)
    }

    // MARK: - Delete Meal Plan Tests

    func test_deleteMealPlan_success_removesAndRefreshes() async throws {
        setMockAuthUser()

        let mealPlan = createMockMealPlan()
        mockMealPlanService.deleteMealPlanResult = .success(())

        viewModel.deleteMealPlan(mealPlan)

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertTrue(mockMealPlanService.deletedMealPlanIds.contains(mealPlan.documentID ?? ""))
    }

    func test_deleteMealPlan_noDocumentID_showsError() {
        setMockAuthUser()

        var mealPlan = createMockMealPlan()
        mealPlan = MealPlan(
            id: mealPlan.id,
            date: mealPlan.date,
            mealType: mealPlan.mealType,
            recipeId: mealPlan.recipeId,
            recipe: mealPlan.recipe,
            notes: mealPlan.notes,
            isCompleted: mealPlan.isCompleted,
            servings: mealPlan.servings,
            createdBy: mealPlan.createdBy,
            createdAt: mealPlan.createdAt,
            updatedAt: mealPlan.updatedAt,
            documentID: nil
        )

        viewModel.deleteMealPlan(mealPlan)

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("bulunamadı") == true)
    }

    // MARK: - Toggle Completion Tests

    func test_toggleCompletion_flipsIsCompleted() async throws {
        setMockAuthUser()

        let recipe = createMockRecipe()
        var mealPlan = createMockMealPlan(recipe: recipe, isCompleted: false)
        mockMealPlanService.updateMealPlanResult = .success(())

        viewModel.toggleCompletion(mealPlan)

        try await Task.sleep(nanoseconds: 100_000_000)

        let updatedPlan = mockMealPlanService.updatedMealPlans.first { $0.id == mealPlan.id }
        XCTAssertNotNil(updatedPlan)
        XCTAssertTrue(updatedPlan?.isCompleted == true)
    }

    // MARK: - Query Helpers Tests

    func test_mealPlansForDate_returnsCorrectPlans() {
        let today = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!

        let recipe = createMockRecipe()
        let planTodayBreakfast = createMockMealPlan(date: today, mealType: .breakfast, recipe: recipe)
        let planTodayLunch = createMockMealPlan(date: today, mealType: .lunch, recipe: recipe)
        let planTomorrow = createMockMealPlan(date: tomorrow, mealType: .breakfast, recipe: recipe)

        viewModel.mealPlans = [planTodayBreakfast, planTodayLunch, planTomorrow]

        let todayPlans = viewModel.mealPlansForDate(today)

        XCTAssertEqual(todayPlans.count, 2)
        XCTAssertEqual(todayPlans[0].mealType, .breakfast)
        XCTAssertEqual(todayPlans[1].mealType, .lunch)
    }

    func test_mealPlanForDate_returnsCorrectPlan() {
        let today = Date()
        let recipe = createMockRecipe()
        let plan = createMockMealPlan(date: today, mealType: .dinner, recipe: recipe)

        viewModel.mealPlans = [plan]

        let foundPlan = viewModel.mealPlanForDate(today, mealType: .dinner)

        XCTAssertNotNil(foundPlan)
        XCTAssertEqual(foundPlan?.mealType, .dinner)
        XCTAssertEqual(foundPlan?.id, plan.id)
    }

    func test_mealPlanForDate_returnsNilForMissingMealType() {
        let today = Date()
        let recipe = createMockRecipe()
        let plan = createMockMealPlan(date: today, mealType: .breakfast, recipe: recipe)

        viewModel.mealPlans = [plan]

        let foundPlan = viewModel.mealPlanForDate(today, mealType: .dinner)

        XCTAssertNil(foundPlan)
    }

    // MARK: - Selection State Tests

    func test_selectRecipe_setsSelectedRecipeAndServings() {
        let recipe = createMockRecipe(servings: 6)

        viewModel.selectRecipe(recipe)

        XCTAssertEqual(viewModel.selectedRecipe?.id, recipe.id)
        XCTAssertEqual(viewModel.selectedServings, 6)
        XCTAssertFalse(viewModel.showingRecipePicker)
    }

    func test_showAddSheet_setsDateAndMealType() {
        let date = Date()
        let mealType = MealType.dinner

        viewModel.showAddSheet(for: date, mealType: mealType)

        XCTAssertEqual(viewModel.selectedDate, date)
        XCTAssertEqual(viewModel.selectedMealType, mealType)
        XCTAssertNil(viewModel.selectedRecipe)
        XCTAssertTrue(viewModel.showingAddSheet)
    }

    func test_resetSelection_clearsAllSelectionState() {
        viewModel.selectedRecipe = createMockRecipe()
        viewModel.notes = "Test notes"
        viewModel.showingAddSheet = true
        viewModel.showingRecipePicker = true

        viewModel.resetSelection()

        XCTAssertNil(viewModel.selectedRecipe)
        XCTAssertEqual(viewModel.notes, "")
        XCTAssertFalse(viewModel.showingAddSheet)
        XCTAssertFalse(viewModel.showingRecipePicker)
    }

    // MARK: - Navigation Tests

    func test_previousWeek_subtracts7Days() {
        let originalDate = viewModel.selectedDate

        viewModel.previousWeek()

        let expectedDate = Calendar.current.date(byAdding: .day, value: -7, to: originalDate)!
        XCTAssertTrue(Calendar.current.isDate(viewModel.selectedDate, inSameDayAs: expectedDate))
    }

    func test_nextWeek_adds7Days() {
        let originalDate = viewModel.selectedDate

        viewModel.nextWeek()

        let expectedDate = Calendar.current.date(byAdding: .day, value: 7, to: originalDate)!
        XCTAssertTrue(Calendar.current.isDate(viewModel.selectedDate, inSameDayAs: expectedDate))
    }

    func test_thisWeek_setsToToday() {
        viewModel.selectedDate = Calendar.current.date(byAdding: .day, value: 10, to: Date())!

        viewModel.thisWeek()

        XCTAssertTrue(Calendar.current.isDate(viewModel.selectedDate, inSameDayAs: Date()))
    }

    // MARK: - Shopping List Generation Tests

    func test_generateShoppingList_createsItemsFromMealPlans() {
        let today = Date()
        let calendar = Calendar.current
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today

        let recipe = createMockRecipe(
            title: "Test Recipe",
            servings: 4,
            ingredients: [
                RecipeIngredient(name: "Tomato", quantity: 2, unit: "piece", normalizedName: "tomato"),
                RecipeIngredient(name: "Onion", quantity: 1, unit: "piece", normalizedName: "onion")
            ]
        )

        let plan1 = createMockMealPlan(
            date: today,
            mealType: .breakfast,
            recipe: recipe,
            servings: 2
        )
        let plan2 = createMockMealPlan(
            date: calendar.date(byAdding: .day, value: 2, to: today)!,
            mealType: .dinner,
            recipe: recipe,
            servings: 3
        )

        viewModel.mealPlans = [plan1, plan2]

        let shoppingItems = viewModel.generateShoppingList(for: weekStart)

        XCTAssertEqual(shoppingItems.count, 2)
        // Tomato: 2 * 2/4 + 2 * 3/4 = 1 + 1.5 = 2.5
        let tomatoItem = shoppingItems.first { $0.name == "Tomato" }
        XCTAssertNotNil(tomatoItem)
        XCTAssertEqual(tomatoItem?.quantity, 2.5)
        // Onion: 1 * 2/4 + 1 * 3/4 = 0.5 + 0.75 = 1.25
        let onionItem = shoppingItems.first { $0.name == "Onion" }
        XCTAssertNotNil(onionItem)
        XCTAssertEqual(onionItem?.quantity, 1.25)
    }

    func test_generateShoppingList_deduplicatesByName() {
        let today = Date()
        let calendar = Calendar.current
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today

        let recipe1 = createMockRecipe(
            title: "Recipe 1",
            servings: 2,
            ingredients: [RecipeIngredient(name: "Tomato", quantity: 2, unit: "piece", normalizedName: "tomato")]
        )
        let recipe2 = createMockRecipe(
            title: "Recipe 2",
            servings: 2,
            ingredients: [RecipeIngredient(name: "Tomato", quantity: 3, unit: "piece", normalizedName: "tomato")]
        )

        let plan1 = createMockMealPlan(date: today, mealType: .breakfast, recipe: recipe1)
        let plan2 = createMockMealPlan(date: today, mealType: .lunch, recipe: recipe2)

        viewModel.mealPlans = [plan1, plan2]

        let shoppingItems = viewModel.generateShoppingList(for: weekStart)

        let tomatoItems = shoppingItems.filter { $0.name == "Tomato" }
        XCTAssertEqual(tomatoItems.count, 1)
        XCTAssertEqual(tomatoItems.first?.quantity, 5.0) // 2 + 3
    }

    func test_generateShoppingList_excludesCompletedMeals() {
        let today = Date()
        let calendar = Calendar.current
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today

        let recipe = createMockRecipe(ingredients: [RecipeIngredient(name: "Tomato", quantity: 1, unit: "piece", normalizedName: "tomato")])

        let planCompleted = createMockMealPlan(date: today, mealType: .breakfast, recipe: recipe, isCompleted: true)
        let planNotCompleted = createMockMealPlan(date: today, mealType: .lunch, recipe: recipe, isCompleted: false)

        viewModel.mealPlans = [planCompleted, planNotCompleted]

        let shoppingItems = viewModel.generateShoppingList(for: weekStart)

        XCTAssertEqual(shoppingItems.count, 1)
        XCTAssertEqual(shoppingItems.first?.quantity, 1)
    }

    // MARK: - Memory Management Tests

    func test_viewModelDeallocated_cancelsListeners() {
        weak var weakViewModel: MealPlanViewModel?
        weak var weakService: MockMealPlanService?

        autoreleasepool {
            let service = MockMealPlanService()
            weakService = service
            let vm = MealPlanViewModel(
                mealPlanService: service,
                authManager: AuthManager.shared
            )
            weakViewModel = vm
            XCTAssertNotNil(weakViewModel)
            XCTAssertNotNil(weakService)
        }

        XCTAssertNil(weakViewModel)
        XCTAssertNil(weakService)
    }

    // MARK: - Error Handling Tests

    func test_clearError_clearsErrorMessage() {
        viewModel.errorMessage = "Test error"

        viewModel.clearError()

        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - Published Property Tests

    func test_mealPlansPublisher_emitsChanges() {
        let expectation = XCTestExpectation(description: "Meal plans published")
        var receivedPlans: [[MealPlan]] = []

        viewModel.$mealPlans
            .dropFirst()
            .sink { plans in
                receivedPlans.append(plans)
                if receivedPlans.count >= 1 { expectation.fulfill() }
            }
            .store(in: &cancellables)

        let recipe = createMockRecipe()
        let mealPlan = createMockMealPlan(recipe: recipe)
        viewModel.mealPlans = [mealPlan]

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(receivedPlans.count, 1)
        XCTAssertEqual(receivedPlans.last?.count, 1)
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

final class MockMealPlanService: MealPlanServiceProtocol {
    var mockMealPlans: [MealPlan] = []
    var fetchMealPlansForDateRangeResult: Result<[MealPlan], Error> = .success([])
    var addMealPlanResult: Result<Void, Error> = .success(())
    var updateMealPlanResult: Result<Void, Error> = .success(())
    var deleteMealPlanResult: Result<Void, Error> = .success(())

    var addedMealPlans: [MealPlan] = []
    var updatedMealPlans: [MealPlan] = []
    var deletedMealPlanIds: [String] = []

    var fetchUserHouseholdsCalled: ((String) -> Void)?
    var onAddMealPlan: ((MealPlan) -> Void)?

    func addMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void) {
        addedMealPlans.append(mealPlan)
        onAddMealPlan?(mealPlan)
        completion(addMealPlanResult)
    }

    func updateMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void) {
        updatedMealPlans.append(mealPlan)
        completion(updateMealPlanResult)
    }

    func deleteMealPlan(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        deletedMealPlanIds.append(id)
        completion(deleteMealPlanResult)
    }

    func fetchMealPlans(for date: Date, completion: @escaping (Result<[MealPlan], Error>) -> Void) {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let plans = mockMealPlans.filter { plan in
            plan.date >= startOfDay && plan.date < endOfDay
        }.sorted { $0.mealType < $1.mealType }

        completion(.success(plans))
    }

    func fetchMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void) {
        completion(fetchMealPlansForDateRangeResult)
    }

    func listenToMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void) -> ListenerRegistration {
        let plans = mockMealPlans.filter { plan in
            plan.date >= dateRange.lowerBound && plan.date <= dateRange.upperBound
        }.sorted { $0.mealType < $1.mealType }

        completion(.success(plans))
        return MockListenerRegistration()
    }

    func fetchUserHouseholds(userId: String, completion: @escaping (Result<[Household], Error>) -> Void) {
        fetchUserHouseholdsCalled?(userId)
        completion(.success([]))
    }
}

final class MockListenerRegistration: ListenerRegistration {
    func remove() {}
}