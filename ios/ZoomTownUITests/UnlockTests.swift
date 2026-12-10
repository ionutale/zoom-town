import XCTest

/// The parent-facing Full game entry and sheet. The sheet is reachable from
/// the garage card, a locked car or track, and Settings. It shows the StoreKit
/// price, Restore Purchases and the Family Sharing note.
@MainActor
final class UnlockTests: XCTestCase {
    /// The brief's flow: a garage tap opens the sheet with the price and
    /// Restore visible.
    func testUnlockSheetShowsStorePriceAndRestore() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()

        let fullGame = app.buttons["unlock.fullGame"]
        XCTAssertTrue(fullGame.waitForExistence(timeout: 10))
        fullGame.tap()

        XCTAssertTrue(app.buttons["unlock.restore"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["unlock.price"].exists)
        XCTAssertTrue(app.buttons["unlock.buy"].exists)
        XCTAssertTrue(app.buttons["unlock.close"].exists)

        app.buttons["unlock.close"].tap()
        XCTAssertFalse(app.buttons["unlock.restore"].waitForExistence(timeout: 2))
    }

    /// Tapping a locked circuit is an unlock entry, not a dead tap.
    func testLockedTrackOpensTheUnlockSheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()

        let lockedTrack = app.buttons["garage.track.parkLoop"]
        XCTAssertTrue(lockedTrack.waitForExistence(timeout: 10))
        lockedTrack.tap()

        XCTAssertTrue(app.buttons["unlock.restore"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["unlock.price"].exists)
        app.buttons["unlock.close"].tap()
    }

    /// Tapping a locked driver is the same unlock entry.
    func testLockedCarOpensTheUnlockSheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()

        let lockedCar = app.buttons["garage.car.bunny"]
        XCTAssertTrue(lockedCar.waitForExistence(timeout: 10))
        lockedCar.tap()

        XCTAssertTrue(app.buttons["unlock.restore"].waitForExistence(timeout: 5))
        app.buttons["unlock.close"].tap()
    }

    /// Settings carries the same unlock entry plus a Restore Purchases action.
    func testSettingsHasFullGameAndRestore() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()

        let fullGame = app.buttons["settings.fullGame"]
        XCTAssertTrue(fullGame.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["settings.restore"].exists)

        fullGame.tap()
        XCTAssertTrue(app.buttons["unlock.restore"].waitForExistence(timeout: 5))
        app.buttons["unlock.close"].tap()
    }
}
