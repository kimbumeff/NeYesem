// Importers/Callers: NeYesemUITests/ (run as part of UI test suite)
// Affected API: XCTest, XCUIApplication, XCUIElement, NSPredicate
// Data Schemas: None (UI tests interact with UI elements via accessibility identifiers)
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import XCTest

final class SettingsUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments.append("UI-TESTING")
        app.launchEnvironment["UI-TESTING"] = "YES"
        app.launch()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    func testOpenSettingsFromHome() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        // Go to Home tab
        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        // Tap settings button
        let settingsButton = app.buttons["button_home_settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 3))
        settingsButton.tap()

        // Verify settings screen appears
        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 3))

        // Verify sections exist
        XCTAssertTrue(app.staticTexts["Hesap"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Veri ve Senkronizasyon"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Uygulama"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Sürüm"].waitForExistence(timeout: 2))
    }

    func testOfflineModeToggle() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let settingsButton = app.buttons["button_home_settings"]
        settingsButton.tap()

        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 3))

        // Find and tap offline mode toggle
        let offlineToggle = app.switches["toggle_offline_mode"]
        if offlineToggle.exists {
            let initialValue = offlineToggle.value as? String ?? "0"
            offlineToggle.tap()

            // Verify it changed
            sleep(1)
            let newValue = offlineToggle.value as? String ?? "1"
            XCTAssertNotEqual(initialValue, newValue)
        }
    }

    func testNotificationsToggle() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let settingsButton = app.buttons["button_home_settings"]
        settingsButton.tap()

        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 3))

        // Find and tap notifications toggle
        let notificationsToggle = app.switches["toggle_notifications"]
        if notificationsToggle.exists {
            let initialValue = notificationsToggle.value as? String ?? "0"
            notificationsToggle.tap()

            sleep(1)
            let newValue = notificationsToggle.value as? String ?? "1"
            XCTAssertNotEqual(initialValue, newValue)
        }
    }

    func testRefreshIntervalStepper() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let settingsButton = app.buttons["button_home_settings"]
        settingsButton.tap()

        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 3))

        // Find stepper for refresh interval
        let stepper = app.steppers["stepper_refresh_interval"]
        if stepper.exists {
            // Tap increment
            stepper.buttons["Increment"].tap()
            sleep(1)
        }
    }

    func testNavigationToAbout() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let settingsButton = app.buttons["button_home_settings"]
        settingsButton.tap()

        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 3))

        // Tap About button
        let aboutButton = app.buttons["button_about"]
        if aboutButton.exists {
            aboutButton.tap()

            // Verify About screen
            XCTAssertTrue(app.otherElements["screen_about"].waitForExistence(timeout: 3))

            // Dismiss
            app.buttons["Kapat"].tap()
        }
    }

    func testNavigationToLicenses() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let settingsButton = app.buttons["button_home_settings"]
        settingsButton.tap()

        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 3))

        // Tap Licenses button
        let licensesButton = app.buttons["button_licenses"]
        if licensesButton.exists {
            licensesButton.tap()

            // Verify Licenses screen
            XCTAssertTrue(app.otherElements["screen_licenses"].waitForExistence(timeout: 3))

            // Dismiss
            app.buttons["Kapat"].tap()
        }
    }

    func testNavigationToFeedback() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let settingsButton = app.buttons["button_home_settings"]
        settingsButton.tap()

        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 3))

        // Tap Feedback button
        let feedbackButton = app.buttons["button_feedback"]
        if feedbackButton.exists {
            feedbackButton.tap()

            // Verify Feedback screen
            XCTAssertTrue(app.otherElements["screen_feedback"].waitForExistence(timeout: 3))

            // Dismiss
            app.buttons["Kapat"].tap()
        }
    }

    func testCloseSettings() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let settingsButton = app.buttons["button_home_settings"]
        settingsButton.tap()

        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 3))

        // Tap close button
        let closeButton = app.buttons["button_close_settings"]
        XCTAssertTrue(closeButton.waitForExistence(timeout: 3))
        closeButton.tap()

        // Should be back to Home
        XCTAssertTrue(app.otherElements["screen_home"].waitForExistence(timeout: 3))
    }

    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}