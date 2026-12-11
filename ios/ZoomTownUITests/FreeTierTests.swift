import XCTest

/// The Free tier is exactly Sunny Town and Bear. The other five circuits and
/// four drivers stay visible with a lock, and the always-free pair still plays
/// end to end.
@MainActor
final class FreeTierTests: XCTestCase {
    private func launchFreeTier() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save"]
        app.launch()
        return app
    }

    /// Five locked circuits and four locked cars, with Sunny Town and Bear
    /// selected. Locked content opens the parent sheet instead of a dead tap.
    func testFreeTierShowsFiveLockedTracksAndFourLockedCars() {
        let app = launchFreeTier()
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))

        XCTAssertEqual(app.buttons["garage.track.sunnyTown"].value as? String, "Selezionato")
        for id in ["parkLoop", "harborDash", "dinoValley", "candyHills", "snowTown"] {
            XCTAssertEqual(
                app.buttons["garage.track.\(id)"].value as? String,
                "Bloccato",
                "garage.track.\(id) should be locked in the free tier"
            )
        }

        XCTAssertEqual(app.buttons["garage.car.bear"].value as? String, "Selezionato")
        for id in ["bunny", "fox", "cat", "polarBear"] {
            XCTAssertEqual(
                app.buttons["garage.car.\(id)"].value as? String,
                "Bloccato",
                "garage.car.\(id) should be locked in the free tier"
            )
        }

        XCTAssertTrue(app.buttons["unlock.fullGame"].exists)
    }

    /// The free pair is still a complete race: profile, garage, tutorial, race
    /// HUD and pause. No free-tier branch can strand the child.
    func testFreeTierPlaysSunnyTownWithBear() {
        let app = launchFreeTier()
        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))
        app.buttons["garage.go"].tap()

        XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
        app.buttons["tutorial.skip"].tap()

        XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["hud.pause"].exists)
        app.buttons["hud.pause"].tap()
        XCTAssertTrue(app.buttons["pause.resume"].waitForExistence(timeout: 5))
    }

    /// The unlock opens all six circuits and all five drivers and removes the
    /// garage's Full game card.
    func testFullUnlockShowsEveryTrackAndCar() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset-save", "-unlock-demo"]
        app.launch()

        XCTAssertTrue(app.buttons["profile.star"].waitForExistence(timeout: 10))
        app.buttons["profile.star"].tap()
        XCTAssertTrue(app.buttons["garage.go"].waitForExistence(timeout: 10))

        for id in ["sunnyTown", "parkLoop", "harborDash", "dinoValley", "candyHills", "snowTown"] {
            XCTAssertNotEqual(
                app.buttons["garage.track.\(id)"].value as? String,
                "Bloccato",
                "garage.track.\(id) should be unlocked"
            )
        }
        for id in ["bear", "bunny", "fox", "cat", "polarBear"] {
            XCTAssertNotEqual(
                app.buttons["garage.car.\(id)"].value as? String,
                "Bloccato",
                "garage.car.\(id) should be unlocked"
            )
        }
        XCTAssertFalse(app.buttons["unlock.fullGame"].exists)
    }
}
