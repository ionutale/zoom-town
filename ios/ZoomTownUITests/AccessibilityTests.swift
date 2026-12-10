import XCTest

/// The accessibility contract from SPEC 5.4: every interactive control has a
/// spoken label, parent-facing and child-facing targets are at least 64 pt, the
/// reset control is reachable without a long press, and the language switch
/// changes the visible copy in place.
@MainActor
final class AccessibilityTests: XCTestCase {
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()
        return app
    }

    func testEveryControlHasAnAccessibilityLabel() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))

        assertLabels(
            app,
            ids: [
                "profile.star", "profile.flower", "profile.moon", "settings.open"
            ]
        )

        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        assertLabels(
            app,
            ids: [
                "garage.back", "garage.go", "unlock.fullGame",
                "garage.car.bear", "garage.track.sunnyTown", "settings.open"
            ]
        )

        app.buttons["settings.open"].tap()
        XCTAssertTrue(app.staticTexts["settings.title"].waitForExistence(timeout: 5))
        assertLabels(
            app,
            ids: [
                "settings.close", "settings.sound", "settings.music",
                "settings.effects", "settings.reducedMotion",
                "settings.advanced", "settings.fullGame", "settings.restore",
                "settings.gameCenter", "settings.lang.it", "settings.lang.en",
                "settings.icloud"
            ]
        )
        app.buttons["settings.close"].tap()

        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 5))
        app.buttons["garage.go"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
        assertLabels(app, ids: ["tutorial.next", "tutorial.skip"])
        app.buttons["tutorial.skip"].tap()

        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        assertLabels(
            app,
            ids: [
                "hud.pause", "hud.boost", "hud.steerLeft", "hud.steerRight",
                "hud.balloons", "hud.lap", "hud.speed", "hud.boostCharges"
            ]
        )
    }

    func testEveryFacingTargetIsAtLeast64Points() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        assertTarget(app.buttons["settings.open"])

        app.buttons["settings.open"].tap()
        XCTAssertTrue(app.staticTexts["settings.title"].waitForExistence(timeout: 5))
        // Measure the concrete controls, not their row containers: the custom
        // row buttons and the wrapped UIKit sliders are the real targets.
        for id in [
            "settings.close", "settings.sound", "settings.music",
            "settings.effects", "settings.reducedMotion", "settings.advanced",
            "settings.fullGame", "settings.restore", "settings.gameCenter",
            "settings.lang.it", "settings.lang.en"
        ] {
            assertTarget(app.descendants(matching: .any).matching(identifier: id).firstMatch, id: id)
        }
        app.buttons["settings.close"].tap()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 5))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 5))
        assertTarget(app.buttons["unlock.fullGame"], id: "unlock.fullGame")
        app.buttons["garage.go"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
        assertTarget(app.buttons["tutorial.next"], id: "tutorial.next")
        assertTarget(app.buttons["tutorial.skip"], id: "tutorial.skip")
    }

    /// The whole settings row is the control, so a tap away from the visual
    /// switch changes the setting. This is the 64 pt activation region, not
    /// just a larger frame around a native switch.
    func testTappingASettingsRowTogglesTheSetting() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()

        let sound = app.buttons["settings.sound"]
        XCTAssertTrue(sound.waitForExistence(timeout: 5))
        let before = sound.value as? String
        XCTAssertEqual(before, "Attivo")
        sound.tap()
        XCTAssertEqual(sound.value as? String, "Disattivo")
    }

    /// The boost charge meter is a label plus a separate value; its label must
    /// never leak the `%d` placeholder used by a formatted count elsewhere.
    func testBoostChargeLabelHasNoRawPlaceholder() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        app.buttons["garage.go"].tap()
        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
        app.buttons["tutorial.skip"].tap()

        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        let meter = app.descendants(matching: .any)
            .matching(identifier: "hud.boostCharges")
            .firstMatch
        XCTAssertTrue(meter.waitForExistence(timeout: 5))
        XCTAssertFalse(meter.label.isEmpty)
        XCTAssertFalse(meter.label.contains("%"), "Raw placeholder in \(meter.label)")
    }

    /// The language switch is live: the title and every row label change
    /// without a relaunch, and the selected state is spoken in that language.
    func testLanguageSwitchUpdatesCopyWithoutRelaunch() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()

        let title = app.staticTexts["settings.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Impostazioni")
        XCTAssertEqual(app.buttons["settings.sound"].label, "Suono")
        XCTAssertEqual(app.buttons["settings.lang.it"].value as? String, "Selezionato")

        app.buttons["settings.lang.en"].tap()
        XCTAssertEqual(title.label, "Settings")
        XCTAssertEqual(app.buttons["settings.sound"].label, "Sound")
        XCTAssertEqual(app.buttons["settings.lang.en"].value as? String, "Selected")

        app.buttons["settings.lang.it"].tap()
        XCTAssertEqual(title.label, "Impostazioni")
        XCTAssertEqual(app.buttons["settings.sound"].label, "Suono")
    }

    /// Reset is a real button with a spoken label, a spoken hold hint and a
    /// 64 pt target. VoiceOver also gets an explicit "reset now" action.
    func testResetControlIsAccessible() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.back"].waitForExistence(timeout: 10))
        app.buttons["garage.back"].tap()

        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 10))
        app.buttons["settings.open"].tap()

        let reset = app.buttons["settings.reset.0"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        XCTAssertFalse(reset.label.isEmpty)
        XCTAssertFalse((reset.value as? String ?? "").isEmpty)
        assertTarget(reset, id: "settings.reset.0")
    }

    private func assertLabels(_ app: XCUIApplication, ids: [String]) {
        for id in ids {
            let control = app.descendants(matching: .any)
                .matching(identifier: id)
                .firstMatch
            XCTAssertTrue(
                control.waitForExistence(timeout: 5),
                "\(id) is missing"
            )
            XCTAssertFalse(control.label.isEmpty, "\(id) has no accessibility label")
        }
    }

    private func assertTarget(
        _ element: XCUIElement,
        id: String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let name = id ?? element.identifier
        XCTAssertTrue(
            element.waitForExistence(timeout: 5),
            "\(name) is missing",
            file: file,
            line: line
        )
        XCTAssertGreaterThanOrEqual(
            element.frame.width,
            63.5,
            "\(name) is narrower than 64 pt",
            file: file,
            line: line
        )
        XCTAssertGreaterThanOrEqual(
            element.frame.height,
            63.5,
            "\(name) is shorter than 64 pt",
            file: file,
            line: line
        )
    }
}
