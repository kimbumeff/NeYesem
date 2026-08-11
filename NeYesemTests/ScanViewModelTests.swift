import XCTest
import Combine
import FirebaseAuth
@testable import NeYesem

@MainActor
final class ScanViewModelTests: XCTestCase {
    var viewModel: ScanViewModel!
    var mockScanService: MockScanService!
    var mockInventoryService: MockInventoryService!
    var mockAuthManager: AuthManager!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        mockScanService = MockScanService()
        mockInventoryService = MockInventoryService()
        mockAuthManager = AuthManager.shared
        cancellables = Set<AnyCancellable>()

        viewModel = ScanViewModel(
            scanService: mockScanService,
            inventoryService: mockInventoryService,
            authManager: mockAuthManager
        )
    }

    override func tearDown() {
        viewModel = nil
        mockScanService = nil
        mockInventoryService = nil
        mockAuthManager = nil
        cancellables = nil
        super.tearDown()
    }

    // MARK: - Helper Methods

    private func createMockImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100))
        return renderer.image { _ in }
    }

    private func setMockAuthUser(uid: String = "user123", email: String = "test@example.com") {
        let mockUser = MockFirebaseUser(uid: uid, email: email)
        mockAuthManager.currentUser = mockUser
        mockAuthManager.isSignedIn = true
    }

    private func createScanResult(
        title: String = "Test Product",
        summary: String? = "Description",
        brand: String? = "Test Brand",
        category: String? = "Food",
        confidence: Double? = 0.95
    ) -> ScanResult {
        return ScanResult(
            title: title,
            summary: summary,
            brand: brand,
            category: category,
            confidence: confidence
        )
    }

    // MARK: - Initial State Tests

    func test_initialState_allPublishedPropertiesDefault() {
        XCTAssertFalse(viewModel.isShowingImagePicker)
        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertTrue(viewModel.visionResults.isEmpty)
        XCTAssertNil(viewModel.barcodeResult)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isShowingReview)
        XCTAssertTrue(viewModel.selectedImages.isEmpty)
        XCTAssertNil(viewModel.uploadError)
        XCTAssertFalse(viewModel.isUploading)
        XCTAssertTrue(viewModel.scanResults.isEmpty)
        XCTAssertFalse(viewModel.showingReview)
    }

    // MARK: - Image Picker Tests

    func test_presentImagePicker_setsFlag() {
        viewModel.presentImagePicker()
        XCTAssertTrue(viewModel.isShowingImagePicker)
    }

    func test_presentBarcodeScanner_setsFlagAndType() {
        viewModel.presentBarcodeScanner()
        XCTAssertTrue(viewModel.isShowingImagePicker)
    }

    // MARK: - Vision Processing Tests

    func test_processImage_setsProcessingAndClearsPrevious() {
        viewModel.visionResults = [createScanResult()]
        viewModel.barcodeResult = "OLD"
        viewModel.errorMessage = "Old error"

        viewModel.processImage(createMockImage())

        XCTAssertTrue(viewModel.isProcessing)
        XCTAssertTrue(viewModel.visionResults.isEmpty)
        XCTAssertNil(viewModel.barcodeResult)
        XCTAssertNil(viewModel.errorMessage)
    }

    func test_processWithVision_success_setsVisionResultsAndShowsReview() async throws {
        let expectedResults = [
            ["title": "Product 1", "confidence": 0.9],
            ["title": "Product 2", "confidence": 0.85]
        ]
        mockScanService.uploadImageResult = .success(URL(string: "https://example.com/image.jpg")!)
        mockScanService.callVisionFunctionResult = .success(expectedResults)

        viewModel.processImage(createMockImage())

        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertEqual(viewModel.visionResults.count, 2)
        XCTAssertTrue(viewModel.isShowingReview)
        XCTAssertNil(viewModel.errorMessage)
    }

    func test_processWithVision_uploadFailure_setsError() async throws {
        mockScanService.uploadImageResult = .failure(NSError(domain: "Test", code: -1, userInfo: [NSLocalizedDescriptionKey: "Upload failed"]))

        viewModel.processImage(createMockImage())

        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertEqual(viewModel.errorMessage, "Upload failed")
        XCTAssertFalse(viewModel.isShowingReview)
    }

    func test_processWithVision_functionFailure_setsError() async throws {
        mockScanService.uploadImageResult = .success(URL(string: "https://example.com/image.jpg")!)
        mockScanService.callVisionFunctionResult = .failure(NSError(domain: "Test", code: -2, userInfo: [NSLocalizedDescriptionKey: "Function error"]))

        viewModel.processImage(createMockImage())

        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertEqual(viewModel.errorMessage, "Function error")
        XCTAssertFalse(viewModel.isShowingReview)
    }

    func test_processWithVision_emptyResult_setsError() async throws {
        mockScanService.uploadImageResult = .success(URL(string: "https://example.com/image.jpg")!)
        mockScanService.callVisionFunctionResult = .success([])

        viewModel.processImage(createMockImage())

        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertEqual(viewModel.errorMessage, "No products recognized in the image.")
        XCTAssertFalse(viewModel.isShowingReview)
    }

    // MARK: - Barcode Scanning Tests

    func test_processBarcode_setsProcessingAndClearsPrevious() {
        viewModel.visionResults = [createScanResult()]
        viewModel.barcodeResult = "OLD"
        viewModel.errorMessage = "Old error"

        viewModel.processBarcode(createMockImage())

        XCTAssertTrue(viewModel.isProcessing)
        XCTAssertTrue(viewModel.visionResults.isEmpty)
        XCTAssertNil(viewModel.barcodeResult)
        XCTAssertNil(viewModel.errorMessage)
    }

    func test_processWithBarcode_success_setsBarcodeResultAndShowsReview() async throws {
        mockScanService.scanBarcodeResult = .success("1234567890123")

        viewModel.processBarcode(createMockImage())

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertEqual(viewModel.barcodeResult, "1234567890123")
        XCTAssertTrue(viewModel.isShowingReview)
        XCTAssertNil(viewModel.errorMessage)
    }

    func test_processWithBarcode_failure_setsError() async throws {
        mockScanService.scanBarcodeResult = .failure(NSError(domain: "Test", code: -1, userInfo: [NSLocalizedDescriptionKey: "No barcode detected"]))

        viewModel.processBarcode(createMockImage())

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertEqual(viewModel.errorMessage, "No barcode detected")
        XCTAssertFalse(viewModel.isShowingReview)
    }

    // MARK: - Batch Process Scan Tests

    func test_processScan_success_uploadsAndCallsVision() async throws {
        let expectedResults = [["title": "Scanned Product", "confidence": 0.9]]
        mockScanService.uploadImageResult = .success(URL(string: "https://example.com/image.jpg")!)
        mockScanService.callVisionFunctionResult = .success(expectedResults)

        viewModel.selectedImages = [createMockImage()]
        viewModel.processScan()

        try await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertFalse(viewModel.isUploading)
        XCTAssertEqual(viewModel.scanResults.count, 1)
        XCTAssertTrue(viewModel.showingReview)
        XCTAssertNil(viewModel.uploadError)
    }

    func test_processScan_uploadFailure_setsUploadError() async throws {
        mockScanService.uploadImageResult = .failure(NSError(domain: "Test", code: -1, userInfo: [NSLocalizedDescriptionKey: "Upload failed"]))

        viewModel.selectedImages = [createMockImage()]
        viewModel.processScan()

        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertFalse(viewModel.isUploading)
        XCTAssertEqual(viewModel.uploadError, "Upload failed")
        XCTAssertFalse(viewModel.showingReview)
    }

    func test_processScan_noImages_doesNothing() {
        viewModel.selectedImages = []
        viewModel.processScan()

        XCTAssertFalse(viewModel.isUploading)
    }

    // MARK: - Add to Inventory Tests

    func test_addToInventory_success_clearsStateAndCallsService() async throws {
        setMockAuthUser()
        mockInventoryService.addItemResult = .success(())

        let result = createScanResult(title: "Scanned Item", category: "Food", brand: "Brand")

        viewModel.barcodeResult = "1234567890123"
        viewModel.visionResults = [result]
        viewModel.isShowingReview = true

        viewModel.addToInventory(result)

        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertTrue(viewModel.visionResults.isEmpty)
        XCTAssertNil(viewModel.barcodeResult)
        XCTAssertFalse(viewModel.isShowingReview)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(mockInventoryService.addedItemData.count, 1)
    }

    func test_addToInventory_failure_setsErrorMessage() async throws {
        setMockAuthUser()
        mockInventoryService.addItemResult = .failure(NSError(domain: "Test", code: -1, userInfo: [NSLocalizedDescriptionKey: "Save failed"]))

        let result = createScanResult()
        viewModel.barcodeResult = "1234567890123"
        viewModel.addToInventory(result)

        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertEqual(viewModel.errorMessage, "Failed to save item: Save failed")
    }

    func test_addToInventory_itemDataContainsRequiredFields() async throws {
        setMockAuthUser(uid: "user123", email: "test@example.com")
        mockInventoryService.addItemResult = .success(())

        let result = createScanResult(title: "Test Product", category: "Snacks", brand: "TestBrand")
        viewModel.barcodeResult = "9876543210987"
        viewModel.addToInventory(result)

        try await Task.sleep(nanoseconds: 100_000_000)

        let addedData = mockInventoryService.addedItemData.last!
        XCTAssertEqual(addedData["displayName"] as? String, "Test Product")
        XCTAssertEqual(addedData["category"] as? String, "Snacks")
        XCTAssertEqual(addedData["brand"] as? String, "TestBrand")
        XCTAssertEqual(addedData["source"] as? String, ItemSource.photoScan.rawValue)
        XCTAssertEqual(addedData["ownerType"] as? String, OwnerType.user.rawValue)
        XCTAssertEqual(addedData["createdBy"] as? String, "test@example.com")
        XCTAssertEqual(addedData["ownerId"] as? String, "user123")
        XCTAssertEqual(addedData["barcode"] as? String, "9876543210987")
    }

    func test_addToInventory_noUser_missingOwnerId() async throws {
        mockInventoryService.addItemResult = .success(())

        let result = createScanResult()
        viewModel.addToInventory(result)

        try await Task.sleep(nanoseconds: 100_000_000)

        let addedData = mockInventoryService.addedItemData.last!
        XCTAssertNil(addedData["ownerId"])
        XCTAssertEqual(addedData["createdBy"] as? String, "unknown")
    }

    // MARK: - Reset Tests

    func test_reset_clearsAllState() {
        viewModel.isShowingImagePicker = true
        viewModel.isProcessing = true
        viewModel.visionResults = [createScanResult()]
        viewModel.barcodeResult = "12345"
        viewModel.errorMessage = "Some error"
        viewModel.isShowingReview = true
        viewModel.selectedImages = [createMockImage()]
        viewModel.uploadError = "Upload error"
        viewModel.isUploading = true
        viewModel.scanResults = [createScanResult()]
        viewModel.showingReview = true

        viewModel.reset()

        XCTAssertFalse(viewModel.isShowingImagePicker)
        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertTrue(viewModel.visionResults.isEmpty)
        XCTAssertNil(viewModel.barcodeResult)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isShowingReview)
        XCTAssertTrue(viewModel.selectedImages.isEmpty)
        XCTAssertNil(viewModel.uploadError)
        XCTAssertFalse(viewModel.isUploading)
        XCTAssertTrue(viewModel.scanResults.isEmpty)
        XCTAssertFalse(viewModel.showingReview)
    }

    // MARK: - ScanResult Tests

    func test_scanResult_initializesFromDictionary() {
        let dict: [String: Any] = [
            "title": "Test Product",
            "summary": "A test product",
            "brand": "TestBrand",
            "category": "Food",
            "confidence": 0.95
        ]

        let result = ScanResult(dictionary: dict)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.title, "Test Product")
        XCTAssertEqual(result?.summary, "A test product")
        XCTAssertEqual(result?.brand, "TestBrand")
        XCTAssertEqual(result?.category, "Food")
        XCTAssertEqual(result?.confidence, 0.95)
    }

    func test_scanResult_nilOnMissingTitle() {
        let dict: [String: Any] = [
            "summary": "No title",
            "brand": "TestBrand"
        ]

        let result = ScanResult(dictionary: dict)

        XCTAssertNil(result)
    }

    func test_scanResult_optionalFieldsCanBeMissing() {
        let dict: [String: Any] = [
            "title": "Minimal Product"
        ]

        let result = ScanResult(dictionary: dict)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.title, "Minimal Product")
        XCTAssertNil(result?.summary)
        XCTAssertNil(result?.brand)
        XCTAssertNil(result?.category)
        XCTAssertNil(result?.confidence)
    }

    // MARK: - Memory Management Tests

    func test_viewModelDeallocated_cancelsOperations() {
        weak var weakViewModel: ScanViewModel?

        autoreleasepool {
            let vm = ScanViewModel(
                scanService: MockScanService(),
                inventoryService: MockInventoryService(),
                authManager: AuthManager.shared
            )
            weakViewModel = vm
            XCTAssertNotNil(weakViewModel)
        }

        XCTAssertNil(weakViewModel)
    }

    // MARK: - Published Property Tests

    func test_visionResultsPublisher_emitsChanges() {
        let expectation = XCTestExpectation(description: "Vision results published")
        var receivedResults: [[ScanResult]] = []

        viewModel.$visionResults
            .dropFirst()
            .sink { results in
                receivedResults.append(results)
                if receivedResults.count >= 2 { expectation.fulfill() }
            }
            .store(in: &cancellables)

        mockScanService.uploadImageResult = .success(URL(string: "https://example.com/image.jpg")!)
        mockScanService.callVisionFunctionResult = .success([["title": "Test", "confidence": 0.9]])

        viewModel.processImage(createMockImage())

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(receivedResults.count, 2)
        XCTAssertEqual(receivedResults.last?.count, 1)
    }

    func test_isProcessingPublisher_emitsChanges() {
        let expectation = XCTestExpectation(description: "Processing published")
        var receivedStates: [Bool] = []

        viewModel.$isProcessing
            .dropFirst()
            .sink { isProcessing in
                receivedStates.append(isProcessing)
                if receivedStates.count >= 2 { expectation.fulfill() }
            }
            .store(in: &cancellables)

        mockScanService.uploadImageResult = .success(URL(string: "https://example.com/image.jpg")!)
        mockScanService.callVisionFunctionResult = .success([["title": "Test", "confidence": 0.9]])

        viewModel.processImage(createMockImage())

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(receivedStates, [true, false])
    }
}

// MARK: - Mock Classes

final class MockScanService: ScanServiceProtocol {
    var uploadImageResult: Result<URL, Error> = .success(URL(string: "https://example.com")!)
    var callVisionFunctionResult: Result<[[String: Any]], Error> = .success([])
    var scanBarcodeResult: Result<String, Error> = .success("123456789")

    func uploadImage(_ image: UIImage, completion: @escaping (Result<URL, Error>) -> Void) {
        completion(uploadImageResult)
    }

    func callVisionFunction(with imageURL: URL, completion: @escaping (Result<[[String: Any]], Error>) -> Void) {
        completion(callVisionFunctionResult)
    }

    func scanBarcode(from image: UIImage, completion: @escaping (Result<String, Error>) -> Void) {
        completion(scanBarcodeResult)
    }
}

final class MockInventoryService: InventoryServiceProtocol {
    var addItemResult: Result<Void, Error> = .success(())
    var addItemsResult: Result<Void, Error> = .success(())
    var updateItemResult: Result<Void, Error> = .success(())
    var deleteItemResult: Result<Void, Error> = .success(())

    var addedItemData: [[String: Any]] = []

    func addItem(_ item: [String: Any], completion: @escaping (Result<Void, Error>) -> Void) {
        addedItemData.append(item)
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