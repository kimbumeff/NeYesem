import XCTest

/// Recipe import (pasted text → mock AI → editable preview → Tariflerim) and dish photo analysis
/// (sample plate → mock AI → nutrition card → similar recipes). Uses MockAIService under -uiTesting.
///
/// Entry points: Profil → "Linkten tarif ekle" (`profile_recipe_import`) and
/// "Tabağımı analiz et" (`profile_dish_analysis`), both pushed screens.
final class ImportUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        if !name.contains("StructuredNote") && !name.contains("LocalDish") { app.launchArguments.append("-mockCloudPlan") }
        app.launch()
    }

    func testStructuredNoteWithoutCloudConsent() {
        app.terminate()
        app.launchArguments.append("-testAIConsent")
        app.launch()
        openProfile()
        let entry = app.buttons["profile_recipe_import"]
        scrollUntilHittable(entry)
        entry.tap()
        let input = app.textViews["import_input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Salata\nMalzemeler:\n2 adet domates\n1 adet salatalık\nYapılışı:\nYıka.\nDoğra.")
        app.buttons["import_submit"].nyTapWhenHittable()
        XCTAssertTrue(app.textFields["import_title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["import_title"].value as? String, "Salata")
        XCTAssertTrue(app.descendants(matching: .any)["import_source"].label.contains("CİHAZDA OKUNDU"))
    }

    func testImportRequiresGeminiPermission() {
        app.terminate()
        app.launchArguments.append("-testAIConsent")
        app.launch()
        openProfile()
        let entry = app.buttons["profile_recipe_import"]
        scrollUntilHittable(entry)
        entry.tap()
        let input = app.textViews["import_input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Mercimek çorbası: 1 su bardağı kırmızı mercimek, 1 soğan, 1 havuç. Kavur, haşla, blenderdan geçir.")
        app.buttons["import_submit"].tap()
        let error = app.staticTexts["import_error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertTrue(error.label.contains("OpenAI"))
        XCTAssertFalse(app.buttons["import_save"].exists)
    }

    func test01_importPastedTextSavesToMyRecipes() {
        openProfile()
        let importEntry = app.buttons["profile_recipe_import"]
        scrollUntilHittable(importEntry)
        importEntry.tap()

        let input = app.textViews["import_input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Mercimek çorbası: 1 su bardağı kırmızı mercimek, 1 soğan, 1 havuç. Kavur, haşla, blenderdan geçir.")
        snapshot("import-01-giris")

        let submit = app.buttons["import_submit"]
        XCTAssertTrue(submit.isEnabled)
        submit.tap()

        let save = app.buttons["import_save"]
        XCTAssertTrue(save.waitForExistence(timeout: 15), "Mock AI should return a recipe preview")
        let title = app.textFields["import_title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Ev Usulü Mercimek Çorbası")
        XCTAssertTrue(app.descendants(matching: .any)["import_source"].exists)
        snapshot("import-02-onizleme")

        save.tap()
        XCTAssertTrue(app.navigationBars["Tarif içe aktar"].waitForExistence(timeout: 10),
                      "Saving should pop back to the import screen, not further")
        XCTAssertTrue(app.descendants(matching: .any)["import_saved_banner"].waitForExistence(timeout: 10))
        snapshot("import-03-kaydedildi")

        // Back to Profil, then into the library.
        app.navigationBars["Tarif içe aktar"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 5))
        let library = app.buttons["profile_library"]
        scrollUntilHittable(library)
        library.tap()
        XCTAssertTrue(app.buttons["Tariflerim"].waitForExistence(timeout: 5))
        app.buttons["Tariflerim"].nyTapWhenHittable()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ev Usulü Mercimek Çorbası'")).firstMatch
            .waitForExistence(timeout: 5), "Imported recipe should be listed under Tariflerim")
    }

    func testLocalDish() {
        openProfile()
        let open = app.buttons["profile_dish_analysis"]
        scrollUntilHittable(open)
        open.tap()
        let query = app.textFields["local_dish_search"]
        query.nyTapWhenHittable()
        query.typeText("Menemen")
        let match = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen' AND label CONTAINS 'kcal'")).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["dish_analyze"].exists)
    }

    func test02_dishAnalysisShowsNutritionAndSimilarRecipes() {
        openProfile()
        let open = app.buttons["profile_dish_analysis"]
        scrollUntilHittable(open)
        open.tap()

        let sample = app.buttons["dish_sample"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5))
        sample.tap()

        let analyze = app.buttons["dish_analyze"]
        XCTAssertTrue(analyze.waitForExistence(timeout: 5))
        XCTAssertTrue(analyze.isEnabled)
        analyze.tap()

        let name = app.staticTexts["dish_name"]
        XCTAssertTrue(name.waitForExistence(timeout: 15), "Mock analysis should show the dish")
        XCTAssertEqual(name.label, "Menemen")
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'tahmini değerlerdir'")).firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)["dish_kcal"].exists)
        snapshot("dish-01-sonuc")

        let similar = app.buttons["dish_similar"]
        scrollUntilHittable(similar)
        similar.tap()
        let menemen = app.buttons["dish_similar_menemen"]
        scrollUntilHittable(menemen)
        snapshot("dish-02-benzer")

        XCTAssertTrue(app.descendants(matching: .any)["dish_history_item"].firstMatch.waitForExistence(timeout: 5),
                      "The analysis should be kept in the history")
    }

    // MARK: Helpers

    private func openProfile() {
        let profile = app.buttons["Profil ve tercihler"]
        XCTAssertTrue(profile.waitForExistence(timeout: 10))
        profile.tap()
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 5))
    }

    private func scrollUntilHittable(_ element: XCUIElement, maxSwipes: Int = 8) {
        // The similar-recipes list appears after a short load; swiping before it exists can
        // scroll past it (flaky in the light pass while dark and store passed).
        _ = element.waitForExistence(timeout: 3)
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(element.waitForExistence(timeout: 5))
    }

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
