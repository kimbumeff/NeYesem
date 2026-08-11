import XCTest
@testable import NeYesem

final class MealPlanServiceTests: XCTestCase {
    var mockService: MockMealPlanService!

    override func setUp() {
        super.setUp()
        mockService = MockMealPlanService()
    }

    override func tearDown() {
        mockService = nil
        super.tearDown()
    }

    // MARK: - Helper Methods

    private func createMockMealPlan(
        id: UUID = UUID(),
        date: Date = Date(),
        mealType: MealType = .breakfast,
        recipeId: UUID? = nil,
        notes: String? = nil,
        isCompleted: Bool = false,
        servings: Int = 1,
        createdBy: String = "user123"
    ) -> MealPlan {
        return MealPlan(
            id: id,
            date: date,
            mealType: mealType,
            recipeId: recipeId,
            recipe: nil,
            notes: notes,
            isCompleted: isCompleted,
            servings: servings,
            createdBy: createdBy,
            createdAt: Date(),
            updatedAt: Date(),
            documentID: "doc_\(id.uuidString)"
        )
    }

    // MARK: - Add Meal Plan Tests

    func test_addMealPlan_success_addsToMock() {
        let expectation = XCTestExpectation(description: "Add meal plan")
        let mealPlan = createMockMealPlan()

        mockService.addMealPlan(mealPlan) { result in
            switch result {
            case .success():
                XCTAssertEqual(self.mockService.mockMealPlans.count, 1)
                XCTAssertEqual(self.mockService.mockMealPlans.first?.id, mealPlan.id)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_addMealPlan_storesCorrectData() {
        let expectation = XCTestExpectation(description: "Add meal plan data")
        let mealPlan = createMockMealPlan(
            mealType: .dinner,
            servings: 4,
            notes: "Test notes"
        )

        mockService.addMealPlan(mealPlan) { _ in
            let stored = self.mockService.mockMealPlans.first!
            XCTAssertEqual(stored.mealType, .dinner)
            XCTAssertEqual(stored.servings, 4)
            XCTAssertEqual(stored.notes, "Test notes")
            XCTAssertEqual(stored.createdBy, "user123")
            XCTAssertFalse(stored.isCompleted)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Update Meal Plan Tests

    func test_updateMealPlan_success_updatesExisting() {
        let expectation = XCTestExpectation(description: "Update meal plan")
        let mealPlan = createMockMealPlan()
        mockService.mockMealPlans = [mealPlan]

        var updatedPlan = mealPlan
        updatedPlan = MealPlan(
            id: mealPlan.id,
            date: mealPlan.date,
            mealType: .lunch,
            recipeId: mealPlan.recipeId,
            recipe: mealPlan.recipe,
            notes: "Updated notes",
            isCompleted: true,
            servings: 2,
            createdBy: mealPlan.createdBy,
            createdAt: mealPlan.createdAt,
            updatedAt: Date(),
            documentID: mealPlan.documentID
        )

        mockService.updateMealPlan(updatedPlan) { result in
            switch result {
            case .success():
                let stored = self.mockService.mockMealPlans.first!
                XCTAssertEqual(stored.mealType, .lunch)
                XCTAssertEqual(stored.notes, "Updated notes")
                XCTAssertTrue(stored.isCompleted)
                XCTAssertEqual(stored.servings, 2)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Delete Meal Plan Tests

    func test_deleteMealPlan_success_removesFromMock() {
        let expectation = XCTestExpectation(description: "Delete meal plan")
        let mealPlan = createMockMealPlan()
        mockService.mockMealPlans = [mealPlan]

        mockService.deleteMealPlan(id: mealPlan.documentID ?? "") { result in
            switch result {
            case .success():
                XCTAssertTrue(self.mockService.mockMealPlans.isEmpty)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Fetch Meal Plans Tests

    func test_fetchMealPlans_forDate_returnsCorrectPlans() {
        let expectation = XCTestExpectation(description: "Fetch for date")
        let today = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!

        let planToday = createMockMealPlan(date: today, mealType: .breakfast)
        let planTomorrow = createMockMealPlan(date: tomorrow, mealType: .breakfast)
        mockService.mockMealPlans = [planToday, planTomorrow]

        mockService.fetchMealPlans(for: today) { result in
            switch result {
            case .success(let plans):
                XCTAssertEqual(plans.count, 1)
                XCTAssertEqual(plans.first?.id, planToday.id)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_fetchMealPlans_forDateRange_returnsCorrectPlans() {
        let expectation = XCTestExpectation(description: "Fetch for date range")
        let today = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!

        let planToday = createMockMealPlan(date: today, mealType: .breakfast)
        let planTomorrow = createMockMealPlan(date: tomorrow, mealType: .lunch)
        mockService.mockMealPlans = [planToday, planTomorrow]

        mockService.fetchMealPlans(for: today...tomorrow) { result in
            switch result {
            case .success(let plans):
                XCTAssertEqual(plans.count, 2)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_fetchMealPlans_sortsByMealType() {
        let expectation = XCTestExpectation(description: "Fetch sorted")
        let today = Date()

        let planDinner = createMockMealPlan(date: today, mealType: .dinner)
        let planBreakfast = createMockMealPlan(date: today, mealType: .breakfast)
        let planLunch = createMockMealPlan(date: today, mealType: .lunch)
        mockService.mockMealPlans = [planDinner, planBreakfast, planLunch]

        mockService.fetchMealPlans(for: today) { result in
            switch result {
            case .success(let plans):
                XCTAssertEqual(plans[0].mealType, .breakfast)
                XCTAssertEqual(plans[1].mealType, .lunch)
                XCTAssertEqual(plans[2].mealType, .dinner)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Listen to Meal Plans Tests

    func test_listenToMealPlans_callsCompletion() {
        let expectation = XCTestExpectation(description: "Listen to meal plans")
        let today = Date()
        let plan = createMockMealPlan(date: today, mealType: .breakfast)
        mockService.mockMealPlans = [plan]

        let registration = mockService.listenToMealPlans(for: today...today) { result in
            switch result {
            case .success(let plans):
                XCTAssertEqual(plans.count, 1)
                XCTAssertEqual(plans.first?.id, plan.id)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        XCTAssertNotNil(registration)
        wait(for: [expectation], timeout: 1.0)
        registration.remove()
    }

    // MARK: - Mock Meal Plan Service Tests

    func test_mockService_addMealPlan_addsToArray() {
        let plan = createMockMealPlan()
        mockService.addMealPlan(plan) { _ in }

        XCTAssertEqual(mockService.mockMealPlans.count, 1)
    }

    func test_mockService_updateMealPlan_replacesInArray() {
        let plan = createMockMealPlan()
        mockService.mockMealPlans = [plan]

        var updatedPlan = plan
        updatedPlan = MealPlan(
            id: plan.id,
            date: plan.date,
            mealType: .lunch,
            recipeId: plan.recipeId,
            recipe: plan.recipe,
            notes: plan.notes,
            isCompleted: plan.isCompleted,
            servings: plan.servings,
            createdBy: plan.createdBy,
            createdAt: plan.createdAt,
            updatedAt: Date(),
            documentID: plan.documentID
        )

        mockService.updateMealPlan(updatedPlan) { _ in }

        XCTAssertEqual(mockService.mockMealPlans.first?.mealType, .lunch)
    }

    func test_mockService_deleteMealPlan_removesFromArray() {
        let plan = createMockMealPlan()
        mockService.mockMealPlans = [plan]

        mockService.deleteMealPlan(id: plan.documentID ?? "") { _ in }

        XCTAssertTrue(mockService.mockMealPlans.isEmpty)
    }
}

// MARK: - Mock Meal Plan Service (from DEBUG section of MealPlanService.swift)
final class MockMealPlanService: MealPlanServiceProtocol {
    var mockMealPlans: [MealPlan] = []

    func addMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void) {
        mockMealPlans.append(mealPlan)
        completion(.success(()))
    }

    func updateMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void) {
        if let index = mockMealPlans.firstIndex(where: { $0.id == mealPlan.id }) {
            mockMealPlans[index] = mealPlan
        }
        completion(.success(()))
    }

    func deleteMealPlan(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        mockMealPlans.removeAll { $0.id.uuidString == id }
        completion(.success(()))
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
        let plans = mockMealPlans.filter { plan in
            plan.date >= dateRange.lowerBound && plan.date <= dateRange.upperBound
        }.sorted { $0.mealType < $1.mealType }

        completion(.success(plans))
    }

    func listenToMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void) -> ListenerRegistration {
        let plans = mockMealPlans.filter { plan in
            plan.date >= dateRange.lowerBound && plan.date <= dateRange.upperBound
        }.sorted { $0.mealType < $1.mealType }

        completion(.success(plans))

        return MockListenerRegistration()
    }
}

final class MockListenerRegistration: ListenerRegistration {
    func remove() {}
}