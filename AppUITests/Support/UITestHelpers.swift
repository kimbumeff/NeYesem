import UIKit
import XCTest

// Shared, flake-resistant helpers for the UI tests (roadmap #92).
//
// Every helper is prefixed with `ny` so it can never clash with the private helpers the
// existing test files declare (`snapshot`, `scrollUntilHittable`, `tapIfExists`, …).
// Helpers live in extensions of XCTest types on purpose: they inherit exactly the actor
// isolation XCTest gives those types, so they can be called from the same places as
// `app.tap()` today.
//
// Typical adoption:
//
//     override func setUpWithError() throws {
//         continueAfterFailure = false
//         nyHandleSystemAlerts()
//         app = nyLaunchApp()
//     }
//
//     func test01_example() {
//         app.nyTab("Tarifler").nyTapWhenHittable()
//         let row = app.buttons["shopping_row"].firstMatch
//         app.nyScrollTo(row)
//         row.nyTapWhenHittable()
//         nySnapshot("01-ornek")
//     }

/// Timeouts tuned for CI simulators (cold boots, slow first renders).
enum UITestTimeout {
    /// Something that should already be there (a second element on a loaded screen).
    static let short: TimeInterval = 3
    /// A navigation push, sheet or tab switch.
    static let standard: TimeInterval = 10
    /// App launch, mock AI calls, first render after install.
    static let long: TimeInterval = 20
}

/// Button titles of iOS permission / system alerts, Turkish and English simulators.
enum UITestSystemAlert {
    /// Tapped first: they let the flow continue (notifications, camera, photos).
    static let allowButtons = [
        "İzin Ver", "Allow", "Uygulamayı Kullanırken İzin Ver", "Allow While Using App",
        "Bir Kez İzin Ver", "Allow Once", "Tüm Fotoğraflara İzin Ver", "Allow Full Access"
    ]
    /// Fallbacks for plain informational alerts.
    static let dismissButtons = ["Tamam", "OK", "Kapat", "Close", "Şimdi Değil", "Not Now"]
}

// MARK: - Elements

extension XCUIElement {
    /// `waitForExistence` with a CI-friendly default timeout.
    @discardableResult
    func nyWait(timeout: TimeInterval = UITestTimeout.standard) -> Bool {
        waitForExistence(timeout: timeout)
    }

    /// Waits until the element exists *and* can receive taps (not covered, not off-screen).
    @discardableResult
    func nyWaitUntilHittable(timeout: TimeInterval = UITestTimeout.standard) -> Bool {
        nyWait(for: NSPredicate(format: "exists == true AND hittable == true"), timeout: timeout)
    }

    /// Waits until the element is gone (sheet dismissed, spinner finished).
    @discardableResult
    func nyWaitForDisappearance(timeout: TimeInterval = UITestTimeout.standard) -> Bool {
        nyWait(for: NSPredicate(format: "exists == false"), timeout: timeout)
    }

    /// Taps as soon as the element is hittable. Elements that exist but report
    /// `isHittable == false` (common with SwiftUI overlays) are tapped at their centre instead.
    func nyTapWhenHittable(
        timeout: TimeInterval = UITestTimeout.standard,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        if nyWaitUntilHittable(timeout: timeout) {
            tap()
            return
        }
        if exists {
            coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            return
        }
        XCTFail("Element did not appear within \(timeout) s: \(self)", file: file, line: line)
    }

    /// Taps only when the element shows up within `timeout`; returns whether it tapped.
    @discardableResult
    func nyTapIfPresent(timeout: TimeInterval = UITestTimeout.short) -> Bool {
        guard waitForExistence(timeout: timeout) else { return false }
        if isHittable {
            tap()
        } else {
            coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        return true
    }

    /// Taps and waits for `result`; taps once more if it did not appear. A tap that lands while a
    /// scroll view is still decelerating only stops the scroll (seen on the larger simulators).
    /// The retry only happens while `self` is still hittable: if a sheet is already sliding over
    /// it, the first tap worked and we just wait longer for `result`.
    @discardableResult
    func nyTap(
        revealing result: XCUIElement,
        attempts: Int = 2,
        timeout: TimeInterval = UITestTimeout.short
    ) -> Bool {
        for _ in 0..<max(attempts, 1) {
            guard exists, isHittable else { break }
            tap()
            if result.waitForExistence(timeout: timeout) { return true }
        }
        return result.waitForExistence(timeout: UITestTimeout.standard)
    }

    /// Focuses a text field, deletes what is in it (placeholders are left alone) and types `text`.
    func nyReplaceText(_ text: String, timeout: TimeInterval = UITestTimeout.standard) {
        nyTapWhenHittable(timeout: timeout)
        if let current = value as? String, !current.isEmpty, current != placeholderValue {
            typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        typeText(text)
    }

    /// `nyReplaceText`, then checks the field really holds `text` and types it again if not.
    /// The simulator keyboard sometimes drops keys right after focusing ("2L süt" became "2").
    func nyTypeVerified(_ text: String, attempts: Int = 3) {
        for _ in 0..<max(attempts, 1) {
            nyReplaceText(text)
            if (value as? String) == text { return }
        }
    }

    private func nyWait(for predicate: NSPredicate, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

// MARK: - Application

extension XCUIApplication {
    /// Swipes the screen (default: up, i.e. scrolls down) until `element` is hittable.
    /// Returns false when it never became reachable, so callers can `XCTAssertTrue` on it.
    @discardableResult
    func nyScrollTo(
        _ element: XCUIElement,
        maxSwipes: Int = 8,
        towardsBottom: Bool = true
    ) -> Bool {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes {
            if towardsBottom {
                swipeUp()
            } else {
                swipeDown()
            }
            swipes += 1
        }
        return element.exists && element.isHittable
    }

    /// Slow swipes until `element` exists. Rows of lazy `List`s / `Form`s are only in the
    /// hierarchy once they are near the screen; unlike `nyScrollTo` this stops as soon as the row
    /// is loaded, so a tall row (or one partly under a bar) is not swiped past.
    @discardableResult
    func nyScrollUntilExists(
        _ element: XCUIElement,
        maxSwipes: Int = 8,
        towardsBottom: Bool = true
    ) -> Bool {
        var swipes = 0
        while !element.exists && swipes < maxSwipes {
            if towardsBottom {
                swipeUp(velocity: .slow)
            } else {
                swipeDown(velocity: .slow)
            }
            swipes += 1
        }
        return element.waitForExistence(timeout: UITestTimeout.short)
    }

    /// Drags the content in short steps until `element` is hittable and its centre sits between
    /// 15 % and 60 % of the window height. Use it for controls in a `ScrollView` with a bar pinned
    /// by `safeAreaInset(edge: .bottom)`: content under that bar still reports `isHittable`, but a
    /// tap there lands on the bar.
    /// Pass the bar's button as `bar` when the control is the last thing on the screen: it may
    /// never reach 60 %, so then "clear" means its bottom edge sits above the bar's top edge
    /// (with room for the bar's own padding).
    @discardableResult
    func nyDragIntoView(_ element: XCUIElement, above bar: XCUIElement? = nil, maxDrags: Int = 10) -> Bool {
        let window = frame
        let upperLimit = window.minY + window.height * 0.15
        let lowerLimit = window.minY + window.height * 0.6
        let barPadding: CGFloat = 24
        // Reuse geometry only within one observation. Every drag and final
        // confirmation must resolve the element again.
        func placement() -> (clear: Bool, above: Bool) {
            guard element.exists else { return (false, false) }
            let bounds = element.frame
            guard bounds.midY > upperLimit else { return (false, bounds.midY <= upperLimit) }
            let fits: Bool
            if let bar, bar.exists {
                fits = bounds.maxY <= bar.frame.minY - barPadding
            } else {
                fits = bounds.midY < lowerLimit
            }
            return (fits && element.isHittable, false)
        }
        var drags = 0
        while true {
            let position = placement()
            if position.clear || drags >= maxDrags { break }
            let high = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
            let low = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            if position.above {
                high.press(forDuration: 0.1, thenDragTo: low)
            } else {
                low.press(forDuration: 0.1, thenDragTo: high)
            }
            drags += 1
        }
        return placement().clear
    }

    /// First element of any type whose label contains `text` (case and diacritics sensitive,
    /// like the rest of the suite).
    func nyElement(labelContaining text: String) -> XCUIElement {
        descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// A tab button by its visible title. iPhone (and iPad on iOS 17): the bottom tab bar's
    /// button, exactly `tabBars.buttons[title]`. iPad on iOS 18+ draws the tab bar at the top and
    /// may not expose it as a tab bar. Also allow that layout on iOS 27 (iPhone Duo).
    func nyTab(_ title: String) -> XCUIElement {
        let tabBarButton = tabBars.buttons[title]
        if #unavailable(iOS 27.0), UIDevice.current.userInterfaceIdiom != .pad { return tabBarButton }
        if tabBarButton.waitForExistence(timeout: UITestTimeout.short) { return tabBarButton }
        return buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
    }

    /// Switches tab by its visible title and waits for the tab bar to be usable first.
    func nyOpenTab(_ title: String, timeout: TimeInterval = UITestTimeout.standard) {
        nyTab(title).nyTapWhenHittable(timeout: timeout)
    }
}

// MARK: - Test case

extension XCTestCase {
    /// Launches the app with the standard UI-test arguments (`-uiTesting`: in-memory stores,
    /// mock AI, no onboarding) plus `arguments`, and waits for it to reach the foreground.
    @discardableResult
    func nyLaunchApp(
        arguments: [String] = [],
        environment: [String: String] = [:],
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"] + arguments
        for (key, value) in environment {
            app.launchEnvironment[key] = value
        }
        let launchStart = ProcessInfo.processInfo.systemUptime
        app.launch()
        if !app.wait(for: .runningForeground, timeout: UITestTimeout.long) {
            XCTFail("App did not reach the foreground", file: file, line: line)
        } else {
            print("QA foreground ms", Int((ProcessInfo.processInfo.systemUptime - launchStart) * 1000))
        }
        return app
    }

    /// Registers a monitor that answers iOS permission alerts (notifications, camera, photos).
    /// XCTest only runs monitors on the *next* interaction with the app, so call this in
    /// `setUp` before the flow that may trigger an alert.
    @discardableResult
    func nyHandleSystemAlerts() -> NSObjectProtocol {
        addUIInterruptionMonitor(withDescription: "Sistem uyarıları") { alert in
            for title in UITestSystemAlert.allowButtons + UITestSystemAlert.dismissButtons {
                let button = alert.buttons[title]
                if button.exists {
                    button.tap()
                    return true
                }
            }
            return false
        }
    }

    /// Closes a SpringBoard alert directly (works even without a following interaction).
    /// Returns whether an alert was found and dismissed.
    @discardableResult
    func nyDismissSpringboardAlert(timeout: TimeInterval = UITestTimeout.short) -> Bool {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: timeout) else { return false }
        for title in UITestSystemAlert.allowButtons + UITestSystemAlert.dismissButtons {
            let button = alert.buttons[title]
            if button.exists {
                button.tap()
                return true
            }
        }
        return false
    }

    /// Attaches a screenshot to the result bundle and, when CI sets `SCREENSHOT_DIR`
    /// (via `TEST_RUNNER_SCREENSHOT_DIR`), writes `<name>.png` there for the screenshot pages.
    func nySnapshot(_ name: String) {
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
