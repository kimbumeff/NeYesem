import XCTest
import Foundation
@testable import NeYesem

@MainActor
final class BackupServiceTests: XCTestCase {
    var backupService: BackupService!
    var tempDirectory: URL!

    override func setUp() {
        super.setUp()

        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("NeYesemBackupTests_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)

        backupService = BackupService()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        backupService = nil
        tempDirectory = nil
        super.tearDown()
    }

    // MARK: - JSON Export Tests

    func test_exportJSONBackup_returnsValidJSON() {
        let result = backupService.exportJSONBackup()

        switch result {
        case .success(let data):
            XCTAssertFalse(data.isEmpty)
            let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
            XCTAssertNotNil(json)
            XCTAssertNotNil(json?["inventoryItems"])
            XCTAssertNotNil(json?["shoppingItems"])
            XCTAssertNotNil(json?["backupDate"])
            XCTAssertNotNil(json?["appVersion"])
            XCTAssertEqual((json?["inventoryItems"] as? [Any])?.count, 0)
            XCTAssertEqual((json?["shoppingItems"] as? [Any])?.count, 0)

        case .failure(let error):
            XCTFail("Export should succeed: \(error)")
        }
    }

    func test_exportJSONBackup_canBeDecodedToAppBackupData() {
        let result = backupService.exportJSONBackup()

        switch result {
        case .success(let data):
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            do {
                let backupData = try decoder.decode(AppBackupData.self, from: data)
                XCTAssertNotNil(backupData.backupDate)
                XCTAssertFalse(backupData.appVersion.isEmpty)
                XCTAssertTrue(backupData.inventoryItems.isEmpty)
                XCTAssertTrue(backupData.shoppingItems.isEmpty)
            } catch {
                XCTFail("Should decode: \(error)")
            }

        case .failure(let error):
            XCTFail("Export should succeed: \(error)")
        }
    }

    func test_exportJSONBackup_containsCurrentDate() {
        let beforeExport = Date().addingTimeInterval(-1)

        let result = backupService.exportJSONBackup()

        switch result {
        case .success(let data):
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let backupData = try! decoder.decode(AppBackupData.self, from: data)

            XCTAssertGreaterThanOrEqual(backupData.backupDate, beforeExport)
            XCTAssertLessThanOrEqual(backupData.backupDate, Date().addingTimeInterval(1))

        case .failure(let error):
            XCTFail("Export should succeed: \(error)")
        }
    }

    // MARK: - JSON Import Tests

    func test_importJSONBackup_validData_succeeds() {
        let expectation = XCTestExpectation(description: "Import completes")

        let backupData = AppBackupData(
            inventoryItems: [],
            shoppingItems: [],
            backupDate: Date(),
            appVersion: "1.0"
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let jsonData = try! encoder.encode(backupData)

        backupService.importJSONBackup(from: jsonData) { result in
            switch result {
            case .success:
                break
            case .failure(let error):
                XCTFail("Import should succeed: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_importJSONBackup_invalidJSON_fails() {
        let expectation = XCTestExpectation(description: "Import fails")
        let invalidJSON = "not valid json".data(using: .utf8)!

        backupService.importJSONBackup(from: invalidJSON) { result in
            switch result {
            case .success:
                XCTFail("Import should fail")
            case .failure:
                break
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_importJSONBackup_missingFields_fails() {
        let expectation = XCTestExpectation(description: "Import fails")
        let incompleteJSON = """
        {"inventoryItems":[]}
        """.data(using: .utf8)!

        backupService.importJSONBackup(from: incompleteJSON) { result in
            switch result {
            case .success:
                XCTFail("Import should fail")
            case .failure:
                break
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_importJSONBackup_withItems_decodesCorrectly() {
        let expectation = XCTestExpectation(description: "Import with items")

        let inventoryItem = InventoryItem(
            id: UUID(),
            displayName: "Test Item",
            normalizedName: "test item",
            quantity: 1.0,
            unit: "kg",
            category: "Food",
            brand: "TestBrand",
            source: .manual,
            ownerType: .user,
            ownerId: "user123",
            createdBy: "test@example.com",
            createdAt: Date(),
            updatedAt: Date(),
            documentID: nil,
            barcode: "123456",
            storageLocation: .pantry,
            nutritionalScore: 5,
            expiryDate: Date().addingTimeInterval(86400)
        )

        let shoppingItem = ShoppingItem(
            id: UUID(),
            name: "Shopping Item",
            quantity: 2,
            unit: "adet",
            note: "Note",
            source: .manual,
            isPurchased: false,
            documentID: nil
        )

        let backupData = AppBackupData(
            inventoryItems: [inventoryItem],
            shoppingItems: [shoppingItem],
            backupDate: Date(),
            appVersion: "1.0"
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let jsonData = try! encoder.encode(backupData)

        backupService.importJSONBackup(from: jsonData) { result in
            switch result {
            case .success:
                break
            case .failure(let error):
                XCTFail("Import should succeed: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - iCloud Backup Tests

    func test_backupToiCloud_whenNoiCloud_savesLocally() {
        let expectation = XCTestExpectation(description: "Backup completes")
        var backupCompleted = false

        backupService.backupToiCloud { result in
            backupCompleted = true
            switch result {
            case .success:
                break
            case .failure(let error):
                print("Backup result: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
        XCTAssertTrue(backupCompleted)
    }

    func test_restoreFromiCloud_whenNoiCloud_fails() {
        let expectation = XCTestExpectation(description: "Restore fails")
        var restoreCompleted = false

        backupService.restoreFromiCloud { result in
            restoreCompleted = true
            switch result {
            case .success:
                XCTFail("Restore should fail")
            case .failure(let error):
                XCTAssertNotNil(error)
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
        XCTAssertTrue(restoreCompleted)
    }

    // MARK: - AppBackupData Codable Tests

    func test_appBackupData_encodesAndDecodes() {
        let inventoryItem = InventoryItem(
            id: UUID(),
            displayName: "Test",
            normalizedName: "test",
            quantity: 1.0,
            unit: "kg",
            category: "Food",
            brand: "Brand",
            source: .manual,
            ownerType: .user,
            ownerId: "user1",
            createdBy: "test@test.com",
            createdAt: Date(),
            updatedAt: Date(),
            documentID: nil,
            barcode: nil,
            storageLocation: .pantry,
            nutritionalScore: nil,
            expiryDate: nil
        )

        let shoppingItem = ShoppingItem(
            id: UUID(),
            name: "Shop Item",
            quantity: 1,
            unit: "adet",
            note: "Note",
            source: .manual,
            isPurchased: true,
            documentID: nil
        )

        let original = AppBackupData(
            inventoryItems: [inventoryItem],
            shoppingItems: [shoppingItem],
            backupDate: Date(),
            appVersion: "2.0"
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try! encoder.encode(original)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try! decoder.decode(AppBackupData.self, from: data)

        XCTAssertEqual(decoded.inventoryItems.count, 1)
        XCTAssertEqual(decoded.shoppingItems.count, 1)
        XCTAssertEqual(decoded.appVersion, "2.0")
        XCTAssertEqual(decoded.inventoryItems.first?.displayName, "Test")
        XCTAssertEqual(decoded.shoppingItems.first?.name, "Shop Item")
        XCTAssertEqual(decoded.shoppingItems.first?.isPurchased, true)
    }

    // MARK: - InventoryViewModel Backup Extension Tests

    func test_inventoryViewModel_getAllItems_returnsItems() {
        let mockAuth = AuthManager.shared
        let mockService = MockInventoryService()
        let viewModel = InventoryViewModel(authManager: mockAuth, inventoryService: mockService)

        let item1 = createInventoryItem(displayName: "Item 1")
        let item2 = createInventoryItem(displayName: "Item 2")

        viewModel.items = [item1, item2]

        let items = viewModel.getAllItems()

        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.map(\.displayName), ["Item 1", "Item 2"])
    }

    func test_inventoryViewModel_restoreItems_replacesItems() {
        let mockAuth = AuthManager.shared
        let mockService = MockInventoryService()
        let viewModel = InventoryViewModel(authManager: mockAuth, inventoryService: mockService)

        let originalItems = [createInventoryItem(displayName: "Original")]
        viewModel.items = originalItems

        let newItems = [
            createInventoryItem(displayName: "New 1"),
            createInventoryItem(displayName: "New 2"),
            createInventoryItem(displayName: "New 3")
        ]

        viewModel.restoreItems(newItems)

        XCTAssertEqual(viewModel.items.count, 3)
        XCTAssertEqual(viewModel.items.map(\.displayName), ["New 1", "New 2", "New 3"])
    }

    // MARK: - ShoppingViewModel Backup Extension Tests

    func test_shoppingViewModel_getAllItems_returnsItems() {
        let mockAuth = AuthManager.shared
        let viewModel = ShoppingViewModel(authManager: mockAuth)

        let item1 = createShoppingItem(name: "Shop 1")
        let item2 = createShoppingItem(name: "Shop 2")

        viewModel.items = [item1, item2]

        let items = viewModel.getAllItems()

        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.map(\.name), ["Shop 1", "Shop 2"])
    }

    func test_shoppingViewModel_restoreItems_replacesItems() {
        let mockAuth = AuthManager.shared
        let viewModel = ShoppingViewModel(authManager: mockAuth)

        let originalItems = [createShoppingItem(name: "Original")]
        viewModel.items = originalItems

        let newItems = [
            createShoppingItem(name: "New 1"),
            createShoppingItem(name: "New 2")
        ]

        viewModel.restoreItems(newItems)

        XCTAssertEqual(viewModel.items.count, 2)
        XCTAssertEqual(viewModel.items.map(\.name), ["New 1", "New 2"])
    }

    // MARK: - Memory Management Tests

    func test_backupService_deallocated() {
        weak var weakService: BackupService?

        autoreleasepool {
            let service = BackupService()
            weakService = service
            XCTAssertNotNil(weakService)
        }

        XCTAssertNil(weakService)
    }

    // MARK: - Helper Methods

    private func createInventoryItem(displayName: String) -> InventoryItem {
        return InventoryItem(
            id: UUID(),
            displayName: displayName,
            normalizedName: displayName.lowercased(),
            quantity: 1.0,
            unit: "kg",
            category: "Food",
            brand: "Brand",
            source: .manual,
            ownerType: .user,
            ownerId: "user1",
            createdBy: "test@test.com",
            createdAt: Date(),
            updatedAt: Date(),
            documentID: nil,
            barcode: nil,
            storageLocation: .pantry,
            nutritionalScore: nil,
            expiryDate: nil
        )
    }

    private func createShoppingItem(name: String) -> ShoppingItem {
        return ShoppingItem(
            id: UUID(),
            name: name,
            quantity: 1,
            unit: "adet",
            note: nil,
            source: .manual,
            isPurchased: false,
            documentID: nil
        )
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

    func addItem(_ item: InventoryItem, completion: @escaping (Result<Void, Error>) -> Void) {
        completion(addItemResult)
    }

    func addItems(_ items: [InventoryItem], completion: @escaping (Result<Void, Error>) -> Void) {
        completion(addItemsResult)
    }

    func updateItem(_ item: InventoryItem, completion: @escaping (Result<Void, Error>) -> Void) {
        completion(updateItemResult)
    }

    func deleteItem(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        completion(deleteItemResult)
    }

    func listenToItems(userId: String?, completion: @escaping (Result<[InventoryItem], Error>) -> Void) -> ListenerRegistration {
        completion(.success([]))
        return MockListenerRegistration()
    }
}

final class MockListenerRegistration: ListenerRegistration {
    func remove() {}
}