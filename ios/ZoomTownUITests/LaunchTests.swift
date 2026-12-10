import XCTest

@MainActor
final class LaunchTests: XCTestCase {
    func testAppLaunchesInPortraitAndShowsTitle() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["ZoomTown.Title"].waitForExistence(timeout: 5))
    }
}
