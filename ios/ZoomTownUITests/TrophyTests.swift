import XCTest

/// The three-star trophy is a one-time moment that needs both three stars and
/// the Full unlock. A child who reaches three stars in the Free tier sees it
/// once after the purchase, and never again.
@MainActor
final class TrophyTests: XCTestCase {
    private func launch(arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    func testTrophyAppearsOnceAtThreeStarsWithFullUnlock() {
        // Free tier: three stars are already saved, but the trophy waits for
        // the Full unlock.
        var app = launch(arguments: ["-reset-save", "-demo-seed-profile", "3"])
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.otherElements["trophy.root"].waitForExistence(timeout: 2))

        app.terminate()

        // Full unlock: the pending three-star trophy surfaces once.
        app = launch(arguments: ["-unlock-demo", "-demo-seed-profile", "3"])
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.otherElements["trophy.root"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["trophy.close"].exists)
        app.buttons["trophy.close"].tap()
        XCTAssertFalse(app.otherElements["trophy.root"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 5))

        app.terminate()

        // Same save after relaunch: the trophy stays seen.
        app = launch(arguments: ["-unlock-demo", "-demo-seed-profile", "3"])
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.otherElements["trophy.root"].waitForExistence(timeout: 3))
    }

    /// The finish card's two exits both work: Again restarts the same race,
    /// Home returns to the garage.
    func testResultsAgainRestartsAndHomeReturnsToGarage() {
        var app = launch(arguments: ["-reset-save", "-unlock-demo", "-demo-results"])
        XCTAssertTrue(app.otherElements["results.root"].waitForExistence(timeout: 10))
        app.buttons["results.again"].tap()
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.otherElements["results.root"].exists)

        app.terminate()

        app = launch(arguments: ["-unlock-demo", "-demo-results"])
        XCTAssertTrue(app.otherElements["results.root"].waitForExistence(timeout: 10))
        app.buttons["results.home"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
    }
}
