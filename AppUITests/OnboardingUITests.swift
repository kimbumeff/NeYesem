import XCTest

/// First-launch onboarding (forced with `-showOnboarding`; hidden in every other UI test).
final class OnboardingUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-showOnboarding"]
        app.launch()
    }

    func test40_onboardingFillsPantryAndFinishes() {
        let next = app.buttons["onboarding_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "Onboarding should cover the app on launch")
        XCTAssertTrue(app.staticTexts["Dolabındakilerle ne pişireceğini bul"].exists)
        snapshot("40-onboarding-hosgeldin")
        next.tap()

        // Allergies & diet
        let gluten = app.buttons["onboarding_allergy_gluten"]
        XCTAssertTrue(gluten.waitForExistence(timeout: 5))
        gluten.tap()
        // Wait for the chip to show as selected (accent fill animates in) before the shot.
        let selected = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: gluten)
        wait(for: [selected], timeout: 5)
        snapshot("41-onboarding-tercihler")
        // The diet chips sit below the allergy grid (a lazy grid): scroll them into view first.
        let vegetarian = app.buttons["onboarding_diet_vejetaryen"]
        scrollUntilHittable(vegetarian)
        vegetarian.tap()
        next.tap()

        // Starter pantry: 4 staples are preselected, pick two more.
        let oliveOil = app.buttons["starter_zeytinyagi"]
        XCTAssertTrue(oliveOil.waitForExistence(timeout: 5))
        oliveOil.tap()
        let potato = app.buttons["starter_patates"]
        scrollUntilHittable(potato)
        potato.tap()
        XCTAssertEqual(next.label, "6 ürünü dolabıma ekle")
        snapshot("42-onboarding-dolap")
        next.tap()

        // Reminders: the scheduler is inert under -uiTesting, so no system prompt appears.
        let later = app.buttons["onboarding_later"]
        XCTAssertTrue(later.waitForExistence(timeout: 5))
        snapshot("43-onboarding-hatirlatma")
        next.tap()

        let pantryTab = app.nyTab("Dolabım")
        XCTAssertTrue(pantryTab.waitForExistence(timeout: 10), "Finishing should reveal the app")
        XCTAssertFalse(app.buttons["onboarding_next"].exists)
        // The onboarding cover is still sliding away: tap the tab once it takes touches.
        pantryTab.nyTapWhenHittable()

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: UITestTimeout.standard), "Dolabım should show its search field")
        search.tap()
        search.typeText("Zeytinyağı")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Zeytinyağı' AND label CONTAINS '1 L'")).firstMatch
            .waitForExistence(timeout: 5), "Starter olive oil should land in the pantry as 1 L")

        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12))
        search.typeText("Patates")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Patates' AND label CONTAINS '1 kg'")).firstMatch
            .waitForExistence(timeout: 5), "Starter potatoes should land in the pantry as 1 kg")
    }

    func test41_skipClosesOnboarding() {
        let skip = app.buttons["onboarding_skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10))
        skip.tap()
        XCTAssertTrue(app.nyTab("Ana Sayfa").waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["onboarding_next"].exists)
    }

    // MARK: - Helpers

    private func scrollUntilHittable(_ element: XCUIElement, attempts: Int = 6) {
        var remaining = attempts
        while !(element.exists && element.isHittable) && remaining > 0 {
            app.swipeUp()
            remaining -= 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element) should be reachable by scrolling")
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
