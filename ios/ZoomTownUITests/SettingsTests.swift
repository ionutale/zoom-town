import XCTest

@MainActor
final class SettingsTests: XCTestCase {
    /// Language and volume choices survive a relaunch, not just a screen change.
    func testSettingsPersistLanguageAndVolumes() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()
        XCTAssertTrue(app.staticTexts["settings.title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["settings.lang.it"].value as? String, "Selezionato")

        app.buttons["settings.lang.en"].tap()
        let music = app.sliders["settings.music"]
        XCTAssertTrue(music.waitForExistence(timeout: 5))
        music.adjust(toNormalizedSliderPosition: 0.5)
        XCTAssertNotEqual(music.value as? String, "100%")
        app.buttons["settings.close"].tap()

        app.terminate()
        app.launchArguments = []
        app.launch()

        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()
        XCTAssertTrue(app.staticTexts["settings.title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["settings.lang.en"].value as? String, "Selected")
        XCTAssertNotEqual(app.sliders["settings.music"].value as? String, "100%")
    }

    /// Settings always offers Game Center, signed in or not. The row is the
    /// only entry point: Apple's standard dashboard handles the rest.
    func testSettingsShowsTheGameCenterRow() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()

        let row = app.buttons["settings.gameCenter"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertFalse((row.value as? String ?? "").isEmpty)
    }

    /// Reset needs a deliberate three-second hold. A shorter press is ignored;
    /// the completed hold clears only that profile and it stays cleared.
    func testResetNeedsThreeSecondHold() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["profile.star"].value as? String, "Nuovo profilo")
        app.buttons["profile.star"].tap()

        XCTAssertTrue(app.buttons["garage.back"].waitForExistence(timeout: 10))
        app.buttons["garage.back"].tap()

        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()
        let reset = app.buttons["settings.reset.0"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))

        reset.press(forDuration: 1.0)
        XCTAssertTrue(app.buttons["settings.reset.0"].exists)

        reset.press(forDuration: 3.5)
        XCTAssertFalse(app.buttons["settings.reset.0"].waitForExistence(timeout: 3))

        app.buttons["settings.close"].tap()
        XCTAssertEqual(app.buttons["profile.star"].value as? String, "Nuovo profilo")

        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["profile.star"].value as? String, "Nuovo profilo")
    }
}
