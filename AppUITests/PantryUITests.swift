import XCTest

/// Pantry freshness and "Pişirdim": expiry badges, the "Yakında bozulacaklar" section, and
/// cooking a recipe through to the deduction review and the cook history.
final class PantryUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    func test01_expiringItemsComeFirstWithBadge() {
        app.nyTab("Dolabım").tap()
        let soonSection = app.descendants(matching: .any)["inventory_section_soon"]
        XCTAssertTrue(soonSection.waitForExistence(timeout: 5), "Seeded yoğurt expires tomorrow")

        // The UI-test seed sets yoğurt to expire tomorrow.
        let yogurt = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Yoğurt' AND label CONTAINS 'Yarın'")).firstMatch
        XCTAssertTrue(yogurt.waitForExistence(timeout: 5), "Rows should show a freshness badge")
        yogurt.tap()

        let expiryChoice = app.buttons["Tarih yok"]
        XCTAssertTrue(expiryChoice.waitForExistence(timeout: 5), "The item editor should offer the expiry choices")
        XCTAssertTrue(app.buttons["Tarih seç"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["item_storage"].exists)
        app.buttons["Vazgeç"].firstMatch.nyTapWhenHittable()
    }

    func test02_cookingDeductsFromPantryAndLogsHistory() {
        app.nyTab("Tarifler").tap()
        let menemen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(menemen.waitForExistence(timeout: 5))
        menemen.tap()

        let start = app.buttons["start_cooking"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()

        let next = app.buttons["cooking_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        let cooked = app.buttons["cooking_cooked"]
        var taps = 0
        while !cooked.exists && taps < 30 {
            next.tap()
            taps += 1
            _ = cooked.waitForExistence(timeout: 1)
        }
        XCTAssertTrue(cooked.waitForExistence(timeout: 5), "The last step should lead to the finish screen")
        cooked.tap()

        let apply = app.buttons["cook_apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] 'düşülecek'")).firstMatch.exists,
            "Seeded eggs and tomatoes should be deducted")
        let like = app.buttons["cook_rate_liked"]
        XCTAssertTrue(like.waitForExistence(timeout: 5), "The cook sheet should ask Nasıldı?")
        like.tap()
        // Let the chip's selection animation finish so the screenshot shows the settled colours.
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: like)
        XCTAssertEqual(XCTWaiter().wait(for: [settled], timeout: 3), .completed)
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        nySnapshot("45-pisirdim-puan")
        apply.tap()

        // Saving closes the review sheet and cooking mode, back on the recipe.
        XCTAssertTrue(app.buttons["start_cooking"].waitForExistence(timeout: 5))
        app.nyTab("Dolabım").tap()
        let history = app.buttons["inventory_cook_history"]
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        history.tap()
        XCTAssertTrue(app.navigationBars["Pişirdiklerim"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
            .waitForExistence(timeout: 5), "The cooked dish should be in Pişirdiklerim")

        // A liked dish shows up on Home under "En çok beğendiklerin".
        app.nyTab("Ana Sayfa").tap()
        let liked = app.descendants(matching: .any)["home_liked_header"]
        XCTAssertTrue(app.nyScrollTo(liked, maxSwipes: 12), "Liked recipes should be listed on Home")
    }

    func test03_shelfLayoutShowsStoragePlaces() {
        app.nyTab("Dolabım").tap()
        let menu = app.buttons["inventory_sort"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.nyTapWhenHittable()
        app.buttons["Raf"].nyTapWhenHittable()

        let shelves = app.descendants(matching: .any)["inventory_shelves"]
        XCTAssertTrue(shelves.waitForExistence(timeout: 5), "The Raf layout should show the shelves")
        XCTAssertTrue(app.descendants(matching: .any)["inventory_shelf_buzdolabi"].exists,
                      "Seeded yoğurt belongs on the fridge shelf")
        nySnapshot("13b-dolabim-raf")

        // Back to the list so later tests start from the default layout.
        menu.nyTapWhenHittable()
        app.buttons["Liste"].nyTapWhenHittable()
        XCTAssertTrue(app.descendants(matching: .any)["inventory_section_soon"].waitForExistence(timeout: 5))
    }
}
