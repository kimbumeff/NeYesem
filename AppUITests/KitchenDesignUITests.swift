import XCTest
#if targetEnvironment(simulator)
import StoreKitTest

/// Exercise the actual tabs and profile, with the seeded pantry and no network account.
final class KitchenDesignUITests: XCTestCase {
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    private func launch(extra: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", isPad ? "(en)" : "(tr)",
                               "-AppleLocale", isPad ? "en_US" : "tr_TR"] + extra
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: UITestTimeout.long))
        return app
    }

    func testRecommendationAndShuffle() {
        let app = launch(extra: ["-kitchenLunchFixture"])
        let shuffle = app.buttons["home_shuffle"]
        XCTAssertTrue(shuffle.nyWaitUntilHittable())
        let suggestion = app.buttons["home_cta"]
        let before = suggestion.value as? String
        XCTAssertTrue(before?.contains(isPad ? "1 ingredient missing" : "1 malzeme eksik") == true,
                      "Must reproduce the missing-ingredient recommendation before switching")
        nySnapshot("design-home")
        shuffle.tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let next = suggestion.value as? String else { return false }
            return !next.isEmpty && next != before
        }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [changed], timeout: 8), .completed)
        XCTAssertNotEqual(suggestion.value as? String, before)
        nySnapshot("design-shuffle")
        app.buttons["home_open_recipe"].nyTapWhenHittable()
        XCTAssertTrue(app.buttons["start_cooking"].nyWaitUntilHittable())
        nySnapshot("design-detail")
    }

    func testRecipeSelection() {
        let app = launch()
        app.nyOpenTab(isPad ? "Recipes" : "Tarifler")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(row.nyWaitUntilHittable())
        nySnapshot("design-recipes")
        row.tap()
        XCTAssertTrue(app.buttons["start_cooking"].nyWaitUntilHittable())
        nySnapshot("design-menemen")
    }

    func testProfileRestoreReachable() throws {
        let url = try XCTUnwrap(Bundle(for: KitchenDesignUITests.self).url(forResource: "NeYesem", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.disableDialogs = true
        defer { session.resetToDefaultState() }
        let app = launch(extra: ["-localStoreKitTest"])
        app.buttons["home_profile"].nyTapWhenHittable()
        let restore = app.buttons["premium_restore"]
        XCTAssertTrue(app.nyDragIntoView(restore))
        let plan = app.descendants(matching: .any).matching(identifier: "premium_plan").firstMatch
        XCTAssertTrue(plan.waitForExistence(timeout: 8))
        XCTAssertEqual(plan.value as? String, isPad ? "Free" : "Ücretsiz")
        XCTAssertGreaterThanOrEqual(restore.frame.height, 44)
        nySnapshot("design-profile")
    }

    func testAdaptiveHome() {
        let app = launch(extra: ["-kitchenLunchFixture", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.buttons["home_cta"].waitForExistence(timeout: UITestTimeout.long))
        nySnapshot("design-large")
        let open = app.buttons["home_open_recipe"]
        XCTAssertTrue(app.nyDragIntoView(open))
        nySnapshot("design-large-button")
        open.nyTapWhenHittable()
        XCTAssertTrue(app.buttons["start_cooking"].nyWaitUntilHittable())
        nySnapshot("design-large-detail")
    }
}
#endif
