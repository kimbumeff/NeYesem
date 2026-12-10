import XCTest

/// "Şef'e sor" with the mock service: suggestion chip → answer, typed question → answer.
final class ChefChatUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    func test40_chefChatAnswersSuggestionAndTypedQuestion() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 10))
        let openChef = app.buttons["open_chef"]
        XCTAssertTrue(openChef.waitForExistence(timeout: 5))
        openChef.tap()

        let openChat = app.buttons["chef_open_chat"]
        XCTAssertTrue(openChat.waitForExistence(timeout: 5))
        openChat.tap()
        XCTAssertTrue(app.navigationBars["Şef'e sor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["chef_chat_remaining"].exists)

        let eggSuggestion = app.buttons["chef_chat_suggestion_1"]
        XCTAssertTrue(eggSuggestion.waitForExistence(timeout: 5))
        snapshot("40-sefe-sor")
        eggSuggestion.tap()

        let eggAnswer = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'keten tohumu'")).firstMatch
        XCTAssertTrue(eggAnswer.waitForExistence(timeout: 15), "Mock chef should answer the egg question")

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
