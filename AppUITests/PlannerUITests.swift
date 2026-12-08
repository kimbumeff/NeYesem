import XCTest

/// Haftalık menü: generate → swap → lock → AI refine (mock) → add missing to shopping.
/// Needs the Home entry (`home_meal_planner`) wired to `MealPlannerView()`.
final class PlannerUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    func test70_plannerGeneratesSwapsLocksAndShops() {
        openPlanner()

        let generate = app.buttons["planner_generate"]
        XCTAssertTrue(generate.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["planner_empty"].exists, "Empty state before the first plan")
        generate.tap()

        let dinner = app.buttons["planner_slot_0-aksam"]
        XCTAssertTrue(dinner.waitForExistence(timeout: 10), "Day 1 dinner should be filled from the catalog")
        snapshot("70-haftalik-menu")

        // "Değiştir" puts another recipe into the slot.
        let before = dinner.label
        let swap = app.buttons["planner_swap_0-aksam"]
        XCTAssertTrue(swap.waitForExistence(timeout: 5))
        swap.tap()
        let changed = expectation(for: NSPredicate(format: "label != %@", before), evaluatedWith: dinner)
        wait(for: [changed], timeout: 10)

        // A locked slot cannot be swapped.
        let lock = app.buttons["planner_lock_0-aksam"]
        lock.tap()
        let locked = expectation(for: NSPredicate(format: "label == %@", "Kilidi aç"), evaluatedWith: lock)
        wait(for: [locked], timeout: 5)
        XCTAssertFalse(swap.isEnabled, "Swap is disabled while the slot is locked")

        // Mock AI keeps the recipes and adds a note per day.
        let refine = app.buttons["planner_ai_refine"]
        // Drag, not swipe: the planner keeps "Eksikleri ekle" in a bottom bar, and a control under
        // that bar still reports `isHittable`, while a tap there lands on the bar.
        XCTAssertTrue(app.nyDragIntoView(refine, above: app.buttons["planner_add_shopping"]),
                      "AI ile dengele should be reachable above the bottom bar")
        XCTAssertTrue(refine.nyTap(revealing: app.descendants(matching: .any)["planner_ai_badge"], timeout: 15),
                      "Mock AI should mark the plan as balanced")
        XCTAssertTrue(app.descendants(matching: .any)["planner_day_note_0"].waitForExistence(timeout: 5))
        snapshot("71-haftalik-menu-ai")

        // Missing ingredients go to the shopping list.
        let addShopping = app.buttons["planner_add_shopping"]
        scrollTo(addShopping)
        if addShopping.exists {
            addShopping.tap()
            let banner = app.descendants(matching: .any)["planner_banner"]
            XCTAssertTrue(banner.waitForExistence(timeout: 5))
            XCTAssertTrue(banner.label.contains("alışveriş listen"), "Banner should confirm the shopping list")
        } else {
            XCTAssertTrue(app.descendants(matching: .any)["planner_shopping_none"].exists)
        }
    }

    func test71_plannerRemembersPlanWhenReopened() {
        openPlanner()
        let generate = app.buttons["planner_generate"]
        XCTAssertTrue(generate.waitForExistence(timeout: 5))
        generate.tap()
        let breakfast = app.buttons["planner_slot_0-kahvalti"]
        XCTAssertTrue(breakfast.waitForExistence(timeout: 10))
        let title = breakfast.label

        app.navigationBars.buttons.element(boundBy: 0).tap()
        openPlanner()
        XCTAssertTrue(app.buttons["planner_slot_0-kahvalti"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["planner_slot_0-kahvalti"].label, title)
        XCTAssertEqual(generate.label.contains("yeniden"), true, "Button switches to Tümünü yeniden oluştur")
    }

    // MARK: - Helpers

    private func openPlanner() {
        app.nyTab("Ana Sayfa").tap()
        let entry = app.buttons["home_meal_planner"]
        scrollTo(entry)
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "Home should link to Haftalık menü")
        entry.tap()
        XCTAssertTrue(app.navigationBars["Haftalık Menü"].waitForExistence(timeout: 5))
    }

    private func scrollTo(_ element: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while !(element.exists && element.isHittable), swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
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
