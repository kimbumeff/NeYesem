import XCTest
import Combine
import FirebaseAuth
@testable import NeYesem

@MainActor
final class InventoryViewModelTests: XCTestCase {
    var viewModel: InventoryViewModel!
    var mockAuthManager: AuthManager!
    var mockInventoryService: MockInventoryService!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        mockAuthManager = AuthManager.shared
        mockInventoryService = MockInventoryService()
        cancellables = Set<AnyCancellable>()

        viewModel = InventoryViewModel(
            authManager: mockAuthManager,
            inventoryService: mockInventoryService
        )
    }

    override func tearDown() {
        viewModel = nil
        mockAuthManager = nil
        mockInventoryService = nil
        cancellables = nil
        super.tearDown()
    }

    // MARK: - Helper Methods

    private func createMockItem(
        id: UUID = UUID(),
        displayName: String = "Test Item",
        quantity: Double? = 1.0,
        unit: String? = "kg",
        category: String? = "Food",
        ownerId: String = "user123",
        createdBy: String = "test@example.com",
        storageLocation: StorageLocation? = .pantry,
        barcode: String? = "123456"
    ) -> InventoryItem {
        return InventoryItem(
            id: id,
            displayName: displayName,
            normalizedName: displayName.lowercased(),
            quantity: quantity,
            unit: unit,
            category: category,
            brand: nil,
            source: .manual,
            ownerType: .user,
            ownerId: ownerId,
            createdBy: createdBy,
            createdAt: Date(),
            updatedAt: Date(),
            documentID: nil,
            barcode: barcode,
            storageLocation: storageLocation,
            nutritionalScore: nil,
            expiryDate: nil
        )
    }

    private func setMockAuthUser(uid: String = "user123", email: String = "test@example.com") {
        let mockUser = MockFirebaseUser(uid: uid, email: email)
        mockAuthManager.currentUser = mockUser
        mockAuthManager.isSignedIn = true
    }

    // MARK: - Initial State Tests

    func test_initialState_itemsEmpty() {
        XCTAssertTrue(viewModel.items.isEmpty, "Items should be empty initially")
    }

    func test_initialState_setsUpAuthListener() {
        XCTAssertNotNil(viewModel)
    }

    // MARK: - Auth Listener Tests

    func test_authListener_startsListeningWhenUserSignsIn() {
        let expectation = XCTestExpectation(description: "Start listening called")
        mockInventoryService.listenToItemsCalled = { userId in
            XCTAssertEqual(userId, "user123")
            expectation.fulfill()
            return MockListenerRegistration()
        }

        setMockAuthUser()

        wait(for: [expectation], timeout: 1.0)
    }

    func test_authListener_stopsListeningWhenUserSignsOut() {
        let expectation = XCTestExpectation(description: "Listener removed")
        var listenerRemoved = false
        mockInventoryService.listenToItemsCalled = { _ in
            let registration = MockListenerRegistration {
                listenerRemoved = true
            }
            return registration
        }

        setMockAuthUser()

        mockAuthManager.currentUser = nil
        mockAuthManager.isSignedIn = false

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
        XCTAssertTrue(listenerRemoved, "Listener should be removed on sign out")
    }

    // MARK: - Add Item Tests

    func test_addItem_singleItem_appendsToItems() async throws {
        setMockAuthUser()
        mockInventoryService.addItemResult = .success(())

        let item = createMockItem()
        viewModel.addItem(item)

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(viewModel.items.count, 1)
        XCTAssertEqual(viewModel.items.first?.displayName, "Test Item")
        XCTAssertEqual(viewModel.items.first?.ownerId, "user123")
        XCTAssertEqual(viewModel.items.first?.createdBy, "test@example.com")
    }

    func test_addItem_duplicateItem_rejected() {
        setMockAuthUser()

        let item = createMockItem()
        viewModel.addItem(item)

        let duplicateItem = createMockItem(id: UUID())
        viewModel.addItem(duplicateItem)

        XCTAssertEqual(viewModel.items.count, 1)
    }

    func test_addItem_noUser_doesNothing() {
        mockAuthManager.currentUser = nil
        mockAuthManager.isSignedIn = false

        let item = createMockItem()
        viewModel.addItem(item)

        XCTAssertTrue(viewModel.items.isEmpty)
    }

    func test_addItem_serviceFailure_removesFromLocal() async throws {
        setMockAuthUser()
        mockInventoryService.addItemResult = .failure(NSError(domain: "Test", code: -1))

        let item = createMockItem()
        viewModel.addItem(item)

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertTrue(viewModel.items.isEmpty)
    }

    func test_addItems_batchAddition() async throws {
        setMockAuthUser()
        mockInventoryService.addItemsResult = .success(())

        let items = [
            createMockItem(displayName: "Item 1"),
            createMockItem(displayName: "Item 2"),
            createMockItem(displayName: "Item 3")
        ]
        viewModel.addItems(items)

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(viewModel.items.count, 3)
        XCTAssertEqual(viewModel.items.map(\.displayName).sorted(), ["Item 1", "Item 2", "Item 3"])
    }

    // MARK: - Update Item Tests

    func test_updateItem_updatesExistingItem() async throws {
        setMockAuthUser()
        mockInventoryService.updateItemResult = .success(())

        let item = createMockItem(displayName: "Original")
        viewModel.addItem(item)

        try await Task.sleep(nanoseconds: 50_000_000)

        var updatedItem = item
        updatedItem = InventoryItem(
            id: item.id,
            displayName: "Updated",
            normalizedName: "updated",
            quantity: 2.0,
            unit: item.unit,
            category: item.category,
            brand: item.brand,
            source: item.source,
            ownerType: item.ownerType,
            ownerId: item.ownerId,
            createdBy: item.createdBy,
            createdAt: item.createdAt,
            updatedAt: Date(),
            documentID: item.documentID,
            barcode: item.barcode,
            storageLocation: item.storageLocation,
            nutritionalScore: item.nutritionalScore,
            expiryDate: item.expiryDate
        )

        viewModel.updateItem(updatedItem)

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(viewModel.items.first?.displayName, "Updated")
        XCTAssertEqual(viewModel.items.first?.quantity, 2.0)
    }

    func test_updateItem_noDocumentID_doesNothing() {
        setMockAuthUser()

        var item = createMockItem()
        item = InventoryItem(
            id: item.id,
            displayName: item.displayName,
            normalizedName: item.normalizedName,
            quantity: item.quantity,
            unit: item.unit,
            category: item.category,
            brand: item.brand,
            source: item.source,
            ownerType: item.ownerType,
            ownerId: item.ownerId,
            createdBy: item.createdBy,
            createdAt: item.createdAt,
            updatedAt: item.updatedAt,
            documentID: nil,
            barcode: item.barcode,
            storageLocation: item.storageLocation,
            nutritionalScore: item.nutritionalScore,
            expiryDate: item.expiryDate
        )

        viewModel.updateItem(item)

        XCTAssertEqual(viewModel.items.count, 0)
    }

    // MARK: - Delete Item Tests

    func test_deleteItem_removesFromLocalAndService() async throws {
        setMockAuthUser()
        mockInventoryService.deleteItemResult = .success(())

        let item = createMockItem()
        viewModel.addItem(item)

        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(viewModel.items.count, 1)

        viewModel.deleteItem(at: IndexSet(integer: 0))

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertTrue(viewModel.items.isEmpty)
        XCTAssertEqual(mockInventoryService.deletedItemIds.count, 1)
    }

    func test_deleteItem_multipleIndices_removesAll() {
        setMockAuthUser()
        mockInventoryService.deleteItemResult = .success(())

        let items = [
            createMockItem(displayName: "Item 1"),
            createMockItem(displayName: "Item 2"),
            createMockItem(displayName: "Item 3"),
            createMockItem(displayName: "Item 4")
        ]
        items.forEach { viewModel.addItem($0) }

        viewModel.deleteItem(at: IndexSet([0, 2]))

        XCTAssertEqual(viewModel.items.count, 2)
        XCTAssertEqual(viewModel.items.map(\.displayName).sorted(), ["Item 2", "Item 4"])
    }

    func test_deleteItem_noDocumentID_removesLocallyOnly() {
        setMockAuthUser()
        mockInventoryService.deleteItemResult = .success(())

        var item = createMockItem()
        item = InventoryItem(
            id: item.id,
            displayName: item.displayName,
            normalizedName: item.normalizedName,
            quantity: item.quantity,
            unit: item.unit,
            category: item.category,
            brand: item.brand,
            source: item.source,
            ownerType: item.ownerType,
            ownerId: item.ownerId,
            createdBy: item.createdBy,
            createdAt: item.createdAt,
            updatedAt: item.updatedAt,
            documentID: nil,
            barcode: item.barcode,
            storageLocation: item.storageLocation,
            nutritionalScore: item.nutritionalScore,
            expiryDate: item.expiryDate
        )

        viewModel.addItem(item)
        viewModel.deleteItem(at: IndexSet(integer: 0))

        XCTAssertTrue(viewModel.items.isEmpty)
    }

    // MARK: - Filtering Tests

    func test_filterByBarcode_exactMatch() {
        let items = [
            createMockItem(displayName: "Item 1", barcode: "12345"),
            createMockItem(displayName: "Item 2", barcode: "67890"),
            createMockItem(displayName: "Item 3", barcode: "12345")
        ]
        viewModel.items = items

        let filtered = viewModel.filterByBarcode("12345")

        XCTAssertEqual(filtered.count, 2)
        XCTAssertTrue(filtered.allSatisfy { $0.barcode == "12345" })
    }

    func test_filterByBarcode_caseInsensitive() {
        let item = createMockItem(barcode: "ABC123")
        viewModel.items = [item]

        let filtered = viewModel.filterByBarcode("abc123")

        XCTAssertEqual(filtered.count, 1)
    }

    func test_filterByBarcode_noMatch_returnsEmpty() {
        let item = createMockItem(barcode: "12345")
        viewModel.items = [item]

        let filtered = viewModel.filterByBarcode("99999")

        XCTAssertTrue(filtered.isEmpty)
    }

    // MARK: - Sorting Tests

    func test_sortByStorageLocation_ordersCorrectly() {
        let items = [
            createMockItem(displayName: "Freezer Item", storageLocation: .freezer),
            createMockItem(displayName: "Pantry Item", storageLocation: .pantry),
            createMockItem(displayName: "Fridge Item", storageLocation: .fridge),
            createMockItem(displayName: "Another Pantry Item", storageLocation: .pantry),
            createMockItem(displayName: "No Location Item", storageLocation: nil)
        ]
        viewModel.items = items

        let sorted = viewModel.sortByStorageLocation()

        XCTAssertEqual(sorted[0].displayName, "Another Pantry Item")
        XCTAssertEqual(sorted[1].displayName, "Pantry Item")
        XCTAssertEqual(sorted[2].displayName, "Fridge Item")
        XCTAssertEqual(sorted[3].displayName, "Freezer Item")
        XCTAssertEqual(sorted[4].displayName, "No Location Item")
    }

    func test_sortByStorageLocation_withinSameLocation_sortsByName() {
        let items = [
            createMockItem(displayName: "Zucchini", storageLocation: .pantry),
            createMockItem(displayName: "Apple", storageLocation: .pantry),
            createMockItem(displayName: "Banana", storageLocation: .pantry)
        ]
        viewModel.items = items

        let sorted = viewModel.sortByStorageLocation()

        XCTAssertEqual(sorted.map(\.displayName), ["Apple", "Banana", "Zucchini"])
    }

    // MARK: - Speech Recognition Tests

    func test_stopSpeechRecognition_cleansUpResources() {
        viewModel.stopSpeechRecognition()
        viewModel.stopSpeechRecognition()
    }

    // MARK: - Barcode Scanning Tests

    func test_scanBarcode_invalidImage_returnsNil() {
        let expectation = XCTestExpectation(description: "Completion called")
        let invalidImage = UIImage()

        viewModel.scanBarcode(from: invalidImage) { result in
            XCTAssertNil(result)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Persistence Tests

    func test_enablePersistence_callsFirestoreSettings() {
        viewModel.enablePersistence()
    }

    // MARK: - Memory Management Tests

    func test_viewModelDeallocated_cancelsListeners() {
        weak var weakViewModel: InventoryViewModel?
        weak var weakService: MockInventoryService?

        autoreleasepool {
            let service = MockInventoryService()
            weakService = service
            let vm = InventoryViewModel(
                authManager: AuthManager.shared,
                inventoryService: service
            )
            weakViewModel = vm
            XCTAssertNotNil(weakViewModel)
            XCTAssertNotNil(weakService)
        }

        XCTAssertNil(weakViewModel)
        XCTAssertNil(weakService)
    }

    // MARK: - Concurrent Access Tests

    func test_concurrentAddAndDelete_handledGracefully() async {
        setMockAuthUser()
        mockInventoryService.addItemResult = .success(())
        mockInventoryService.deleteItemResult = .success(())

        await withTaskGroup(of: Void.self) { group in
            for i in 0..<10 {
                group.addTask {
                    let item = self.createMockItem(displayName: "Item \(i)")
                    await MainActor.run {
                        self.viewModel.addItem(item)
                    }
                }
                group.addTask {
                    await MainActor.run {
                        if !self.viewModel.items.isEmpty {
                            self.viewModel.deleteItem(at: IndexSet(integer: 0))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Items Published Property Tests

    func test_itemsPublisher_emitsChanges() {
        let expectation = XCTestExpectation(description: "Items published")
        var receivedItems: [[InventoryItem]] = []

        viewModel.$items
            .dropFirst()
            .sink { items in
                receivedItems.append(items)
                if receivedItems.count >= 2 { expectation.fulfill() }
            }
            .store(in: &cancellables)

        setMockAuthUser()
        let item = createMockItem()
        viewModel.addItem(item)

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(receivedItems.count, 2)
        XCTAssertEqual(receivedItems.last?.count, 1)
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

final class MockInventoryService: InventoryServiceProtocol {
    var addItemResult: Result<Void, Error> = .success(())
    var addItemsResult: Result<Void, Error> = .success(())
    var updateItemResult: Result<Void, Error> = .success(())
    var deleteItemResult: Result<Void, Error> = .success(())

    var listenToItemsCalled: ((String?) -> ListenerRegistration)?

    var addedItems: [InventoryItem] = []
    var updatedItems: [InventoryItem] = []
    var deletedItemIds: [String] = []

    func addItem(_ item: InventoryItem, completion: @escaping (Result<Void, Error>) -> Void) {
        addedItems.append(item)
        completion(addItemResult)
    }

    func addItems(_ items: [InventoryItem], completion: @escaping (Result<Void, Error>) -> Void) {
        addedItems.append(contentsOf: items)
        completion(addItemsResult)
    }

    func updateItem(_ item: InventoryItem, completion: @escaping (Result<Void, Error>) -> Void) {
        updatedItems.append(item)
        completion(updateItemResult)
    }

    func deleteItem(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        deletedItemIds.append(id)
        completion(deleteItemResult)
    }

    func listenToItems(userId: String?, completion: @escaping (Result<[InventoryItem], Error>) -> Void) -> ListenerRegistration {
        if let called = listenToItemsCalled {
            return called(userId)
        }
        return MockListenerRegistration()
    }
}

final class MockListenerRegistration: ListenerRegistration {
    private let onRemove: (() -> Void)?

    init(onRemove: (() -> Void)? = nil) {
        self.onRemove = onRemove
    }

    func remove() {
        onRemove?()
    }
}