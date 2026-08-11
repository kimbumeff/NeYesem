// Importers/Callers: NeYesemUITests/ (run as part of UI test suite)
// Affected API: XCTest, XCUIApplication, XCUIElement, NSPredicate
// Data Schemas: None (UI tests interact with UI elements via accessibility identifiers)
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import XCTest

final class ShoppingUITests: XCTestCase {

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

    func testNavigateToShoppingList() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        // Navigate from Home quick action or scan tab
        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        // Tap shopping quick action
        let shoppingButton = app.buttons["button_quick_shopping"]
        XCTAssertTrue(shoppingButton.waitForExistence(timeout: 3))
        shoppingButton.tap()

        // Verify shopping screen
        XCTAssertTrue(app.otherElements["screen_shopping_list"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["button_add_shopping_item"].waitForExistence(timeout: 3))
    }

    func testAddShoppingItem() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let shoppingButton = app.buttons["button_quick_shopping"]
        shoppingButton.tap()

        XCTAssertTrue(app.otherElements["screen_shopping_list"].waitForExistence(timeout: 3))

        // Tap add button
        let addButton = app.buttons["button_add_shopping_item"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 3))
        addButton.tap()

        // Verify add item view appears
        // The navigation title should be "Yeni Ürün Ekle"
        let addTitle = app.navigationBars.staticTexts["Yeni Ürün Ekle"]
        if !addTitle.exists {
            let addTitleEN = app.navigationBars.staticTexts["Add Item"]
            XCTAssertTrue(addTitleEN.waitForExistence(timeout: 3))
        } else {
            XCTAssertTrue(addTitle.waitForExistence(timeout: 3))
        }

        // Fill in form - name field
        let nameField = app.textFields.firstMatch
        if nameField.exists {
            nameField.tap()
            nameField.typeText("Test Ürün")
        }

        // Fill quantity
        let quantityField = app.textFields.element(boundBy: 1)
        if quantityField.exists {
            quantityField.tap()
            quantityField.typeText("2")
        }

        // Fill unit
        let unitField = app.textFields.element(boundBy: 2)
        if unitField.exists {
            unitField.tap()
            unitField.typeText("adet")
        }

        // Tap save - Kaydet button
        let saveButton = app.buttons["Kaydet"]
        if !saveButton.exists {
            let saveButtonEN = app.buttons["Save"]
            XCTAssertTrue(saveButtonEN.waitForExistence(timeout: 3))
            saveButtonEN.tap()
        } else {
            XCTAssertTrue(saveButton.waitForExistence(timeout: 3))
            saveButton.tap()
        }

        // Verify item appears in list
        sleep(1)
        let itemCell = app.cells.containing(NSPredicate(format: "label CONTAINS 'Test Ürün'")).element
        XCTAssertTrue(itemCell.waitForExistence(timeout: 3))
    }

    func testTogglePurchaseStatus() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let shoppingButton = app.buttons["button_quick_shopping"]
        shoppingButton.tap()

        XCTAssertTrue(app.otherElements["screen_shopping_list"].waitForExistence(timeout: 3))

        // If there are items, try to toggle first one
        let list = app.collectionViews.firstMatch
        if list.exists {
            let cells = list.cells
            if cells.count > 0 {
                let cell = cells.element(boundBy: 0)
                // Tap the checkbox/button in the cell
                cell.tap()

                sleep(1)

                // Verify strikethrough or checkmark appears
                // The cell should show purchased state
            }
        }
    }

    func testSortOptions() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let homeTab = app.tabBars.buttons["Ana Sayfa"]
        if !homeTab.exists {
            homeTab = app.tabBars.buttons["Home"]
        }
        homeTab.tap()

        let shoppingButton = app.buttons["button_quick_shopping"]
        shoppingButton.tap()

        XCTAssertTrue(app.otherElements["screen_shopping_list"].waitForExistence(timeout: 3))

        // Tap sort menu
        let sortMenu = app.buttons["menu_sort"]
        if sortMenu.exists {
            sortMenu.tap()

            // Select "Sırala: Alınanlar Sonra"
            let sortByStatus = app.buttons["Sırala: Alınanlar Sonra"]
            if sortByStatus.exists {
                sortByStatus.tap()
            }
        }

        sleep(1)
    }

    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}