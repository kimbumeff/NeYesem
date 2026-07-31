import XCTest
import FirebaseFirestore
@testable import NeYesem

class InventoryViewModelTests: XCTestCase {
    var sut: InventoryViewModel!

    override func setUpWithError() throws {
        try super.setUpWithError()
        // Put setup code here. This method is called before the invocation of each test method in the class.
        sut = InventoryViewModel()
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
        sut.listener?.remove()
        sut = nil
        try super.tearDownWithError()
    }

    func testInit_createsListener() {
        // Then
        XCTAssertNotNil(sut.listener, "Listener should be initialized")
    }

    func testInit_itemsStartsEmpty() {
        // Given / When (already done in setUp)
        // Then
        XCTAssertTrue(sut.items.isEmpty, "Items array should be empty initially")
    }

    func testAddItem_addsItemToItems() {
        // Given
        let item = InventoryItem(
            id: UUID(),
            displayName: "Elma",
            normalizedName: "elma",
            quantity: 5,
            unit: "adet",
            category: "Meyve",
            brand: nil,
            source: .manual,
            ownerType: .user,
            ownerId: "testOwner",
            createdBy: "testUser",
            createdAt: Date(),
            updatedAt: Date()
        )

        // When
        sut.addItem(item)

        // Then
        XCTAssertEqual(sut.items.count, 1)
        XCTAssertEqual(sut.items.first?.displayName, "Elma")
    }

    func testAddItem_keepsItemsSorted() {
        // Given
        let itemA = InventoryItem(
            id: UUID(),
            displayName: "Armut",
            normalizedName: "armut",
            quantity: 2,
            unit: "adet",
            category: "Meyve",
            brand: nil,
            source: .manual,
            ownerType: .user,
            ownerId: "testOwner",
            createdBy: "testUser",
            createdAt: Date(),
            updatedAt: Date()
        )
        let itemB = InventoryItem(
            id: UUID(),
            displayName: "Elma",
            normalizedName: "elma",
            quantity: 3,
            unit: "adet",
            category: "Meyve",
            brand: nil,
            source: .manual,
            ownerType: .user,
            ownerId: "testOwner",
            createdBy: "testUser",
            createdAt: Date(),
            updatedAt: Date()
        )

        // When
        sut.addItem(itemB)
        sut.addItem(itemA)

        // Then
        XCTAssertEqual(sut.items.count, 2)
        // Should be sorted alphabetically: Armut, Elma
        XCTAssertEqual(sut.items[0].displayName, "Armut")
        XCTAssertEqual(sut.items[1].displayName, "Elma")
    }

    func testDeleteItem_removesItemAtIndex() {
        // Given
        let item1 = InventoryItem(
            id: UUID(),
            displayName: "Domates",
            normalizedName: "domates",
            quantity: 4,
            unit: "adet",
            category: "Sebze",
            brand: nil,
            source: .manual,
            ownerType: .user,
            ownerId: "testOwner",
            createdBy: "testUser",
            createdAt: Date(),
            updatedAt: Date()
        )
        let item2 = InventoryItem(
            id: UUID(),
            displayName: "Salatalık",
            normalizedName: "salatalık",
            quantity: 2,
            unit: "adet",
            category: "Sebze",
            brand: nil,
            source: .manual,
            ownerType: .user,
            ownerId: "testOwner",
            createdBy: "testUser",
            createdAt: Date(),
            updatedAt: Date()
        )
        sut.addItem(item1)
        sut.addItem(item2)
        XCTAssertEqual(sut.items.count, 2)

        // When
        sut.deleteItem(at: IndexSet([0])) // Remove first item

        // Then
        XCTAssertEqual(sut.items.count, 1)
        XCTAssertEqual(sut.items.first?.displayName, "Salatalık")
    }

    // NOTE: Testing Firestore listener logic would require mocking Firestore.
    // For a real test suite, consider injecting a Firestore protocol or using a mocking framework.
    // Example approach:
    // 1. Define a FirestoreService protocol with methods like addDocument, addSnapshotListener, etc.
    // 2. Have FirestoreServiceImpl that wraps Firestore.firestore()
    // 3. Inject the service into ViewModel via initializer.
    // 4. In tests, provide a mock service that returns controlled data.
    // Since the current code uses Firestore directly, UI tests with a Firebase Emulator
    // or integration tests with a test project would be more appropriate.
}