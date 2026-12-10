import XCTest

@MainActor
final class RaceFlowTests: XCTestCase {
    /// The DEBUG `-race-demo` route starts Sunny Town with Bear so the race HUD
    /// can be tested before the profile, garage and tutorial screens exist.
    func testRaceDemoShowsHUD() {
        let app = XCUIApplication()
        app.launchArguments = ["-race-demo"]
        app.launch()
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["hud.pause"].exists)
        XCTAssertTrue(app.buttons["hud.steerLeft"].exists)
        XCTAssertTrue(app.buttons["hud.steerRight"].exists)
    }
}
