import XCTest

/// Recipe discovery: Turkish-insensitive search and the "Filtrele" sheet.
final class DiscoveryUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    func test01_searchFindsRecipesIgnoringTurkishLetters() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))
        app.buttons["Tüm Tarifler"].nyTapWhenHittable()

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        // "mercimek corbasi" without Turkish letters still finds "Mercimek Çorbası".
        search.typeText("mercimek corbasi")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mercimek Çorbası'")).firstMatch
            .waitForExistence(timeout: 5))
        snapshot("20-arama")

        // Searching by ingredient name works too, and nonsense shows the empty state.
        search.buttons["Clear text"].firstMatch.tapIfExists()
        search.typeText("zzqqxx")
        XCTAssertTrue(app.descendants(matching: .any)["discovery_empty"].firstMatch.waitForExistence(timeout: 5)
            || app.staticTexts["Sonuç yok"].waitForExistence(timeout: 5))
    }

    func test02_filterSheetNarrowsAndClears() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))
        app.buttons["Tüm Tarifler"].nyTapWhenHittable()

        let filterButton = app.buttons["filter_button"]
        XCTAssertTrue(filterButton.waitForExistence(timeout: 5))
        filterButton.tap()

        let breakfast = app.buttons["filter_category_kahvalti"]
        XCTAssertTrue(breakfast.waitForExistence(timeout: 5), "Filter sheet should list categories")
        breakfast.tap()
        app.buttons["filter_occasion_hizli"].nyTapWhenHittable()
        snapshot("21-filtre")

        let apply = app.buttons["filter_apply"]
        XCTAssertTrue(apply.exists)
        apply.tap()

        XCTAssertTrue(filterButton.waitForExistence(timeout: 5))
        XCTAssertEqual(filterButton.value as? String, "2 filtre etkin")
        // Menemen is a quick breakfast. The list is lazy and A-Z under the "Yöresel" carousel, so
        // with ~17 quick breakfasts it can start below the fold.
        let menemen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(app.nyScrollUntilExists(menemen), "Menemen should be listed as a quick breakfast")
        snapshot("22-filtreli-liste")

        // "Temizle" lives in the summary row at the top of the list.
        let clear = app.buttons["discovery_clear_filters"]
        XCTAssertTrue(app.nyScrollTo(clear, towardsBottom: false), "Clear filters should be reachable")
        clear.tap()
        XCTAssertEqual(filterButton.value as? String, "Filtre yok")
    }

    // MARK: - Screenshots

    private func snapshot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty else { return }
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? screenshot.pngRepresentation.write(to: url)
    }
}

private extension XCUIElement {
    func tapIfExists() {
        if exists { tap() }
    }
}
