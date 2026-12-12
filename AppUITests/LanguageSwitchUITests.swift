import XCTest

/// Türkçe / English choice on the first onboarding page switches the whole app at once:
/// interface strings and the bundled recipe content.
final class LanguageSwitchUITests: XCTestCase {
    override func setUpWithError() throws {
        // Check every kind of text separately, so one run shows which ones switched.
        continueAfterFailure = true
    }

    func test64_choosingEnglishSwitchesInterfaceAndRecipes() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-showOnboarding"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Dolabındakilerle ne pişireceğini bul"].waitForExistence(timeout: 10))
        let english = app.buttons["language_en"]
        guard english.waitForExistence(timeout: 5) else {
            return XCTFail("The language choice should be on the first page")
        }
        english.tap()

        let skip = app.buttons["onboarding_skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        // SwiftUI string keys (Button("Geç")).
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 5), "SwiftUI keys should switch to English")
        // String(localized:) values (the page header).
        XCTAssertTrue(app.staticTexts["Find what to cook with what you have"].waitForExistence(timeout: 3),
                      "String(localized:) should switch to English")
        nySnapshot("64-dil-secimi")

        skip.nyTapWhenHittable()
        let recipesTab = app.nyTab("Recipes")
        XCTAssertTrue(recipesTab.waitForExistence(timeout: 10), "The tab bar should be in English")
        app.nyOpenTab(recipesTab.exists ? "Recipes" : "Tarifler")

        // Bundled content (recipe titles from content_en.json).
        let translated = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Turkish Scrambled Eggs'")).firstMatch
        XCTAssertTrue(translated.waitForExistence(timeout: 10), "Bundled recipe titles should be in English")
        nySnapshot("65-ingilizce-tarifler")
    }
}
