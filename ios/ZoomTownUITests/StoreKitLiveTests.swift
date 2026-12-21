import StoreKitTest
import XCTest

/// The real money path, driven by StoreKit Test rather than the DEBUG
/// full-entitlement demo: load the committed product, buy it, reinstall and
/// restore it, then refund it and prove paid content locks again while the
/// child's stars survive.
///
/// The UI test bundle carries `ZoomTown.storekit`; `SKTestSession` loads the
/// product and owns the purchase/refund transactions. The iOS 26.4/26.5
/// simulator cannot load this configuration under `xcodebuild`, so that
/// runtime skips with the signed-sandbox pointer instead of passing silently.
@MainActor
final class StoreKitLiveTests: XCTestCase {
    private let productID = "com.aiu_media.zoomtown.full"

    func testLivePurchaseRestoreAfterReinstallAndRefundRelock() async throws {
        // The 26.4+ simulator cannot sync the StoreKit test configuration from
        // xcodebuild (FB22237318). Even when the product loads from cache,
        // `buyProduct` and session overrides fail there; the 18.5 floor runs
        // this test for real.
        if StoreKitTestSupport.hasKnownSimulatorRegression {
            throw XCTSkip(StoreKitTestSupport.skipReason)
        }
        let session = try makeSession()
        let app = XCUIApplication()
        defer {
            app.terminate()
            session.clearTransactions()
        }

        // A fresh install with three saved stars proves the refund keeps them.
        launch(app, ["-reset-save", "-demo-seed-profile", "3"])
        XCTAssertEqual(
            app.buttons["profile.star"].value as? String,
            "Stelle: 3 di 3"
        )
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["unlock.fullGame"].exists)

        app.buttons["unlock.fullGame"].tap()
        XCTAssertTrue(app.buttons["unlock.buy"].waitForExistence(timeout: 10))

        let buy = app.buttons["unlock.buy"]
        guard StoreKitTestSupport.waitUntilEnabled(buy, timeout: 10) else {
            if StoreKitTestSupport.hasKnownSimulatorRegression {
                throw XCTSkip(StoreKitTestSupport.skipReason)
            }
            XCTFail("The StoreKit product never loaded")
            return
        }

        // The title comes from StoreKit's displayPrice, not a hardcoded string.
        let price = app.staticTexts["unlock.price"]
        XCTAssertTrue(price.waitForExistence(timeout: 10))
        let priceValue = try XCTUnwrap(price.value as? String)
        XCTAssertTrue(
            priceValue.contains("2.99"),
            "StoreKit price was '\(priceValue)'"
        )

        // The StoreKit confirmation sheet cannot be driven from UI automation
        // on this simulator, so the test owns the same live transaction through
        // the test session. Backgrounding the app exercises the production
        // `Transaction.currentEntitlements` refresh path that also runs on
        // foreground. The signed-sandbox checklist covers the tapped Buy path.
        try await session.buyProduct(identifier: productID)
        XCUIDevice.shared.press(.home)
        app.activate()
        if app.buttons["unlock.close"].waitForExistence(timeout: 5) {
            app.buttons["unlock.close"].tap()
        }

        // A successful purchase removes the garage card without a relaunch.
        // The seeded three stars also surface the trophy exactly once.
        dismissTrophyAfterPurchase(app)
        XCTAssertFalse(app.buttons["unlock.fullGame"].exists)

        // Paid content is live: the polar bear and Snow Town are selectable.
        let polarBear = app.buttons["garage.car.polarBear"]
        XCTAssertTrue(polarBear.waitForExistence(timeout: 5))
        XCTAssertTrue(polarBear.isHittable)
        polarBear.tap()
        let selected = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == 'Selezionato'"),
            object: polarBear
        )
        await fulfillment(of: [selected], timeout: 5)
        XCTAssertTrue(app.buttons["garage.track.snowTown"].exists)

        // Reinstall: wipe the local save and cache. StoreKit 2 keeps the
        // non-consumable in `currentEntitlements`, so the fresh install should
        // return full without a purchase; Restore Purchases must also run and
        // leave it full.
        launch(app, ["-reset-save", "-demo-seed-profile", "3"])
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        dismissTrophyAfterPurchase(app)
        XCTAssertFalse(
            app.buttons["unlock.fullGame"].exists,
            "A reinstall did not recover the purchase"
        )

        app.buttons["settings.open"].tap()
        let restore = app.buttons["settings.restore"]
        XCTAssertTrue(restore.waitForExistence(timeout: 10))
        restore.tap()
        XCTAssertTrue(app.buttons["settings.close"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["settings.storeMessage"].exists)
        app.buttons["settings.close"].tap()
        XCTAssertFalse(app.buttons["unlock.fullGame"].exists)

        // Refund the only transaction. The live app re-locks from
        // `Transaction.updates`; a background/foreground also refreshes it.
        let transaction = try XCTUnwrap(
            session.allTransactions().first {
                $0.productIdentifier == productID
            }
        )
        try session.refundTransaction(identifier: transaction.identifier)

        let card = app.buttons["unlock.fullGame"]
        if !card.waitForExistence(timeout: 5) {
            XCUIDevice.shared.press(.home)
            app.activate()
        }
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Refund did not re-lock")
        XCTAssertEqual(
            app.buttons["garage.car.bunny"].value as? String,
            "Bloccato"
        )

        // The child's stars survive the re-lock.
        app.buttons["garage.back"].tap()
        XCTAssertEqual(
            app.buttons["profile.star"].value as? String,
            "Stelle: 3 di 3"
        )
    }

    /// The seed has three stars, so a successful purchase (or restore) shows
    /// the one-time trophy over the garage. Close it, or wait for the sheet to
    /// clear when the trophy is already seen.
    private func dismissTrophyAfterPurchase(_ app: XCUIApplication) {
        let trophy = app.buttons["trophy.close"]
        if trophy.waitForExistence(timeout: 20) {
            trophy.tap()
            return
        }
        let sheetGone = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: app.buttons["unlock.restore"]
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [sheetGone], timeout: 20),
            .completed,
            "The Full game sheet stayed open"
        )
    }

    private func makeSession() throws -> SKTestSession {
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(
                forResource: "ZoomTown",
                withExtension: "storekit"
            ),
            "ZoomTown.storekit is missing from the UI test bundle"
        )
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        session.askToBuyEnabled = false
        session.storefront = "USA"
        session.locale = Locale(identifier: "en_US")
        return session
    }

    private func launch(_ app: XCUIApplication, _ arguments: [String]) {
        app.terminate()
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
    }
}
