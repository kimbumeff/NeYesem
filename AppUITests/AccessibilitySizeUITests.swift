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
        print("AX5 phase: open recipes")
        app.nyOpenTab("Tarifler")
        // Find the known container directly, without asking XCTest to enumerate every match.
        print("AX5 phase: locate discovery_mode")
        let mode = app.descendants(matching: .any).matching(identifier: "discovery_mode").firstMatch
        XCTAssertTrue(mode.waitForExistence(timeout: 10),
                      "The mode choice should stay reachable at AX5 (stacked segments)")
        print("AX5 phase: validate layout")
        var previous: CGRect?
        for title in ["Dolabımdakilerle", "1 Malzeme Al", "Tüm Tarifler"] {
            let option = mode.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
            XCTAssertTrue(option.waitForExistence(timeout: 10), title)
            let frame = option.frame
            print("AX5 frame", title, frame)
            XCTAssertFalse(frame.isEmpty, title)
            if let previous { XCTAssertLessThanOrEqual(previous.maxY, frame.minY, title) }
            previous = frame
        }
        print("AX5 phase: capture")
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
