import XCTest

/// Seeded Menemen starts at two servings. No recipient is selected and nothing is sent.
final class ShareRegressionUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testRecipeShareFollowsTurkishServings() {
        checkRecipeShare(english: false)
    }

    func testRecipeShareFollowsEnglishServings() {
        checkRecipeShare(english: true)
    }

    private func checkRecipeShare(english: Bool) {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", english ? "(en)" : "(tr)",
                               "-AppleLocale", english ? "en_US" : "tr_TR"]
        app.launch()
        defer { app.terminate() }
        app.nyOpenTab(english ? "Recipes" : "Tarifler", timeout: UITestTimeout.long)
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch.nyTapWhenHittable()
        let share = app.buttons["recipe_share"]
        let control = app.descendants(matching: .any)["servings_value"].firstMatch
        let start = app.buttons["start_cooking"]
        let detail = start.waitForExistence(timeout: UITestTimeout.long)
        let ready = detail && share.waitForExistence(timeout: UITestTimeout.long)
        nySnapshot(english ? "share-en" : "share-tr")
        if !ready {
            let controls = app.buttons.allElementsBoundByIndex.prefix(12).map { $0.identifier }
            print("Share QA detail=\(detail) controls=\(controls)")
        }
        XCTAssertTrue(detail, "Recipe detail must open")
        XCTAssertTrue(ready, "Share action must be available")
        XCTAssertEqual(share.label, english ? "Share recipe" : "Tarifi paylaş")

        func assertMessage(_ count: Int) {
            let suffix = english ? "serves \(count)." : "\(count) kişilik."
            let expected = NSPredicate(format: "value CONTAINS %@ AND value ENDSWITH %@", "Menemen", suffix)
            let ready = XCTNSPredicateExpectation(predicate: expected, object: share)
            XCTAssertEqual(XCTWaiter().wait(for: [ready], timeout: UITestTimeout.standard), .completed,
                           "Share text must use the visible serving count and language")
        }

        XCTAssertTrue(app.nyDragIntoView(control, above: start))
        assertMessage(2)
        // QuantityStepper is one VoiceOver control. The + button is the last 44 pt
        // of the 160 pt capsule, before the localized unit.
        control.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: 138, dy: 0)).tap()
        let reset = app.buttons["servings_reset"]
        XCTAssertTrue(reset.waitForExistence(timeout: UITestTimeout.standard))
        assertMessage(3)
        XCTAssertTrue(app.nyDragIntoView(reset, above: start))
        reset.nyTapWhenHittable()
        assertMessage(2)
    }
}
