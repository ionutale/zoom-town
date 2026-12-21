import XCTest

/// The snappy controls contract: a steer press can start during the 3-2-1
/// countdown and carries into GO, and a boost tap spends exactly one charge.
@MainActor
final class SnappyControlsUITests: XCTestCase {
    private func launchRace(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-race-demo"] + extraArguments
        app.launch()
        return app
    }

    private func probeValue(_ app: XCUIApplication) -> String {
        let probe = app.descendants(matching: .any)
            .matching(identifier: "hud.debugProbe")
            .firstMatch
        XCTAssertTrue(probe.waitForExistence(timeout: 5))
        return probe.value as? String ?? ""
    }

    private func lateral(from probe: String) -> Double {
        guard let part = probe.split(separator: " ").first(where: { $0.hasPrefix("lateral=") }) else {
            return 0
        }
        return Double(part.dropFirst("lateral=".count)) ?? 0
    }

    private func firstNumber(in raw: String) -> Int? {
        raw.split(whereSeparator: { !$0.isNumber }).first.flatMap { Int($0) }
    }

    func testSteerHeldThroughCountdownTurnsTheCarAtGo() {
        let app = launchRace()
        let countdown = app.staticTexts["hud.countdown"]
        XCTAssertTrue(countdown.waitForExistence(timeout: 10), "countdown was not visible")
        let left = app.buttons["hud.steerLeft"]
        XCTAssertTrue(left.exists)

        // Hold the left steer button through the rest of the countdown and GO.
        left.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 4.5)

        let value = probeValue(app)
        XCTAssertLessThan(
            lateral(from: value), -2.0,
            "held steer did not move the car left: \(value)"
        )
    }

    func testBoostTapSpendsACharge() {
        // One seeded charge so the tap can be observed without steering the
        // car through a balloon first.
        let app = launchRace(extraArguments: ["-demo-boost", "1"])
        let countdown = app.staticTexts["hud.countdown"]
        XCTAssertTrue(countdown.waitForExistence(timeout: 10), "countdown was not visible")
        let boost = app.buttons["hud.boost"]
        XCTAssertTrue(boost.exists)
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: countdown)
        wait(for: [gone], timeout: 8)

        let charge = firstNumber(in: boost.value as? String ?? "") ?? 0
        XCTAssertGreaterThanOrEqual(charge, 1, "seeded boost charge was not shown")

        boost.tap()
        var after = charge
        for _ in 0..<40 where after >= charge {
            after = firstNumber(in: boost.value as? String ?? "") ?? charge
            if after >= charge { usleep(100_000) }
        }
        XCTAssertEqual(after, charge - 1, "a boost tap did not spend exactly one charge")
    }
}
