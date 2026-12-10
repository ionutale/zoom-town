import XCTest

@MainActor
final class FlowTests: XCTestCase {
    /// The first-run path a child takes: a shape, GO, the tutorial and the HUD.
    /// `-reset-save` makes the test start from an empty three-slot save.
    func testThreeTapsToDrivingAndTutorial() {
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
        XCTAssertTrue(app.buttons["hud.pause"].exists)
        XCTAssertTrue(app.buttons["hud.steerLeft"].exists)
        XCTAssertTrue(app.buttons["hud.steerRight"].exists)
    }

    /// The tutorial is a per-profile first-run moment, so a second race from the
    /// same profile goes straight to countdown and HUD.
    func testTutorialOnlyRunsOncePerProfile() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        app.buttons["garage.go"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
        app.buttons["tutorial.skip"].tap()
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))

        app.buttons["hud.pause"].tap()
        XCTAssertTrue(app.buttons["pause.home"].waitForExistence(timeout: 5))
        app.buttons["pause.home"].tap()

        app.buttons["garage.go"].tap()
        XCTAssertFalse(app.otherElements["tutorial.root"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
    }

    /// The pause menu's tutorial button replays the beats over the paused race.
    func testPauseCanReplayTutorial() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        app.buttons["garage.go"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
        app.buttons["tutorial.skip"].tap()
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))

        app.buttons["hud.pause"].tap()
        XCTAssertTrue(app.buttons["pause.tutorial"].waitForExistence(timeout: 5))
        app.buttons["pause.tutorial"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 5))
        app.buttons["tutorial.skip"].tap()

        XCTAssertTrue(app.buttons["pause.resume"].waitForExistence(timeout: 5))
    }

    /// Advanced driving is a settings choice that changes the race controls:
    /// the two steering buttons are replaced by the drag surface.
    func testAdvancedDrivingHidesSteerButtons() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()
        let advanced = app.switches["settings.advanced"]
        XCTAssertTrue(advanced.waitForExistence(timeout: 5))
        advanced.tap()
        app.buttons["settings.close"].tap()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        app.buttons["garage.go"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
        app.buttons["tutorial.skip"].tap()

        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["hud.steerLeft"].exists)
        XCTAssertFalse(app.buttons["hud.steerRight"].exists)
    }
}
