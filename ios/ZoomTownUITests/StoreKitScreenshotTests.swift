import StoreKitTest
import XCTest

/// Captures the Full game sheet with the real StoreKit `displayPrice`. The
/// normal screenshot script launches the app with `simctl`, which has no
/// StoreKit test session, so the price would be unavailable. These two tests
/// run through the UI harness instead and attach the exact screen pixels for
/// `scripts/capture-screenshots.sh` to extract.
///
/// They use `-reset-save`, so no purchase is made and the set stays consistent.
@MainActor
final class StoreKitScreenshotTests: XCTestCase {
    func testFullGameSheetItalian() throws {
        try capture(lang: "it", storefront: "ITA", locale: "it_IT", price: "2,99")
    }

    func testFullGameSheetEnglish() throws {
        try capture(lang: "en", storefront: "USA", locale: "en_US", price: "2.99")
    }

    private func capture(
        lang: String,
        storefront: String,
        locale: String,
        price: String
    ) throws {
        // The 26.4+ simulator cannot sync the StoreKit test configuration from
        // xcodebuild (FB22237318): storefront/locale overrides and purchases
        // fail there, so the locale price cannot be verified. The 18.5 floor
        // runs these tests for real.
        if StoreKitTestSupport.hasKnownSimulatorRegression {
            throw XCTSkip(StoreKitTestSupport.skipReason)
        }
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
        session.storefront = storefront
        session.locale = Locale(identifier: locale)

        let app = XCUIApplication()
        defer {
            app.terminate()
            session.clearTransactions()
        }

        app.launchArguments = ["-reset-save", "-demo-lang", lang]
        app.launch()
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["unlock.fullGame"].waitForExistence(timeout: 10))
        app.buttons["unlock.fullGame"].tap()

        let buy = app.buttons["unlock.buy"]
        XCTAssertTrue(buy.waitForExistence(timeout: 10))
        guard StoreKitTestSupport.waitUntilEnabled(buy, timeout: 10) else {
            if StoreKitTestSupport.hasKnownSimulatorRegression {
                throw XCTSkip(StoreKitTestSupport.skipReason)
            }
            XCTFail("The StoreKit product never loaded")
            return
        }

        let priceValue = app.staticTexts["unlock.price"].value as? String ?? ""
        XCTAssertTrue(
            priceValue.contains(price),
            "StoreKit price '\(priceValue)' did not contain '\(price)'"
        )

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "full-game-sheet-\(lang)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
