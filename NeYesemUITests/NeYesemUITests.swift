import XCTest

final class NeYesemUITests: XCTestCase {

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

    func testTabNavigation() throws {
        // Wait for app to launch
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        // Test all tab navigation with both Turkish and English
        let tabs = [
            ("Ana Sayfa", "Home", "screen_home"),
            ("Dolabım", "Inventory", "screen_inventory"),
            ("Tarama", "Scan", "screen_scan"),
            ("Tarifler", "Recipes", "screen_recipes"),
            ("AI Şef", "AI Chef", "screen_ai_chef")
        ]

        for (trTitle, enTitle, screenIdentifier) in tabs {
            let tab = app.tabBars.buttons[trTitle].exists ? app.tabBars.buttons[trTitle] : app.tabBars.buttons[enTitle]
            XCTAssertTrue(tab.waitForExistence(timeout: 3), "Tab \(trTitle)/\(enTitle) should exist")
            tab.tap()

            // Verify the screen is shown
            let screen = app.otherElements[screenIdentifier]
            XCTAssertTrue(screen.waitForExistence(timeout: 3), "Screen \(screenIdentifier) should be visible after tapping \(trTitle)")
        }
    }

    func testHomeViewQuickActions() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        // Go to Home tab
        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            let homeTabEN = app.tabBars.buttons["Home"]
            XCTAssertTrue(homeTabEN.waitForExistence(timeout: 3))
            homeTabEN.tap()
        } else {
            homeTab.tap()
        }

        // Verify quick action buttons exist
        XCTAssertTrue(app.buttons["button_quick_scan"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["button_quick_inventory"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["button_quick_recipes"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["button_quick_shopping"].waitForExistence(timeout: 3))

        // Test navigating to Scan via quick action
        app.buttons["button_quick_scan"].tap()
        let scanScreen = app.otherElements["screen_scan"]
        XCTAssertTrue(scanScreen.waitForExistence(timeout: 3))

        // Go back to Home
        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            app.tabBars.buttons["Home"].tap()
        } else {
            homeTab.tap()
        }
    }

    func testHomeViewSettingsNavigation() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        // Go to Home tab
        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            app.tabBars.buttons["Home"].tap()
        } else {
            homeTab.tap()
        }

        // Tap settings button
        let settingsButton = app.buttons["button_home_settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 3))
        settingsButton.tap()

        // Verify settings screen is shown
        let settingsScreen = app.otherElements["screen_settings"]
        XCTAssertTrue(settingsScreen.waitForExistence(timeout: 3))

        // Dismiss settings
        app.buttons["button_close_settings"].tap()
    }

    func testScanToInventoryFlow() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        // Navigate to Scan tab
        let scanTab = app.tabBars.buttons["Tarama"]
        if !scanTab.exists {
            scanTab = app.tabBars.buttons["Scan"]
        }
        XCTAssertTrue(scanTab.waitForExistence(timeout: 3))
        scanTab.tap()

        // Verify scan screen elements
        XCTAssertTrue(app.buttons["button_gallery_picker"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["button_camera"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["button_barcode_scanner"].waitForExistence(timeout: 3))

        // Navigate to Inventory tab
        let inventoryTab = app.tabBars.buttons["Dolabım"]
        if !inventoryTab.exists {
            inventoryTab = app.tabBars.buttons["Inventory"]
        }
        XCTAssertTrue(inventoryTab.waitForExistence(timeout: 3))
        inventoryTab.tap()

        // Verify inventory screen
        XCTAssertTrue(app.otherElements["screen_inventory"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["button_add_item"].waitForExistence(timeout: 3))

        // Navigate to AI Chef tab
        let aiChefTab = app.tabBars.buttons["AI Şef"]
        if !aiChefTab.exists {
            aiChefTab = app.tabBars.buttons["AI Chef"]
        }
        XCTAssertTrue(aiChefTab.waitForExistence(timeout: 3))
        aiChefTab.tap()

        // Verify AI Chef screen
        XCTAssertTrue(app.otherElements["screen_ai_chef"].waitForExistence(timeout: 3))
    }

    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}