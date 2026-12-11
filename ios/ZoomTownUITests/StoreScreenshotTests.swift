import XCTest

/// The Full unlock and the deterministic screenshot surface. Purchases and
/// restore need the scheme's StoreKit configuration, which XcodeGen wires to
/// the Run action only; the headless UI harness loads no product and sees no
/// price. These tests therefore exercise the DEBUG-only full-entitlement demo
/// path and prove the paid selection persists across a relaunch. The real
/// StoreKit purchase/restore/refund pass stays the documented manual step in
/// `scripts/capture-screenshots.sh` and `AppStore/screenshots/README.md`.
@MainActor
final class StoreScreenshotTests: XCTestCase {
    private func launch(arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    private func scrollLeft(_ app: XCUIApplication, identifier: String) {
        let scroll = app.scrollViews[identifier]
        if scroll.waitForExistence(timeout: 5) {
            scroll.swipeLeft()
        } else {
            app.otherElements[identifier].swipeLeft()
        }
    }

    /// A full entitlement opens every circuit and driver without the garage
    /// unlock card, and the Snow Town / polar bear selection survives a cold
    /// launch from the persisted save.
    func testUnlockRestoresAndPersistsAcrossRelaunch() {
        var app = launch(arguments: ["-reset-save", "-unlock-demo"])
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["unlock.fullGame"].exists)

        scrollLeft(app, identifier: "garage.cars")
        let polarBear = app.buttons["garage.car.polarBear"]
        XCTAssertTrue(polarBear.waitForExistence(timeout: 5))
        polarBear.tap()
        XCTAssertEqual(polarBear.value as? String, "Selezionato")

        scrollLeft(app, identifier: "garage.tracks")
        let snowTown = app.buttons["garage.track.snowTown"]
        XCTAssertTrue(snowTown.waitForExistence(timeout: 5))
        snowTown.tap()
        XCTAssertEqual(snowTown.value as? String, "Selezionato")

        app.terminate()

        // A fresh launch from the same save keeps the paid selection.
        app = launch(arguments: ["-unlock-demo"])
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["unlock.fullGame"].exists)
        XCTAssertEqual(
            app.buttons["garage.car.polarBear"].value as? String,
            "Selezionato"
        )
        XCTAssertEqual(
            app.buttons["garage.track.snowTown"].value as? String,
            "Selezionato"
        )
    }

    /// The screenshot script's garage surface: Snow Town and the polar bear
    /// selected in the full tier.
    func testGarageScreenshotDemoShowsSnowTownAndPolarBear() {
        let app = launch(arguments: ["-reset-save", "-unlock-demo", "-demo-garage"])
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        XCTAssertEqual(
            app.buttons["garage.track.snowTown"].value as? String,
            "Selezionato"
        )
        XCTAssertEqual(
            app.buttons["garage.car.polarBear"].value as? String,
            "Selezionato"
        )
        XCTAssertFalse(app.buttons["unlock.fullGame"].exists)
    }

    /// The screenshot script's race surface reaches a real Snow Town session
    /// with the full HUD.
    func testRaceScreenshotDemoShowsHUD() {
        let app = launch(arguments: ["-reset-save", "-unlock-demo", "-demo-race"])
        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["hud.pause"].exists)
        XCTAssertTrue(app.buttons["hud.steerLeft"].exists)
        XCTAssertTrue(app.buttons["hud.steerRight"].exists)
    }

    /// The screenshot script's results surface is a genuine three-star result
    /// produced by the race's own finish path.
    func testResultsScreenshotDemoShowsThreeStars() {
        let app = launch(arguments: ["-reset-save", "-unlock-demo", "-demo-results"])
        XCTAssertTrue(app.otherElements["results.root"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["results.again"].exists)
        XCTAssertTrue(app.buttons["results.home"].exists)
        XCTAssertTrue(app.staticTexts["15"].exists)
        XCTAssertFalse(app.otherElements["trophy.root"].exists)
    }

    /// The trophy surface is the real one-time trophy over the finish card.
    func testTrophyScreenshotDemoShowsTrophy() {
        let app = launch(arguments: ["-reset-save", "-unlock-demo", "-demo-trophy"])
        XCTAssertTrue(app.otherElements["trophy.root"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["trophy.close"].exists)
        XCTAssertTrue(app.otherElements["results.root"].exists)
    }

    /// The screenshot script's profile picker has three populated children.
    func testProfilesScreenshotDemoShowsThreeProfiles() {
        let app = launch(arguments: ["-reset-save", "-unlock-demo", "-demo-profiles"])
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["profile.star"].value as? String, "3 stelle su 3")
        XCTAssertEqual(app.buttons["profile.flower"].value as? String, "2 stelle su 3")
        XCTAssertEqual(app.buttons["profile.moon"].value as? String, "1 stelle su 3")
    }
}
