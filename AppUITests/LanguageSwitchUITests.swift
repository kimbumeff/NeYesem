import XCTest

/// Türkçe / English choice on the first onboarding page switches the whole app at once:
/// interface strings and the bundled recipe content.
final class LanguageSwitchUITests: XCTestCase {
    override func setUpWithError() throws {
        // Check every kind of text separately, so one run shows which ones switched.
        continueAfterFailure = true
    }

    func testUnsupportedLanguageUsesEnglishBrandEvenInTurkey() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_TR"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: UITestTimeout.long))
        XCTAssertTrue(app.nyTab("Home").exists)
    }

    func testEnglishInternalDisplayName() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: UITestTimeout.long))
        XCTAssertTrue(app.nyTab("Home").exists)
        nySnapshot("internal-en")
    }

    func testTurkishBrandOutsideTurkey() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_US"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: UITestTimeout.long))
        XCTAssertTrue(app.nyTab("Ana Sayfa").exists)
        nySnapshot("internal-tr")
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
        // String(appLocalized:) values: the primary button ("Başlayalım") and the page header.
        let next = app.buttons["onboarding_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertEqual(next.label, "Let's go", "The primary button should switch to English")
        XCTAssertTrue(app.staticTexts["Find what to cook with what you have"].waitForExistence(timeout: 3),
                      "The page header should switch to English")
        nySnapshot("64-dil-secimi")

        skip.nyTapWhenHittable()
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: UITestTimeout.long))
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
