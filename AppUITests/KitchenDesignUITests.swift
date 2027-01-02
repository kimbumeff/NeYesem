import XCTest
#if targetEnvironment(simulator)
import StoreKitTest

/// Exercise the actual tabs and profile, with the seeded pantry and no network account.
final class KitchenDesignUITests: XCTestCase {
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    private func launch(extra: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", isPad ? "(en)" : "(tr)",
                               "-AppleLocale", isPad ? "en_US" : "tr_TR"] + extra
        let start = ProcessInfo.processInfo.systemUptime
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: UITestTimeout.long))
        print("DESIGN foreground ms \(Int((ProcessInfo.processInfo.systemUptime - start) * 1000))")
        return app
    }

    func testRecommendationAndShuffle() {
        let app = launch(extra: ["-kitchenLunchFixture"])
        let shuffle = app.buttons["home_shuffle"]
        XCTAssertTrue(shuffle.nyWaitUntilHittable())
        let suggestion = app.buttons["home_cta"]
        let before = suggestion.value as? String
        XCTAssertTrue(before?.contains(isPad ? "1 ingredient missing" : "1 malzeme eksik") == true,
                      "Must reproduce the missing-ingredient recommendation before switching")
        nySnapshot("design-home")
        shuffle.tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let next = suggestion.value as? String else { return false }
            return !next.isEmpty && next != before
        }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [changed], timeout: 8), .completed)
        XCTAssertNotEqual(suggestion.value as? String, before)
        nySnapshot("design-shuffle")
        app.buttons["home_open_recipe"].nyTapWhenHittable()
        XCTAssertTrue(app.buttons["start_cooking"].nyWaitUntilHittable())
        nySnapshot("design-detail")
    }

    func testRecipeSelection() {
        let app = launch()
        app.nyOpenTab(isPad ? "Recipes" : "Tarifler")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(row.nyWaitUntilHittable())
        nySnapshot("design-recipes")
        row.tap()
        XCTAssertTrue(app.buttons["start_cooking"].nyWaitUntilHittable())
        nySnapshot("design-menemen")
        app.buttons["start_cooking"].nyTapWhenHittable()
        XCTAssertTrue(app.buttons["cooking_next"].nyWaitUntilHittable())
        nySnapshot("design-cooking")
    }

    func testPantryAndShopping() {
        let app = launch()
        app.nyOpenTab(isPad ? "My Pantry" : "Dolabım")
        if isPad { nySnapshot("design-pantry-actions") }
        XCTAssertTrue(app.buttons["inventory_add"].nyWaitUntilHittable())
        nySnapshot("design-pantry")
        app.nyOpenTab(isPad ? "Shopping" : "Alışveriş")
        XCTAssertTrue(app.textFields["shopping_input"].nyWaitUntilHittable())
        nySnapshot("design-shopping")
    }

    func testIntroAndChef() {
        let app = launch(extra: ["-showOnboarding", "-mockCloudPlan"])
        XCTAssertTrue(app.buttons["onboarding_next"].nyWaitUntilHittable())
        nySnapshot("design-intro")
        app.buttons["onboarding_skip"].nyTapWhenHittable()
        app.nyOpenTab(isPad ? "Recipes" : "Tarifler")
        let chef = app.buttons["open_chef"]
        XCTAssertTrue(chef.nyWaitUntilHittable())
        XCTAssertEqual(chef.label, isPad ? "AI Chef" : "AI Şef")
        nySnapshot("design-recipes-actions")
        if isPad {
            XCTAssertGreaterThanOrEqual(chef.frame.width, 44)
            XCTAssertGreaterThanOrEqual(chef.frame.height, 44)
        }
        chef.tap()
        let generate = app.buttons["chef_generate"]
        XCTAssertTrue(generate.waitForExistence(timeout: UITestTimeout.long))
        XCTAssertTrue(app.nyScrollTo(generate))
        nySnapshot("design-chef")
    }

    func testProfileRestoreReachable() throws {
        let url = try XCTUnwrap(Bundle(for: KitchenDesignUITests.self).url(forResource: "NeYesem", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.disableDialogs = true
        defer { session.resetToDefaultState() }
        let app = launch(extra: ["-localStoreKitTest"])
        app.buttons["home_profile"].nyTapWhenHittable()
        let restore = app.buttons["premium_restore"]
        XCTAssertTrue(app.nyDragIntoView(restore))
        let plan = app.descendants(matching: .any).matching(identifier: "premium_plan").firstMatch
        XCTAssertTrue(plan.waitForExistence(timeout: 8))
        XCTAssertEqual(plan.value as? String, isPad ? "Free" : "Ücretsiz")
        XCTAssertGreaterThanOrEqual(restore.frame.height, 44)
        nySnapshot("design-profile")
        let upgrade = app.buttons["premium_upgrade"]
        if isPad {
            // A screen-wide flick can jump over a row in the short profile form sheet.
            let reached = app.nyDragIntoView(upgrade)
            nySnapshot("design-upgrade")
            XCTAssertTrue(reached)
        } else {
            XCTAssertTrue(app.nyScrollTo(upgrade))
        }
        let bar = app.navigationBars[isPad ? "Profile" : "Profil"]
        if bar.exists, upgrade.frame.minY < bar.frame.maxY + 8 {
            let center = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            center.press(forDuration: 0.05, thenDragTo: center.withOffset(CGVector(dx: 0, dy: 180)))
        }
        upgrade.nyTapWhenHittable()
        XCTAssertTrue(app.buttons["paywall_close"].nyWaitUntilHittable())
        nySnapshot("design-paywall")
    }

    func testAdaptiveHome() {
        let app = launch(extra: ["-kitchenLunchFixture", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.buttons["home_cta"].waitForExistence(timeout: UITestTimeout.long))
        nySnapshot("design-large")
        let open = app.buttons["home_open_recipe"]
        XCTAssertTrue(app.nyDragIntoView(open))
        nySnapshot("design-large-button")
        open.nyTapWhenHittable()
        XCTAssertTrue(app.buttons["start_cooking"].nyWaitUntilHittable())
        nySnapshot("design-large-detail")
        let ask = app.buttons["recipe_ask_chef"]
        XCTAssertTrue(app.nyDragIntoView(ask, maxDrags: 24))
        XCTAssertEqual(ask.label, isPad ? "Ask the Chef" : "Şef'e sor")
        XCTAssertGreaterThanOrEqual(ask.frame.height, 44)
        nySnapshot("design-large-method")
    }
}
#endif
