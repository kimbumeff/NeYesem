import XCTest

/// Roadmap #43: the App Store app preview. A slow, human-paced walk through the core loop
/// (pantry → what can I cook → recipe → cooking mode → quick add) while CI records the
/// simulator screen (`simctl io recordVideo`). It only runs when CI asks for it
/// (`TEST_RUNNER_NY_APP_PREVIEW=1`, seen here as `NY_APP_PREVIEW`); every other pass skips it.
final class AppPreviewUITests: XCTestCase {
    /// Pause on each screen so a viewer can read it (the preview is 15–30 s in total).
    private static let dwell: TimeInterval = 2.5
    private static let shortDwell: TimeInterval = 1.2

    override func setUpWithError() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["NY_APP_PREVIEW"] == "1",
            "App preview recording runs only in its own CI step"
        )
        continueAfterFailure = false
    }

    func test01_appPreviewTour() {
        let app = nyLaunchApp()
        XCTAssertTrue(app.buttons["home_cta"].waitForExistence(timeout: UITestTimeout.long))
        pause(Self.dwell)

        // What can I cook right now?
        app.nyOpenTab("Tarifler")
        let menemen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(menemen.waitForExistence(timeout: UITestTimeout.standard))
        pause(Self.dwell)

        menemen.nyTapWhenHittable()
        let start = app.buttons["start_cooking"]
        XCTAssertTrue(start.waitForExistence(timeout: UITestTimeout.standard))
        pause(Self.shortDwell)
        app.swipeUp()
        pause(Self.dwell)

        // Cooking mode, two steps.
        start.nyTapWhenHittable()
        let next = app.buttons["cooking_next"]
        XCTAssertTrue(next.waitForExistence(timeout: UITestTimeout.standard))
        pause(Self.dwell)
        next.nyTapWhenHittable()
        pause(Self.dwell)

        // Back out to the tabs and fill the pantry with quick add.
        app.buttons["Kapat"].nyTapWhenHittable()
        let leave = app.buttons["Çık"]
        if leave.waitForExistence(timeout: UITestTimeout.short) { leave.tap() }
        app.nyOpenTab("Dolabım")
        XCTAssertTrue(app.buttons["inventory_add"].waitForExistence(timeout: UITestTimeout.standard))
        pause(Self.dwell)

        app.nyTab("Ekle").nyTapWhenHittable()
        let tomato = app.buttons["quick_domates"]
        XCTAssertTrue(tomato.waitForExistence(timeout: UITestTimeout.standard))
        pause(Self.shortDwell)
        tomato.nyTapWhenHittable()
        pause(Self.shortDwell)
        let cucumber = app.buttons["quick_salatalik"]
        if cucumber.exists { cucumber.nyTapWhenHittable() }
        pause(Self.dwell)
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }
}
