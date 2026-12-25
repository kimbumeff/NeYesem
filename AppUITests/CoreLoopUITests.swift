import XCTest

/// Drives the real app through the core loop: pantry → recipes → shopping → pantry.
/// Screenshots are attached to the test result and, when SCREENSHOT_DIR is set, written to disk for CI.
final class CoreLoopUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    func test01_homeShowsCookableRecipes() {
        XCTAssertTrue(app.navigationBars["Ne Yesem?"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["home_cta"].exists)
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Dolabındakilerle yapabileceklerin'")).firstMatch.exists)
        snapshot("01-ana-sayfa")
    }

    func test02_recipeDiscoveryAndDetail() {
        app.nyTab("Tarifler").tap()
        XCTAssertTrue(app.navigationBars["Tarifler"].waitForExistence(timeout: 5))
        let menemen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Menemen'")).firstMatch
        XCTAssertTrue(menemen.waitForExistence(timeout: 5), "Seeded pantry should make Menemen cookable")
        snapshot("02-dolabimdakilerle")

        app.descendants(matching: .any)["discovery_mode"].buttons["1 Malzeme Al"].nyTapWhenHittable()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS '1 malzeme eksik'")).firstMatch
            .waitForExistence(timeout: 5))
        snapshot("03-bir-malzeme-al")

        app.buttons["Dolabımdakilerle"].nyTapWhenHittable()
        menemen.tap()
        XCTAssertTrue(app.navigationBars["Menemen"].waitForExistence(timeout: 5))
        snapshot("04-tarif-detay")

        // At the default text size, allow space beyond the 160 pt capsule
        // and its 8 pt gap for a single-line localized unit.
        let servings = app.descendants(matching: .any)["servings_value"].firstMatch
        XCTAssertTrue(app.nyDragIntoView(servings, above: app.buttons["start_cooking"]))
        XCTAssertGreaterThanOrEqual(servings.frame.width, 186)
        XCTAssertLessThanOrEqual(servings.frame.height, 45)
        XCTAssertTrue(app.frame.contains(servings.frame))
        nySnapshot("servings-tr")
        let eggs = app.nyElement(labelContaining: "4 adet")
        XCTAssertTrue(app.nyDragIntoView(eggs, above: app.buttons["start_cooking"]), "Show the localized ingredient count")

        app.buttons["start_cooking"].nyTapWhenHittable()
        let firstStep = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Adım 1 /'")).firstMatch
        XCTAssertTrue(firstStep.waitForExistence(timeout: 5))
        snapshot("05-pisirme-modu")
        // Step pictures (cooking-step-visuals.md): Menemen walks through chop, melt, saute, add, stir.
        for step in 2...5 {
            app.buttons["cooking_next"].nyTapWhenHittable()
            let shown = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Adım \(step) /'")).firstMatch
            XCTAssertTrue(shown.waitForExistence(timeout: 5), "Cooking mode should reach step \(step)")
            snapshot("05-pisirme-adim-\(step)")
        }
        app.buttons["Kapat"].nyTapWhenHittable()
    }

    func test03_missingIngredientsGoToShoppingList() {
        app.nyTab("Tarifler").tap()
        app.descendants(matching: .any)["discovery_mode"].buttons["1 Malzeme Al"].nyTapWhenHittable()
        let recipe = app.buttons.matching(NSPredicate(format: "label CONTAINS '1 malzeme eksik'")).firstMatch
        XCTAssertTrue(recipe.waitForExistence(timeout: 5))
        recipe.tap()

        let addMissing = app.buttons["add_missing_to_shopping"]
        XCTAssertTrue(addMissing.waitForExistence(timeout: 5))
        addMissing.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["Tamam"].nyTapWhenHittable()

        app.nyTab("Alışveriş").tap()
        XCTAssertTrue(app.buttons["shopping_row"].firstMatch.waitForExistence(timeout: 5))
        snapshot("06-alisveris-listesi")
    }

    func test04_manualAddParsesQuantity() {
        app.nyTab("Ekle").tap()
        let manual = app.buttons["add_manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5))
        snapshot("07-ekle")
        manual.tap()

        let name = app.textFields["item_name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.nyTypeVerified("2L süt")
        snapshot("08-elle-ekle")
        app.buttons["item_save"].nyTapWhenHittable()

        app.nyTab("Dolabım").tap()
        let milk = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Süt' AND label CONTAINS '2 L'")).firstMatch
        XCTAssertTrue(milk.waitForExistence(timeout: 5), "'2L süt' should be stored as Süt, 2 L")
        snapshot("09-dolabim")
    }

    func test05_purchasedItemMovesToPantry() {
        app.nyTab("Alışveriş").tap()
        let input = app.textFields["shopping_input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Mercimek\n")

        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mercimek'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        let addToPantry = app.buttons["Mercimek dolabıma ekle"]
        XCTAssertTrue(addToPantry.waitForExistence(timeout: 5), "Checking an item should offer 'Dolabına ekleyelim mi?'")
        snapshot("10-dolabina-ekleyelim-mi")
        addToPantry.tap()

        app.nyTab("Dolabım").tap()
        // The pantry list is lazy; search instead of relying on the row being on screen.
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Mercimek")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mercimek'")).firstMatch
            .waitForExistence(timeout: 5))
    }

    func test06_profileWorksWithoutAccount() {
        app.buttons["Profil ve tercihler"].nyTapWhenHittable()
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 5))
        // UI tests run without Firebase, so the app must stay fully usable offline.
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Bu cihazda saklanıyor'")).firstMatch.exists)
        // Allergies come after the account and Premium sections; Form rows load only near the screen.
        let gluten = app.descendants(matching: .any)["allergy_gluten"]
        XCTAssertTrue(app.nyScrollUntilExists(gluten), "Allergy chips should be reachable in Profil")
        snapshot("11-profil")
    }

    func test07_quickAddAddsSeveralProductsAtOnce() {
        app.nyTab("Ekle").tap()
        let tomato = app.buttons["quick_domates"]
        XCTAssertTrue(tomato.waitForExistence(timeout: 5), "Add sheet should open on illustrated quick-add tiles")

        // Tap a tile to add one portion, then fine-tune with − / + on the tile.
        // Top-row tiles first: the grid is lazy, so scrolling down to the pepper unloads them.
        tomato.tap()
        let tomatoPlus = app.buttons["quick_plus_domates"]
        XCTAssertTrue(tomatoPlus.waitForExistence(timeout: 5), "A picked tile should show − / +")
        tomatoPlus.tap()
        tomatoPlus.tap()
        app.buttons["quick_minus_domates"].nyTapWhenHittable()
        app.buttons["quick_salatalik"].nyTapWhenHittable()

        // The iPad form sheet is short: scroll the pepper tile into view.
        let pepper = app.buttons["quick_sivri-biber"]
        // Hittable, not just loaded: on iPad a tap below the form sheet's edge dismisses the sheet.
        XCTAssertTrue(app.nyScrollUntilExists(pepper), "Sivri biber tile should be reachable")
        XCTAssertTrue(app.nyDragIntoView(pepper), "Sivri biber tile should be on screen, clear of the commit bar")
        pepper.tap()
        let pepperPlus = app.buttons["quick_plus_sivri-biber"]
        XCTAssertTrue(pepperPlus.waitForExistence(timeout: 5), "The picked pepper tile should show − / +")
        pepperPlus.tap()

        let commit = app.buttons["quick_commit"]
        XCTAssertTrue(commit.isEnabled)
        XCTAssertEqual(commit.label, "3 ürünü dolabıma ekle")
        snapshot("12-meyve-sebze")
        commit.tap()

        app.nyTab("Dolabım").tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Sivri")
        // Seeded 3 adet + 2 taps = 5 adet: quick add merges with what is already in the pantry.
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sivri biber' AND label CONTAINS '5 adet'")).firstMatch
            .waitForExistence(timeout: 5))
        snapshot("13-dolabim-gorselli")
    }

    func test08_pantryRowAdjustsAmountInline() {
        app.nyTab("Dolabım").tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Yumurta")

        let plus = app.buttons["inventory_plus_yumurta"]
        XCTAssertTrue(plus.waitForExistence(timeout: 5), "Pantry rows should offer an inline +")
        plus.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Yumurta' AND label CONTAINS '7 adet'")).firstMatch
            .waitForExistence(timeout: 5), "Seeded 6 adet + 1 = 7 adet")
        app.buttons["inventory_minus_yumurta"].nyTapWhenHittable()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Yumurta' AND label CONTAINS '6 adet'")).firstMatch
            .waitForExistence(timeout: 5))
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
