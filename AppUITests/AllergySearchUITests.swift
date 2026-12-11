import XCTest

/// Allergens leave suggestions but stay searchable, marked with a warning (cooking for guests).
final class AllergySearchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test62_searchShowsAllergenRecipesWithWarning() {
        let app = nyLaunchApp()
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: 10))

        app.buttons["Profil ve tercihler"].nyTapWhenHittable()
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 5))
        let gluten = app.descendants(matching: .any)["allergy_gluten"]
        XCTAssertTrue(app.nyScrollUntilExists(gluten), "Allergy chips should be reachable in Profil")
        gluten.nyTapWhenHittable()
        app.buttons["Bitti"].nyTapWhenHittable()

        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Makarna")

        let warning = app.descendants(matching: .any)["recipe_allergen_warning"].firstMatch
        XCTAssertTrue(warning.waitForExistence(timeout: 8), "Gluten pasta should be found and marked")
        nySnapshot("62-alerjen-arama")
    }
}
