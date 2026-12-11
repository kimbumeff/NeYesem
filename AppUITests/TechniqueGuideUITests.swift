import XCTest

/// Mutfak rehberi → Teknik Rehberleri → a guide: the list rows and the detail show artwork.
final class TechniqueGuideUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test60_techniqueGuideShowsArtwork() {
        let app = nyLaunchApp()
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: 10))

        let guide = app.buttons["home_kitchen_guide"]
        XCTAssertTrue(app.nyScrollTo(guide, maxSwipes: 12), "Home should link to Mutfak rehberi")
        _ = app.nyDragIntoView(guide) // last row on home: may not reach mid-screen
        guide.nyTapWhenHittable()

        let techniques = app.buttons["hub.techniques"]
        XCTAssertTrue(techniques.waitForExistence(timeout: 5))
        techniques.nyTapWhenHittable()
        XCTAssertTrue(app.navigationBars["Teknik Rehberleri"].waitForExistence(timeout: 5))
        nySnapshot("60-teknik-rehberleri")

        let chopping = app.buttons["technique.dograma-teknikleri"]
        XCTAssertTrue(app.nyScrollUntilExists(chopping, maxSwipes: 12), "The chopping guide should be listed")
        _ = app.nyDragIntoView(chopping)
        chopping.nyTapWhenHittable()
        XCTAssertTrue(app.descendants(matching: .any)["technique.detail.dograma-teknikleri"].waitForExistence(timeout: 5))
        nySnapshot("61-teknik-detay")
    }
}
