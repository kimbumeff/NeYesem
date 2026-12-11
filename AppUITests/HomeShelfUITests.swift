import XCTest

/// "Önce bunları kullan": tapping an item lists the recipes that use it.
final class HomeShelfUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test63_shelfItemOpensItsRecipes() {
        let app = nyLaunchApp()
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: 10))

        // The UI-test seed makes yoğurt go off tomorrow, so it sits on the shelf.
        let item = app.buttons.matching(identifier: "home_shelf_item")
            .matching(NSPredicate(format: "label CONTAINS 'Yoğurt'")).firstMatch
        XCTAssertTrue(app.nyScrollTo(item, maxSwipes: 8), "Yoğurt should be on the shelf")
        item.nyTapWhenHittable()

        XCTAssertTrue(app.descendants(matching: .any)["ingredient_recipes"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Yoğurt ile yapılanlar'")).firstMatch
            .waitForExistence(timeout: 5))
        nySnapshot("63-malzeme-tarifleri")
    }
}
