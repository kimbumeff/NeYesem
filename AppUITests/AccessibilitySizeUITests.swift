import XCTest

/// Roadmap #97: the main screens at the largest accessibility text size (AX5). Each screen must
/// still show its key control, and CI keeps a screenshot (`ax-…`) for the visual review of
/// clipped or overlapping text.
final class AccessibilitySizeUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = nyLaunchApp(arguments: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
    }

    func test01_homeAtLargestSize() {
        XCTAssertTrue(app.nyTab("Ana Sayfa").waitForExistence(timeout: 10))
        nySnapshot("ax-01-ana-sayfa")
    }

    func test02_recipesAtLargestSize() {
        app.nyOpenTab("Tarifler")
        XCTAssertTrue(app.descendants(matching: .any)["discovery_mode"].waitForExistence(timeout: 10),
                      "The mode choice should stay reachable at AX5 (stacked segments)")
        nySnapshot("ax-02-tarifler")
    }

    func test03_pantryAtLargestSize() {
        app.nyOpenTab("Dolabım")
        XCTAssertTrue(app.buttons["inventory_add"].waitForExistence(timeout: 10))
        nySnapshot("ax-03-dolabim")
    }

    func test04_shoppingAtLargestSize() {
        app.nyOpenTab("Alışveriş")
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        nySnapshot("ax-04-alisveris")
    }
}
