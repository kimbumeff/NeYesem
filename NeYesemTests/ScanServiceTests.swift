import XCTest
import FirebaseStorage
import FirebaseFunctions
@testable import NeYesem

class ScanServiceTests: XCTestCase {
    var sut: ScanService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        // Put setup code here. This method is called before the invocation of each test method in the class.
        sut = ScanService.shared
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
        sut = nil
        try super.tearDownWithError()
    }

    func testUploadImage() throws {
        // This is an example of a functional test case.
        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // This test will fail because we need to mock FirebaseStorage.
        // TODO: Implement mock for FirebaseStorage and FirebaseFunctions
        let image = UIImage(systemName: "photo")!
        let expectation = self.expectation(description: "Upload image")

        sut.uploadImage(image) { result in
            switch result {
            case .success(let url):
                XCTAssertNotNil(url)
                expectation.fulfill()
            case .failure(let error):
                XCTFail("Upload failed with error: \(error.localizedDescription)")
                expectation.fulfill()
            }
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testCallVisionFunction() throws {
        // TODO: Implement mock for FirebaseFunctions
        let url = URL(string: "https://example.com/image.jpg")!
        let expectation = self.expectation(description: "Call vision function")

        sut.callVisionFunction(with: url) { result in
            switch result {
            case .success:
                expectation.fulfill()
            case .failure(let error):
                XCTFail("Vision function call failed with error: \(error.localizedDescription)")
                expectation.fulfill()
            }
        }

        wait(for: [expectation], timeout: 5.0)
    }
}