import XCTest

/// "Şef'e sor" with the mock service: suggestion chip → answer, typed question → answer.
final class ChefChatUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        if !name.contains("testLocalStorage") { app.launchArguments.append("-mockCloudPlan") }
        app.launch()
    }

    private func openChat() {
        app.nyOpenTab("Tarifler")
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))
        let openChef = app.buttons["open_chef"]
        XCTAssertTrue(openChef.waitForExistence(timeout: 5))
        openChef.tap()

        if name.contains("testLocalStorage") {
            XCTAssertFalse(app.buttons["chef_generate"].exists)
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'local_recipe_'")).firstMatch.waitForExistence(timeout: 8))
        }
        let openChat = app.buttons["chef_open_chat"]
        XCTAssertTrue(openChat.waitForExistence(timeout: 5))
        openChat.tap()
        XCTAssertTrue(app.navigationBars["Şef'e sor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["chef_chat_remaining"].exists)

    }

    func test40_chefChatAnswersSuggestionAndTypedQuestion() {
        openChat()
        let eggSuggestion = app.buttons["chef_chat_suggestion_1"]
        XCTAssertTrue(eggSuggestion.waitForExistence(timeout: 5))
        snapshot("40-sefe-sor")
        eggSuggestion.tap()

        let eggAnswer = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'keten tohumu'")).firstMatch
        XCTAssertTrue(eggAnswer.waitForExistence(timeout: 15), "Mock chef should answer the egg question")

        // A local answer does not use a cloud credit.
        let field = app.descendants(matching: .any)["chef_chat_input"].firstMatch
        field.nyTapWhenHittable()
        field.typeText("2 su bardağı kaç ml?")
        app.buttons["chef_chat_send"].nyTapWhenHittable()
        XCTAssertTrue(app.nyElement(labelContaining: "400 ml").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["paywall_close"].exists)
        field.nyTapWhenHittable()
        field.typeText("Pirinç nasıl tane tane olur?")
        app.buttons["chef_chat_send"].nyTapWhenHittable()
        XCTAssertTrue(app.nyElement(labelContaining: "ılık suda").waitForExistence(timeout: 15))
    }

    func testLocalStorageTipBeforeCloud() {
        openChat()
        let input = app.descendants(matching: .any)["chef_chat_input"].firstMatch
        input.nyTapWhenHittable()
        input.typeText("Domates nasıl saklanır?")
        app.buttons["chef_chat_send"].nyTapWhenHittable()
        XCTAssertTrue(app.nyElement(labelContaining: "oda sıcaklığında").waitForExistence(timeout: 10))
        input.nyTapWhenHittable()
        input.typeText("Pirinç nasıl tane tane olur?")
        app.buttons["chef_chat_send"].nyTapWhenHittable()
        XCTAssertTrue(app.buttons["paywall_close"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.nyElement(labelContaining: "ılık suda").exists)
    }

    func test43_firstTypedCloudQuestion() {
        openChat()
        // A vertical-axis TextField is exposed as a text field or a text view depending on the iOS version.
        let input = app.descendants(matching: .any)["chef_chat_input"].firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Pirinç nasıl tane tane olur?")
        app.buttons["chef_chat_send"].nyTapWhenHittable()

        let riceAnswer = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'ılık suda'")).firstMatch
        XCTAssertTrue(riceAnswer.waitForExistence(timeout: 15), "Mock chef should answer the rice question")
        snapshot("41-sefe-sor-cevap")
    }

    /// Opened from a recipe, the suggested questions name that dish (TestFlight feedback).
    func test41_chefChatFromRecipeSuggestsDishQuestions() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))
        let menemen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(menemen.waitForExistence(timeout: 5), "Seeded pantry should make Menemen cookable")
        menemen.tap()
        XCTAssertTrue(app.navigationBars["Menemen"].waitForExistence(timeout: 5))

        let askChef = app.buttons["recipe_ask_chef"]
        XCTAssertTrue(app.nyScrollTo(askChef, maxSwipes: 12), "Recipe detail should offer Şef'e sor")
        _ = app.nyDragIntoView(askChef) // near the end of the detail: may not reach mid-screen
        askChef.nyTapWhenHittable()
        XCTAssertTrue(app.navigationBars["Şef'e sor"].waitForExistence(timeout: 5))

        let first = app.buttons["chef_chat_suggestion_0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(first.label.contains("Menemen"), "Suggestion should name the dish, got: \(first.label)")
        XCTAssertTrue(first.label.contains("gramaj"))
        XCTAssertTrue(app.buttons["chef_chat_suggestion_2"].label.contains("Menemen"))
        snapshot("42-sefe-sor-tarif")
        let meter = app.descendants(matching: .any)["chef_chat_remaining"].firstMatch
        XCTAssertTrue(meter.exists)
        let previous = meter.label
        first.nyTapWhenHittable()
        XCTAssertTrue(app.nyElement(labelContaining: "kişilik").waitForExistence(timeout: 5))
        XCTAssertEqual(meter.label, previous)
    }

    func test42_unsafeQuestionDoesNotDebitOrDisplayAReply() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))
        let openChef = app.buttons["open_chef"]
        XCTAssertTrue(openChef.waitForExistence(timeout: 5))
        openChef.tap()

        if name.contains("testLocalStorage") {
            XCTAssertFalse(app.buttons["chef_generate"].exists)
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'local_recipe_'")).firstMatch.waitForExistence(timeout: 8))
        }
        let openChat = app.buttons["chef_open_chat"]
        XCTAssertTrue(openChat.waitForExistence(timeout: 5))
        openChat.tap()
        XCTAssertTrue(app.navigationBars["Şef'e sor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["chef_chat_remaining"].exists)

        let meter = app.descendants(matching: .any)["chef_chat_remaining"].firstMatch
        let before = meter.label
        let input = app.descendants(matching: .any)["chef_chat_input"].firstMatch
        input.nyTapWhenHittable()
        input.typeText("Bozuk yemek")
        app.buttons["chef_chat_send"].nyTapWhenHittable()
        XCTAssertTrue(app.nyElement(labelContaining: "gıda güvenliği").waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["chef_chat_retry"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["chef_chat_streaming"].exists)
        XCTAssertEqual(meter.label, before)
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
