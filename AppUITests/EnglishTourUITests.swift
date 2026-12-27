import XCTest

/// Roadmap #93: the main screens in English, for checking clipped or untranslated text.
/// Each test launches fresh in `en` so one failure does not hide the other screens.
/// Screenshots: `en-01-home` … `en-08-profile`.
final class EnglishTourUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: UITestTimeout.long))
    }

    func test01_homeAndRecipes() {
        XCTAssertTrue(app.nyTab("Home").waitForExistence(timeout: UITestTimeout.long), "English tab titles")
        XCTAssertTrue(app.buttons["home_cta"].waitForExistence(timeout: UITestTimeout.standard))
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: UITestTimeout.standard))
        nySnapshot("en-01-home")

        app.nyOpenTab("Recipes")
        let menemen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(menemen.waitForExistence(timeout: UITestTimeout.standard))
        nySnapshot("en-02-recipes")

        menemen.nyTapWhenHittable()
        let start = app.buttons["start_cooking"]
        XCTAssertTrue(start.waitForExistence(timeout: UITestTimeout.standard))
        nySnapshot("en-03-recipe-detail")

        // At the default text size, allow space beyond the 160 pt capsule
        // and its 8 pt gap for a single-line localized unit.
        let servings = app.descendants(matching: .any)["servings_value"].firstMatch
        XCTAssertTrue(app.nyDragIntoView(servings, above: start))
        XCTAssertGreaterThanOrEqual(servings.frame.width, 200)
        XCTAssertLessThanOrEqual(servings.frame.height, 45)
        XCTAssertTrue(app.frame.contains(servings.frame))
        nySnapshot("servings-en")
        let eggs = app.nyElement(labelContaining: "4 pcs")
        XCTAssertTrue(app.nyDragIntoView(eggs, above: start), "Show the localized ingredient count")

        start.nyTapWhenHittable()
        XCTAssertTrue(app.buttons["cooking_read_aloud"].waitForExistence(timeout: UITestTimeout.standard))
        nySnapshot("en-04-cooking")
    }

    func test02_pantryShoppingAdd() {
        app.nyOpenTab("My Pantry")
        XCTAssertTrue(app.buttons["inventory_add"].waitForExistence(timeout: UITestTimeout.standard))
        nySnapshot("en-05-pantry")

        app.nyOpenTab("Shopping")
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: UITestTimeout.standard))
        nySnapshot("en-06-shopping")

        app.nyTab("Add").nyTapWhenHittable()
        XCTAssertTrue(app.buttons["quick_domates"].waitForExistence(timeout: UITestTimeout.standard))
        nySnapshot("en-07-add")
    }

    func test03_profile() {
        app.buttons["home_profile"].nyTapWhenHittable()
        let gluten = app.descendants(matching: .any)["allergy_gluten"]
        XCTAssertTrue(app.nyScrollUntilExists(gluten), "Profile should open")
        nySnapshot("en-08-profile")
    }
}
