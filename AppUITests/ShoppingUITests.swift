import XCTest

/// Shopping list grouped by supermarket aisle, the order switch and the share button.
final class ShoppingUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    func test50_itemsAreGroupedByAisle() {
        app.nyTab("Alışveriş").tap()
        XCTAssertTrue(app.navigationBars["Alışveriş"].waitForExistence(timeout: 10))
        // The seeded 80 g tereyağı is under its minimum: suggested under "Bitiyor".
        XCTAssertTrue(app.descendants(matching: .any)["shopping_running_low"].waitForExistence(timeout: 5),
                      "Running-low staples should be suggested")
        // The order choice is persisted; start from the default explicitly.
        chooseOrder("Reyona göre")

        let input = app.textFields["shopping_input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Domates\n")
        input.typeText("Süt\n")

        let produce = app.descendants(matching: .any)["aisle_manav"]
        let dairy = app.descendants(matching: .any)["aisle_sut"]
        XCTAssertTrue(produce.waitForExistence(timeout: 5), "Domates should sit under Manav")
        XCTAssertTrue(dairy.waitForExistence(timeout: 5), "Süt should sit under Süt & Kahvaltılık")
        XCTAssertEqual(app.buttons.matching(identifier: "shopping_row").count, 2)
        XCTAssertTrue(app.buttons["shopping_share"].exists, "A pending list can be shared")
        snapshot("50-alisveris-reyonlar")

        chooseOrder("Eklenme sırası")
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Alınacaklar'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["aisle_manav"].exists)

        chooseOrder("Reyona göre")
        XCTAssertTrue(app.descendants(matching: .any)["aisle_manav"].waitForExistence(timeout: 5))
    }

    func test51_swipeDeletesAnItem() {
        app.nyTab("Alışveriş").tap()
        XCTAssertTrue(app.navigationBars["Alışveriş"].waitForExistence(timeout: 10))
        chooseOrder("Eklenme sırası")
        let input = app.textFields["shopping_input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Maydanoz\n")
        let rows = app.buttons.matching(identifier: "shopping_row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        let before = rows.count

        rows.firstMatch.swipeLeft()
        let delete = app.buttons["shopping_row_delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "Swiping a row should reveal Sil")
        delete.tap()
        let gone = NSPredicate(format: "count == %d", before - 1)
        expectation(for: gone, evaluatedWith: rows)
        waitForExpectations(timeout: 5)
    }

    // MARK: - Helpers

    private func chooseOrder(_ title: String) {
        let menu = app.buttons["shopping_order"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()
        let option = app.buttons[title]
        XCTAssertTrue(option.waitForExistence(timeout: 5), "Order menu should offer \(title)")
        option.tap()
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
