import XCTest

@MainActor
final class LaunchTests: XCTestCase {
    func testAppLaunchesInPortraitAndShowsTitle() {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["ZoomTown.Title"].waitForExistence(timeout: 5))

        XCTAssertEqual(XCUIDevice.shared.orientation, .portrait)
        let frame = app.windows.firstMatch.frame
        XCTAssertGreaterThan(frame.height, frame.width, "The launch window is landscape")
    }

    /// SPEC 10: rotate to landscape and the app still presents its portrait
    /// layout. The device reports landscape; the app window must not.
    func testRotatingToLandscapeKeepsThePortraitLayout() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["ZoomTown.Title"].waitForExistence(timeout: 5))

        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }

        let deviceRotated = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in
                XCUIDevice.shared.orientation == .landscapeLeft
            },
            object: nil
        )
        wait(for: [deviceRotated], timeout: 5)

        let frame = app.windows.firstMatch.frame
        XCTAssertGreaterThan(frame.height, frame.width, "The app rotated to landscape")
        XCTAssertTrue(app.staticTexts["ZoomTown.Title"].exists)

        XCUIDevice.shared.orientation = .portrait
    }
}
