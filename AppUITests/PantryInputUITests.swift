import XCTest

/// Barcode, receipt and voice input through `PantryInputHub`. The simulator has no camera or
/// microphone, so scans and speech are injected with `-mockBarcode` / `-mockVoice`
/// (see PantryInputLaunchHooks); barcode lookups use the offline `MockBarcodeLookup`
/// (8690504000006 = "Pınar Süt 1L") and receipts use `MockAIService.scanReceipt`.
///
/// Entry point: Ekle tab → "add_hub" (PantryInputHub pushed inside AddItemSheet).
final class PantryInputUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(_ extra: [String] = []) {
        app.launchArguments = ["-uiTesting", "-mockCloudPlan", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"] + extra
        app.launch()
    }

    // MARK: Hub

    func test01_hubOffersEveryMode() {
        launch()
        openHub()
        for id in ["hub_photo", "hub_barcode", "hub_receipt", "hub_voice"] {
            XCTAssertTrue(app.buttons[id].waitForExistence(timeout: 5), "\(id) should be offered")
        }
        snapshot("40-dolaba-ekle")
    }

    // MARK: Barcode

    func test02_scannedBarcodeLandsInTrayAndPantry() {
        launch(["-mockBarcode", "8690504000006"])
        openHub()
        app.buttons["hub_barcode"].nyTapWhenHittable()

        let amount = app.staticTexts["tray_amount_sut"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "Scanned milk should appear in the tray")
        XCTAssertEqual(amount.label, "1 L")

        app.buttons["tray_plus_sut"].nyTapWhenHittable()
        XCTAssertEqual(app.staticTexts["tray_amount_sut"].label, "2 L", "+ adds one more package")
        snapshot("41-barkod-tepsi")

        let commit = app.buttons["tray_commit"]
        XCTAssertTrue(commit.isEnabled)
        commit.tap()
        assertPantryContains("Süt")
    }

    func test03_unknownBarcodeIsNamedOnce() {
        launch(["-mockBarcode", "1234567890128"])
        openHub()
        app.buttons["hub_barcode"].nyTapWhenHittable()

        let nameField = app.textFields["barcode_unknown_name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 10), "Unknown barcode should ask for a name")
        nameField.tap()
        nameField.typeText("Nar ekşisi")
        let quantity = app.textFields["barcode_unknown_quantity"]
        quantity.tap()
        quantity.typeText("1")
        snapshot("42-barkod-bilinmeyen")
        app.buttons["barcode_unknown_save"].nyTapWhenHittable()

        XCTAssertTrue(app.descendants(matching: .any)["tray_item_nar-eksisi"].waitForExistence(timeout: 5))

        // Same code typed again: remembered, no question this time.
        let manual = app.textFields["barcode_manual_field"]
        manual.tap()
        manual.typeText("1234567890128")
        app.buttons["barcode_manual_submit"].nyTapWhenHittable()
        XCTAssertFalse(nameField.waitForExistence(timeout: 2), "A remembered barcode must not ask again")
        XCTAssertEqual(app.staticTexts["tray_amount_nar-eksisi"].label, "2 adet")
    }

    // MARK: Voice

    func test04_spokenListIsParsedIntoTray() {
        launch(["-mockVoice", "iki kilo domates, bir litre süt ve on yumurta"])
        openHub()
        app.buttons["hub_voice"].nyTapWhenHittable()

        XCTAssertTrue(app.staticTexts["tray_amount_domates"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["tray_amount_domates"].label, "2 kg")
        XCTAssertEqual(app.staticTexts["tray_amount_sut"].label, "1 L")
        XCTAssertEqual(app.staticTexts["tray_amount_yumurta"].label, "10 adet")
        snapshot("43-sesle-ekle")

        app.buttons["tray_commit"].nyTapWhenHittable()
        assertPantryContains("Süt")
    }

    func test05_typedSentenceAlsoWorks() {
        launch()
        openHub()
        app.buttons["hub_voice"].nyTapWhenHittable()

        let field = app.textFields["voice_text_field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("yarım kilo kıyma ve bir demet maydanoz")
        app.buttons["voice_text_submit"].nyTapWhenHittable()

        XCTAssertTrue(app.staticTexts["tray_amount_kiyma"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["tray_amount_kiyma"].label, "0,5 kg")
        XCTAssertEqual(app.staticTexts["tray_amount_maydanoz"].label, "1 demet")
    }

    // MARK: Receipt

    func test06_receiptOpensReview() {
        launch()
        openHub()
        app.buttons["hub_receipt"].nyTapWhenHittable()

        let sample = app.buttons["scan_sample"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5))
        sample.tap()

        let confirm = app.buttons["scan_confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 15), "Receipt results should open the review screen")
        XCTAssertEqual(confirm.label, "3 ürünü dolabıma ekle", "Doubtful Ekmek starts unselected")
        // Let the push finish: mid-transition the back button is an empty disc in the shot.
        _ = app.navigationBars.buttons.firstMatch.nyWaitUntilHittable()
        snapshot("44-fis-onay")
        confirm.tap()
        assertPantryContains("Süt")
    }

    // MARK: - Helpers

    private func openHub() {
        app.nyTab("Ekle").tap()
        let hub = app.buttons["add_hub"]
        XCTAssertTrue(hub.waitForExistence(timeout: 5), "AddItemSheet should link PantryInputHub as add_hub")
        hub.tap()
    }

    private func assertPantryContains(_ name: String) {
        let tab = app.nyTab("Dolabım")
        XCTAssertTrue(tab.waitForExistence(timeout: 5))
        tab.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText(name)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
            .waitForExistence(timeout: 5), "\(name) should be in the pantry")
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
