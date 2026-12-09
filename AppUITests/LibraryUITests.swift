import XCTest

/// Recipe library: favoriting from the recipe screen shows up under Profil → Favorilerim,
/// and personal notes are saved on the recipe. Every run starts with an empty in-memory library.
final class LibraryUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    func test01_favoriteAppearsInLibrary() {
        openMenemen()

        let heart = app.buttons["favorite_toggle"]
        XCTAssertTrue(heart.waitForExistence(timeout: 5))
        XCTAssertEqual(heart.label, "Favorilere ekle")
        heart.tap()
        let filled = expectation(for: NSPredicate(format: "label == 'Favorilerden çıkar'"), evaluatedWith: heart)
        wait(for: [filled], timeout: 5)
        snapshot("library-01-favori")

        app.nyTab("Ana Sayfa").tap()
        let profile = app.buttons["Profil ve tercihler"]
        XCTAssertTrue(profile.waitForExistence(timeout: 5))
        profile.tap()
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 5))

        let library = app.buttons["profile_library"]
        scrollUntilHittable(library)
        library.tap()

        let favorite = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(favorite.waitForExistence(timeout: 5), "Favorited recipe should be listed in Favoriler")
        snapshot("library-02-favorilerim")

        favorite.tap()
        XCTAssertTrue(app.navigationBars["Menemen"].waitForExistence(timeout: 5), "Library tiles open the recipe")
    }

    func test02_noteIsSavedOnRecipe() {
        openMenemen()

        let edit = app.buttons["recipe_note_edit"]
        scrollUntilHittable(edit)
        // The note row sits near the "Pişirmeye başla" bar; a tap under it would start cooking.
        XCTAssertTrue(app.nyDragIntoView(edit, above: app.buttons["start_cooking"]), "Not ekle should be clear of the bottom bar")
        let editor = app.textViews["recipe_note_editor"]
        XCTAssertTrue(edit.nyTap(revealing: editor), "Note editor should open")
        app.buttons["recipe_note_star_4"].nyTapWhenHittable()
        editor.tap()
        editor.typeText("Biraz daha az tuz")
        app.buttons["recipe_note_save"].nyTapWhenHittable()

        let saved = app.staticTexts["recipe_note_text"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertEqual(saved.label, "Biraz daha az tuz")
        snapshot("library-03-not")
    }

    // MARK: Helpers

    private func openMenemen() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 5))
        let menemen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(menemen.waitForExistence(timeout: 5), "Seeded pantry should make Menemen cookable")
        menemen.tap()
        XCTAssertTrue(app.navigationBars["Menemen"].waitForExistence(timeout: 5))
    }

    private func scrollUntilHittable(_ element: XCUIElement, maxSwipes: Int = 8) {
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
