import XCTest
import StoreKit
import StoreKitTest

/// Paywall A/B layouts, opened from Profil → Premium. Under `-uiTesting` StoreKit is off
/// (`SubscriptionStore(isEnabled: false)`), so the plan area shows "Satın alma bu sürümde kapalı."
/// and no purchase can happen; the layout is forced with `-paywallVariant a|b`.
final class PaywallUITests: XCTestCase {
    private static let titleA = "Dolabını fotoğrafla doldur"
    private static let titleB = "lezzete dönüşsün"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test01_variantAShowsCalmLayout() {
        let app = nyLaunchApp(arguments: ["-paywallVariant", "a"])
        openPaywall(in: app)

        // Check the visible headline as well as the variant layout.
        XCTAssertTrue(app.nyElement(labelContaining: Self.titleA).nyWait())
        nySnapshot("paywall-a")
        closePaywall(in: app, title: Self.titleA)
    }

    func test02_variantBShowsIllustratedLayoutWithAllFeatures() {
        let app = nyLaunchApp(arguments: ["-paywallVariant", "b"])
        openPaywall(in: app)

        let titleFound = app.nyElement(labelContaining: Self.titleB).nyWait()
        if !titleFound { print(app.debugDescription) }
        XCTAssertTrue(titleFound, "Variant B headline")
        nySnapshot("paywall-b")
        // The plan area sits below the illustration; on the iPad form sheet it starts off screen.
        let purchaseOff = app.nyElement(labelContaining: "Satın alma bu sürümde kapalı")
        app.nyScrollTo(purchaseOff)
        XCTAssertTrue(purchaseOff.nyWait(), "StoreKit is off under UI tests and the paywall says so")

        let dishAnalysis = app.nyElement(labelContaining: "Tabağının fotoğrafını çek")
        app.nyScrollTo(dishAnalysis)
        XCTAssertTrue(dishAnalysis.exists, "Variant B lists every Premium AI feature")
        nySnapshot("paywall-b-ozellikler")

        let terms = app.nyElement(labelContaining: "Kullanım Koşulları")
        app.nyScrollTo(terms)
        XCTAssertTrue(terms.exists, "Terms of Use link must be on the paywall")
        XCTAssertTrue(app.nyElement(labelContaining: "Gizlilik Politikası").exists, "Privacy Policy link must be on the paywall")
        XCTAssertTrue(app.buttons["premium_redeem_code"].exists, "Offer codes can be redeemed from the paywall")
        // Close from the terms section using the fixed toolbar, without a sheet-dismiss gesture.
        closePaywall(in: app, title: Self.titleB)
    }

    #if targetEnvironment(simulator)
    // On a fresh iOS 27 simulator, configuring StoreKitTest before the target
    // has run can return notEntitled and leave the app outside the local catalog.
    private func registerStoreKitTarget() {
        let previous = XCUIApplication()
        if previous.state != .notRunning { previous.terminate() }
        if #available(iOS 27.0, *) {
            let bootstrap = nyLaunchApp()
            bootstrap.terminate()
            XCTAssertTrue(bootstrap.wait(for: .notRunning, timeout: 20))
        }
    }

    // Real StoreKit APIs, local StoreKitTest transactions only. Keep Firebase disabled.
    @MainActor
    func testAnnualExpiryFromExistingSubscription() async throws {
        registerStoreKitTarget()
        let url = try XCTUnwrap(Bundle(for: PaywallUITests.self).url(forResource: "NeYesem", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        session.timeRate = .realTime
        XCTAssertTrue(session.disableDialogs, "StoreKitTest requires a registered simulator target")
        defer {
            session.clearTransactions()
            session.resetToDefaultState()
        }
        let id = "com.neyesem.premium.yearly"
        try await session.buyProduct(identifier: id)
        let transactionIDs = session.allTransactions().map { $0.identifier }
        XCTAssertEqual(transactionIDs.count, 1)
        let app = nyLaunchApp(arguments: ["-localStoreKitTest"])
        defer { app.terminate() }
        tapProfile(app)
        let row = app.descendants(matching: .any).matching(identifier: "premium_plan").firstMatch
        XCTAssertTrue(app.nyScrollUntilExists(row))
        let active = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "Premium"), object: row)
        await fulfillment(of: [active], timeout: 45)
        XCTAssertTrue(app.nyScrollTo(app.buttons["premium_manage"]))
        print("Checkout phase existing annual verified")
        try session.expireSubscription(productIdentifier: id)
        checkInactiveProfile(app, session: session, transactionIDs: transactionIDs, plan: "yearly")
    }

    func test03_yearlyPurchaseUnlocksPremium() throws {
        try purchasePlan("yearly", variant: "a")
    }

    func test04_monthlyPurchaseUnlocksPremium() throws {
        try purchasePlan("monthly", variant: "b")
    }

    func test00_delayedCheckoutAllowsExitButNeverUnlocksOrRecharges() throws {
        try purchasePlan("yearly", variant: "a", delayed: true)
    }

    private func purchasePlan(_ plan: String, variant: String, delayed: Bool = false) throws {
        let url = try XCTUnwrap(Bundle(for: PaywallUITests.self).url(forResource: "NeYesem", withExtension: "storekit"))
        // Stop the previous app before resetting the shared simulator store.
        registerStoreKitTarget()
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        session.timeRate = .realTime
        XCTAssertTrue(session.disableDialogs, "StoreKitTest requires a registered simulator target")
        defer {
            session.clearTransactions()
            session.resetToDefaultState()
        }
        let app = nyLaunchApp(arguments: ["-paywallVariant", variant, "-localStoreKitTest"]
                              + (delayed ? ["-simulateDelayedCheckout"] : []))
        defer { app.terminate() }
        openPaywall(in: app)
        let buy = app.buttons["paywall_purchase"]
        XCTAssertTrue(buy.waitForExistence(timeout: 20), "The StoreKit test catalog must load")
        let id = "com.neyesem.premium." + plan
        let option = app.buttons["paywall_plan_" + id]
        let disclosure = app.staticTexts["paywall_price_disclosure"]
        XCTAssertTrue(disclosure.waitForExistence(timeout: 10))
        // Scroll until the plan's center is inside the sheet's visible list. A partially
        // visible cell may report isHittable even when its center is behind the footer.
        let close = app.buttons["paywall_close"]
        for _ in 0..<10 {
            let top = close.frame.maxY + 8
            let bottom = disclosure.frame.minY - 12
            let center = (top + bottom) / 2
            if option.exists && option.isHittable && option.frame.midY > top && option.frame.midY < bottom { break }
            let delta: CGFloat = option.exists && !option.frame.isEmpty && option.frame.midY < top ? 1 : -1
            let distance = min(175, (bottom - top) * 0.55)
            let from = app.coordinate(withNormalizedOffset: .zero).withOffset(
                CGVector(dx: buy.frame.midX, dy: center - delta * distance / 2)
            )
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: delta * distance)),
                       withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        XCTAssertTrue(option.isHittable)
        XCTAssertGreaterThan(option.frame.midY, close.frame.maxY)
        XCTAssertLessThan(option.frame.midY, disclosure.frame.minY)
        if !option.isSelected { option.nyTapWhenHittable() }
        XCTAssertTrue(option.isSelected)
        XCTAssertTrue(session.allTransactions().isEmpty, "Choosing a plan must not initiate a purchase")
        if ProcessInfo.processInfo.environment["CHECK_CATALOG"] == "1" {
            let foundLocal = option.value as? String == "NYQA-local"
            print("Checkout phase catalog local=\(foundLocal) dialogsOff=\(session.disableDialogs)")
            guard foundLocal else {
                nySnapshot("catalog-missing")
                return XCTFail("App did not receive the marked local StoreKit catalog. Purchase blocked.")
            }
            session.disableDialogs = true
            XCTAssertTrue(session.disableDialogs)
        }
        nySnapshot("premium-" + plan)
        XCTAssertTrue(buy.isEnabled && buy.isHittable)
        // Keep accessibility and test-store queries out of the system checkout transition.
        // Signals only synchronize the processes. StoreKit and the UI must independently agree.
        if delayed {
            let waiting = XCTDarwinNotificationExpectation(notificationName: "com.neyesem.uitest.checkout.waiting")
            buy.tap()
            let outcome = XCTWaiter().wait(for: [waiting], timeout: 45)
            let notice = app.staticTexts["store_wait_message"]
            let visible = notice.waitForExistence(timeout: 15)
            nySnapshot("delayed-test")
            XCTAssertEqual(outcome, .completed)
            XCTAssertTrue(visible && notice.isHittable)
            XCTAssertTrue(buy.label.contains("Apple"))
            XCTAssertTrue(buy.exists && !buy.isEnabled)
            XCTAssertTrue(close.isEnabled && close.isHittable)
            XCTAssertTrue(notice.label.contains("Bu ekranı kapatabilirsin"))
            let buttonFrame = close.frame
            let messageFrame = notice.frame
            print("Checkout phase frames close=\(buttonFrame) message=\(messageFrame)")
            XCTAssertFalse(buttonFrame.isEmpty || messageFrame.isEmpty)
            XCTAssertFalse(buttonFrame.intersects(messageFrame))
            XCTAssertLessThanOrEqual(buttonFrame.maxY, messageFrame.minY)
            close.tap()
            XCTAssertTrue(close.nyWaitForDisappearance())
            XCTAssertTrue(app.navigationBars["Profil"].nyWait())
            let restore = app.buttons["premium_restore"]
            // A disabled restore control cannot be required to accept a tap.
            // Closing the paywall returns to the upgrade row, *below* restore.
            // Move toward the top in small steps without pulling down the profile sheet.
            for _ in 0..<5 {
                if restore.exists { break }
                let point = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.36))
                point.press(forDuration: 0.05, thenDragTo: point.withOffset(CGVector(dx: 0, dy: 170)),
                            withVelocity: .slow, thenHoldForDuration: 0.2)
            }
            XCTAssertTrue(restore.waitForExistence(timeout: 5))
            XCTAssertTrue(restore.exists && !restore.isEnabled)
            XCTAssertTrue(app.nyScrollTo(app.buttons["premium_upgrade"]))
            XCTAssertTrue(session.allTransactions().isEmpty)
            return
        }
        let started = XCTDarwinNotificationExpectation(notificationName: "com.neyesem.uitest.checkout.started")
        let returned = XCTDarwinNotificationExpectation(notificationName: "com.neyesem.uitest.checkout.returned")
        let card = XCTDarwinNotificationExpectation(notificationName: "com.neyesem.uitest.checkout.card")
        let settled = XCTDarwinNotificationExpectation(notificationName: "com.neyesem.uitest.checkout.settled")
        buy.tap()
        XCTAssertEqual(XCTWaiter().wait(for: [started], timeout: 30), .completed, "Checkout tap did not reach the app")
        print("Checkout phase started")
        let outcome = XCTWaiter().wait(for: [returned], timeout: 120)
        if outcome != .completed {
            nySnapshot("checkout-blocked")
            print("Checkout phase timeout records=\(session.allTransactions().count)")
        }
        XCTAssertEqual(outcome, .completed, "StoreKit purchase action did not return")
        print("Checkout phase StoreKit returned")
        XCTAssertEqual(XCTWaiter().wait(for: [settled], timeout: 120), .completed, "Checkout did not return to the paywall")
        print("Checkout phase settled")
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
        XCTAssertEqual(XCTWaiter().wait(for: [card], timeout: 30), .completed, "Active card must appear after delivery")
        print("Checkout phase card appeared")
        // The accessibility hierarchy is replaced as the purchase sheet closes.
        // Capture the frame first, then resolve only the first matching active label.
        nySnapshot("premium-active-" + plan)
        let active = app.staticTexts.matching(identifier: "paywall_active").firstMatch
        XCTAssertTrue(active.waitForExistence(timeout: 90), "Verified purchase must unlock the active card")
        XCTAssertEqual(active.label, "Premium açık")
        XCTAssertFalse(app.buttons.matching(identifier: "paywall_purchase").firstMatch.exists)
        let completed = session.allTransactions()
        XCTAssertEqual(completed.count, 1, "Only one purchase is expected")
        XCTAssertEqual(completed.map { $0.productIdentifier }, [id])
        XCTAssertTrue(completed.first?.state == .purchased)
        print("Checkout phase active label and single purchase verified")
        app.buttons["paywall_close"].nyTapWhenHittable()
        XCTAssertTrue(app.navigationBars["Profil"].nyWait())
        // Re-enter through Home like a returning subscriber. A fast downward swipe
        // can dismiss the sheet when the shorter active section replaces the upgrade card.
        app.navigationBars["Profil"].buttons["Bitti"].nyTapWhenHittable()
        XCTAssertTrue(app.navigationBars["Profil"].nyWaitForDisappearance())
        tapProfile(app)
        if !app.navigationBars["Profil"].nyWait() {
            nySnapshot("profile-missing")
            return XCTFail("Turkish profile title missing")
        }
        let restore = app.buttons["premium_restore"]
        XCTAssertTrue(app.nyScrollTo(restore))
        XCTAssertTrue(app.staticTexts["premium_renewal_status"].waitForExistence(timeout: 8))
        nySnapshot("premium-profile-" + plan)
        let transactionIDs = completed.map { $0.identifier }
        XCTAssertEqual(session.allTransactions().map { $0.identifier }, transactionIDs)
        // The profile can appear before the asynchronous StoreKit status refresh finishes.
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            restore.isEnabled && restore.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 60), .completed, "Restore must be ready")
        restore.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 90))
        XCTAssertTrue(app.staticTexts["Premium aboneliğin geri yüklendi."].exists)
        XCTAssertEqual(session.allTransactions().map { $0.identifier }, transactionIDs)
        XCTAssertEqual(Set(session.allTransactions().map { $0.productIdentifier }), [id])
        app.alerts.firstMatch.buttons["Tamam"].nyTapWhenHittable()
        XCTAssertTrue(app.alerts.firstMatch.nyWaitForDisappearance())
        // End the local entitlement only after all positive checkout and restore checks.
        if plan == "monthly" {
            try session.refundTransaction(identifier: XCTUnwrap(transactionIDs.first))
        } else {
            try session.expireSubscription(productIdentifier: id)
            print("Checkout phase expiry requested")
            let testEnd = session.allTransactions().first?.expirationDate
            print("Checkout phase test end exists=\(testEnd != nil) elapsed=\((testEnd ?? .distantFuture) <= Date()) dialogsOff=\(session.disableDialogs)")
        }
        checkInactiveProfile(app, session: session, transactionIDs: transactionIDs, plan: plan)
    }

    private func checkInactiveProfile(_ app: XCUIApplication, session: SKTestSession, transactionIDs: [UInt], plan: String) {
        // Reopen the same profile section to avoid offscreen cells masquerading as absence.
        app.navigationBars["Profil"].buttons["Bitti"].nyTapWhenHittable()
        XCTAssertTrue(app.navigationBars["Profil"].nyWaitForDisappearance())
        tapProfile(app)
        if !app.navigationBars["Profil"].nyWait() {
            nySnapshot("profile-missing")
            return XCTFail("Turkish profile title missing")
        }
        let planRow = app.descendants(matching: .any).matching(identifier: "premium_plan").firstMatch
        XCTAssertTrue(app.nyScrollUntilExists(planRow))
        let freePlan = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            planRow.value as? String == "Ücretsiz"
        }, object: nil)
        let freeResult = XCTWaiter().wait(for: [freePlan], timeout: 45)
        if freeResult != .completed {
            let value = planRow.value as? String
            print("Checkout phase expiry valueMissing=\(value == nil) premium=\(value?.contains("Premium") == true) manage=\(app.buttons["premium_manage"].exists) upgrade=\(app.buttons["premium_upgrade"].exists)")
            nySnapshot("expiry-test")
            let remaining = session.allTransactions()
            let ended = remaining.filter { ($0.expirationDate ?? .distantFuture) <= Date() }
            print("Checkout phase after timeout records=\(remaining.count) elapsed=\(ended.count)")
        }
        XCTAssertEqual(freeResult, .completed)
        XCTAssertEqual(planRow.value as? String, "Ücretsiz")
        XCTAssertTrue(app.nyScrollTo(app.buttons["premium_restore"]))
        XCTAssertTrue(app.nyScrollTo(app.buttons["premium_upgrade"]),
                      "Refunded or expired access must no longer grant Premium")
        XCTAssertFalse(app.buttons["premium_manage"].exists)
        XCTAssertEqual(session.allTransactions().map { $0.identifier }, transactionIDs)
        print("Checkout phase inactive " + plan)
    }
    #endif

    // MARK: - Helpers

    private func tapProfile(_ app: XCUIApplication) {
        let button = app.buttons["home_profile"]
        if !button.waitForExistence(timeout: UITestTimeout.long) {
            nySnapshot("profile-missing")
            return XCTFail("Profile button missing")
        }
        print("Checkout phase profile label Turkish=\(button.label == "Profil ve tercihler")")
        XCTAssertEqual(button.label, "Profil ve tercihler")
        button.nyTapWhenHittable()
    }

    private func openPaywall(in app: XCUIApplication) {
        tapProfile(app)
        if !app.navigationBars["Profil"].nyWait() {
            nySnapshot("profile-missing")
            return XCTFail("Turkish profile title missing")
        }
        let upgrade = app.buttons["premium_upgrade"]
        // On the iPad form sheet the swipe can park the card under the Profil navigation bar: it
        // still reports hittable, but the tap lands on the bar. Drag it back into the open first;
        // the paywall's own "Kapat" proves the sheet is up, else scroll and tap again.
        let paywallClose = app.buttons["paywall_close"]
        let navBar = app.navigationBars["Profil"]
        for _ in 0..<3 {
            XCTAssertTrue(app.nyScrollTo(upgrade), "Premium upgrade card should be reachable in Profil")
            if upgrade.frame.minY < navBar.frame.maxY + 8 {
                let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: 220)))
            }
            upgrade.nyTapWhenHittable()
            if paywallClose.nyWait(timeout: UITestTimeout.standard) { return }
        }
        print(app.debugDescription)
        XCTFail("The paywall sheet did not open from Profil")
    }

    private func closePaywall(in app: XCUIApplication, title: String) {
        let close = app.buttons["paywall_close"]
        close.nyTapWhenHittable()
        XCTAssertTrue(close.nyWaitForDisappearance(timeout: UITestTimeout.long))
        XCTAssertTrue(app.navigationBars["Profil"].nyWait())
        XCTAssertTrue(app.navigationBars["Profil"].buttons["Bitti"].isHittable)
        // The sheet has already disappeared. Query once after Profile is interactive.
        // A second predicate wait on the entire tree can time out inside a single query.
        XCTAssertFalse(app.nyElement(labelContaining: title).exists)
    }
}
