import XCTest

/// Pause is a safe place for a five-year-old: resume, restart, replay the
/// tutorial, mute and go home. The race stays frozen behind the card.
@MainActor
final class PauseTests: XCTestCase {
    func testPauseRestartHomeAndTutorialReplay() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        app.buttons["garage.go"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
        app.buttons["tutorial.skip"].tap()
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))

        // Pause shows every exit.
        app.buttons["hud.pause"].tap()
        for id in ["pause.resume", "pause.restart", "pause.tutorial", "pause.sound", "pause.home"] {
            XCTAssertTrue(app.buttons[id].waitForExistence(timeout: 5), "\(id) is missing")
        }

        // Restart returns to the countdown and the HUD, not to the pause card.
        app.buttons["pause.restart"].tap()
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["pause.resume"].exists)

        // Tutorial replay works over the paused race and returns to pause.
        app.buttons["hud.pause"].tap()
        XCTAssertTrue(app.buttons["pause.tutorial"].waitForExistence(timeout: 5))
        app.buttons["pause.tutorial"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 5))
        app.buttons["tutorial.skip"].tap()
        XCTAssertTrue(app.buttons["pause.resume"].waitForExistence(timeout: 5))

        // Resume keeps the race, home leaves it for the garage.
        app.buttons["pause.resume"].tap()
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        app.buttons["hud.pause"].tap()
        XCTAssertTrue(app.buttons["pause.home"].waitForExistence(timeout: 5))
        app.buttons["pause.home"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
    }
}
