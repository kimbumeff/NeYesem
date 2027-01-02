import XCTest

/// AI Şef with the mock service: generate → review → save → find it in Tarifler.
final class ChefUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-mockCloudPlan", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    func test30_chefGeneratesAndSavesRecipe() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))

        let openChef = app.buttons["open_chef"]
        XCTAssertTrue(openChef.waitForExistence(timeout: 5))
        openChef.tap()

        let generate = app.buttons["chef_generate"]
        XCTAssertTrue(generate.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Bugün sana ne pişireyim?"].exists)
        XCTAssertTrue(generate.isEnabled, "Recent perishables from the seeded pantry should be preselected")
        snapshot("30-ai-sef")
        generate.tap()

        let title = app.staticTexts["Fırında Sebzeli Omlet"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 15), "Mock chef should return Fırında Sebzeli Omlet")
        XCTAssertTrue(app.descendants(matching: .any)["chef_ai_banner"].waitForExistence(timeout: 5))
        snapshot("31-ai-sef-sonuc")

        let save = app.buttons["chef_save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        let savedState = expectation(for: NSPredicate(format: "label CONTAINS 'Kaydedildi'"), evaluatedWith: save)
        // CI simulators can be slow to re-render the bottom bar after the store updates.
        wait(for: [savedState], timeout: 20)

        let close = app.buttons["chef_close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 5))

        app.buttons["Tüm Tarifler"].nyTapWhenHittable()
        // The list is lazy; search instead of relying on the row being on screen.
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Sebzeli Omlet")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Fırında Sebzeli Omlet'")).firstMatch
            .waitForExistence(timeout: 5), "Saved AI recipe should be listed under Tüm Tarifler")
    }

    func test32_chefModesShapeTheRequest() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))
        let openChef = app.buttons["open_chef"]
        XCTAssertTrue(openChef.waitForExistence(timeout: 5))
        openChef.tap()
        XCTAssertTrue(app.buttons["chef_generate"].waitForExistence(timeout: 5))

        // The seeded yoğurt goes off tomorrow, so "use it up" is available and lists it.
        // The mode tiles sit below the ingredient chips, under the pinned "Tarif oluştur" panel:
        // a tap there lands on the panel, so bring each tile into the open part of the screen.
        let useSoon = app.descendants(matching: .any)["chef_mode_use_soon"].firstMatch
        XCTAssertTrue(useSoon.waitForExistence(timeout: 5))
        XCTAssertTrue(app.nyDragIntoView(useSoon), "Use-it-up tile should be reachable above the bottom panel")
        let soonList = app.descendants(matching: .any)["chef_use_soon_list"].firstMatch
        // iPad: the first tap can land while the grid is still settling after the drag; retry once.
        var opened = useSoon.nyTap(revealing: soonList)
        if !opened {
            app.nyDragIntoView(useSoon)
            opened = useSoon.nyTap(revealing: soonList)
        }
        XCTAssertTrue(opened, "Use-it-up should open its list")
        XCTAssertTrue(soonList.label.contains("Yoğurt"), "Use-it-up should list the seeded yoğurt")

        let kids = app.descendants(matching: .any)["chef_mode_kids"].firstMatch
        XCTAssertTrue(kids.waitForExistence(timeout: UITestTimeout.short))
        app.nyDragIntoView(kids)
        kids.tap()

        let leftovers = app.descendants(matching: .any)["chef_mode_leftovers"].firstMatch
        XCTAssertTrue(leftovers.waitForExistence(timeout: UITestTimeout.short))
        app.nyDragIntoView(leftovers)
        leftovers.tap()
        XCTAssertTrue(app.descendants(matching: .any)["chef_leftover_input"].firstMatch.waitForExistence(timeout: 5))
        snapshot("32-ai-sef-modlar")

        app.buttons["chef_generate"].nyTapWhenHittable()
        let title = app.staticTexts["Fırında Sebzeli Omlet"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 15), "Mock chef should still answer with modes on")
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
