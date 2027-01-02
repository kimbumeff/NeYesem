import XCTest

/// Photo scan → review → pantry, driven with the UI-test sample photo and `MockAIService`.
/// Mock scan returns Süt 1 L, Yumurta 10 adet and Domates (no quantity, confidence 0.55).
final class ScanUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        if name.contains("testPrintedFood") { app.launchArguments += ["-printedFoodSample","-testAIConsent"] } else { app.launchArguments.append("-mockCloudPlan") }
        app.launch()
    }

    func test01_scanReviewAndConfirmAddsToPantry() {
        app.nyTab("Ekle").tap()
        let scanEntry = app.buttons["add_scan"]
        XCTAssertTrue(scanEntry.waitForExistence(timeout: 5))
        scanEntry.tap()

        let sample = app.buttons["scan_sample"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5))
        snapshot("20-tarama")
        sample.tap()

        let confirm = app.buttons["scan_confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 15), "Scan results should open the review screen")

        let milk = toggle(named: "Süt")
        let eggs = toggle(named: "Yumurta")
        let tomato = toggle(named: "Domates")
        XCTAssertTrue(milk.waitForExistence(timeout: 5))
        XCTAssertTrue(eggs.exists)
        XCTAssertTrue(tomato.exists)
        XCTAssertTrue(isOn(milk), "Confident items start selected")
        XCTAssertTrue(isOn(eggs), "Confident items start selected")
        XCTAssertFalse(isOn(tomato), "Doubtful items (confidence < 0.6) start unselected")
        XCTAssertEqual(confirm.label, "2 ürünü dolabıma ekle")
        XCTAssertTrue(app.staticTexts["Miktarı yalnızca pakette okunabildiyse doldurduk."].exists)
        snapshot("21-tarama-onay")

        confirm.tap()

        app.nyTab("Dolabım").tap()
        // The pantry list is lazy; search instead of relying on the row being on screen.
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Süt")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Süt'")).firstMatch
            .waitForExistence(timeout: 5), "Confirmed scan items should be in the pantry")
    }

    func testPrintedFoodReview() {
        app.nyOpenTab("Ekle")
        app.buttons["add_scan"].nyTapWhenHittable()
        app.buttons["scan_sample"].nyTapWhenHittable()
        app.buttons["scan_local"].nyTapWhenHittable()
        let item = toggle(named: "Domates")
        XCTAssertTrue(item.waitForExistence(timeout: 25))
        XCTAssertFalse(isOn(item))
        XCTAssertFalse(app.buttons["scan_confirm"].isEnabled)
        item.tap()
        XCTAssertTrue(app.buttons["scan_confirm"].isEnabled)
    }

    // MARK: - Helpers

    private func toggle(named name: String) -> XCUIElement {
        app.switches.matching(NSPredicate(format: "label == %@", name)).firstMatch
    }

    private func isOn(_ element: XCUIElement) -> Bool {
        let value = element.value as? String
        return value == "1" || value?.lowercased() == "on"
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
