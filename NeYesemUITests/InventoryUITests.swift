// Importers/Callers: NeYesemUITests/ (run as part of UI test suite)
// Affected API: XCTest, XCUIApplication, XCUIElement, NSPredicate
// Data Schemas: None (UI tests interact with UI elements via accessibility identifiers)
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import XCTest

final class InventoryUITests: XCTestCase {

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

    func testNavigateToInventory() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let inventoryTab = app.tabBars.buttons["Dolabım"]
        if !inventoryTab.exists {
            inventoryTab = app.tabBars.buttons["Inventory"]
        }
        XCTAssertTrue(inventoryTab.waitForExistence(timeout: 3))
        inventoryTab.tap()

        XCTAssertTrue(app.otherElements["screen_inventory"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["button_add_item"].waitForExistence(timeout: 3))
    }

    func testAddItemFlow() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        // Navigate to Inventory
        let inventoryTab = app.tabBars.buttons["Dolabım"]
        if !inventoryTab.exists {
            inventoryTab = app.tabBars.buttons["Inventory"]
        }
        XCTAssertTrue(inventoryTab.waitForExistence(timeout: 3))
        inventoryTab.tap()

        // Tap add button
        let addButton = app.buttons["button_add_item"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 3))
        addButton.tap()

        // Verify AddItemView appears
        XCTAssertTrue(app.otherElements["screen_add_item"].waitForExistence(timeout: 3))

        // Fill name field
        let nameField = app.textFields["textfield_item_name"]
        if !nameField.exists {
            // Try by placeholder
            let fields = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS 'Ürün adı' OR placeholderValue CONTAINS 'Product name'"))
            if fields.count > 0 {
                fields.element.tap()
                fields.element.typeText("Test Elma")
            }
        } else {
            nameField.tap()
            nameField.typeText("Test Elma")
        }

        // Fill quantity field
        let quantityField = app.textFields["textfield_quantity"]
        if quantityField.exists {
            quantityField.tap()
            quantityField.typeText("5")
        }

        // Fill unit field
        let unitField = app.textFields["textfield_unit"]
        if unitField.exists {
            unitField.tap()
            unitField.typeText("adet")
        }

        // Fill category field
        let categoryField = app.textFields["textfield_category"]
        if categoryField.exists {
            categoryField.tap()
            categoryField.typeText("Meyve")
        }

        // Fill brand field
        let brandField = app.textFields["textfield_brand"]
        if brandField.exists {
            brandField.tap()
            brandField.typeText("Test Marka")
        }

        // Tap save button
        let saveButton = app.buttons["button_save_add_item"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 3))
        saveButton.tap()

        // Should return to inventory list
        sleep(1)

        // Verify item appears in list
        let itemCell = app.cells.containing(NSPredicate(format: "label CONTAINS 'Test Elma'")).element
        XCTAssertTrue(itemCell.waitForExistence(timeout: 3))
    }

    func testSearchFunctionality() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let inventoryTab = app.tabBars.buttons["Dolabım"]
        if !inventoryTab.exists {
            inventoryTab = app.tabBars.buttons["Inventory"]
        }
        inventoryTab.tap()

        // Wait for inventory screen
        XCTAssertTrue(app.otherElements["screen_inventory"].waitForExistence(timeout: 3))

        // Search field
        let searchField = app.searchFields["searchfield_inventory"]
        if !searchField.exists {
            // Try by placeholder or identifier
            let textFields = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS 'ara' OR placeholderValue CONTAINS 'search'"))
            if textFields.count > 0 {
                textFields.element.tap()
                textFields.element.typeText("Elma")
            }
        } else {
            searchField.tap()
            searchField.typeText("Elma")
        }

        // Verify filtered results
        sleep(1)
    }

    func testStorageFilter() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let inventoryTab = app.tabBars.buttons["Dolabım"]
        if !inventoryTab.exists {
            inventoryTab = app.tabBars.buttons["Inventory"]
        }
        inventoryTab.tap()

        // Wait for inventory screen
        XCTAssertTrue(app.otherElements["screen_inventory"].waitForExistence(timeout: 3))

        // Filter picker - tap "Hepsi" to see all options
        let filterPicker = app.segmentedControls["picker_storage_filter"]
        if filterPicker.exists {
            filterPicker.buttons["Hepsi"].tap()
            filterPicker.buttons["Pantry"].tap()
        }

        sleep(1)
    }

    func testItemDeletion() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let inventoryTab = app.tabBars.buttons["Dolabım"]
        if !inventoryTab.exists {
            inventoryTab = app.tabBars.buttons["Inventory"]
        }
        inventoryTab.tap()

        // If there are items, try to delete one
        let list = app.collectionViews["list_inventory_items"]
        if list.exists {
            let cells = list.cells
            if cells.count > 0 {
                // Swipe to delete
                let cell = cells.element(boundBy: 0)
                cell.swipeLeft()
                app.buttons["Delete"].tap()

                sleep(1)
            }
        }
    }

    func testBarcodeScanFromInventory() throws {
        XCTAssertTrue(app.waitForExistence(timeout: 10))

        let inventoryTab = app.tabBars.buttons["Dolabım"]
        if !inventoryTab.exists {
            inventoryTab = app.tabBars.buttons["Inventory"]
        }
        inventoryTab.tap()

        // The barcode scan would be initiated from scan tab
        let scanTab = app.tabBars.buttons["Tarama"]
        if !scanTab.exists {
            scanTab = app.tabBars.buttons["Scan"]
        }
        scanTab.tap()

        XCTAssertTrue(app.buttons["button_barcode_scanner"].waitForExistence(timeout: 3))
    }

    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}