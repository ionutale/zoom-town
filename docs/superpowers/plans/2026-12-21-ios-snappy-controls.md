# Zoom Town iOS Snappy Controls Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the assisted steer buttons on the Zoom Town iOS app respond immediately and sharply: snappier steering and launch, near-instant camera yaw, boost on touch-down, and a steer press held through the countdown carrying into GO.

**Architecture:** Pure tuning changes in `CarTuning` and `CameraRig`, plus SwiftUI wiring in `ControlPad`/`RaceView`. Boost becomes a private `BoostButton` view in `ControlPad.swift` that fires on `DragGesture(minimumDistance: 0)` touch-down while staying an accessible button. A DEBUG-only accessibility probe (`hud.debugProbe`) exposes steer/lateral to XCUITest.

**Tech Stack:** Swift 6, SwiftUI, RealityKit, Swift Testing (`ZoomTownTests`), XCTest UI (`ZoomTownUITests`), XcodeGen, xcodebuild.

**Spec:** `docs/superpowers/specs/2026-12-21-ios-snappy-controls-design.md`

## Global Constraints

- iOS app only: do not modify `src/`, `static/`, `docs/SPEC.md`, `GLOSSARY.md`, or the web deploy.
- Portrait iPhone only; touch targets at least 64 pt; all UI copy stays in the String Catalog; no new user-facing copy.
- Swift 6 language mode; no force unwraps outside tests.
- `hud.debugProbe` is wrapped in `#if DEBUG` and must not exist in Release.
- Run `xcodegen generate` in `ios/` after adding or removing files.
- Use `pnpm` only for the web repo; the iOS project uses `xcodebuild`.
- The working tree already has three uncommitted investigation changes that Task 3 and Task 4 remove: `ios/ZoomTownUITests/SteerLatencyProbeTests.swift` and the DEBUG NSLog blocks in `ControlPad.swift` and `RaceView.swift`.

## Review Focus

- A steer press started during the 3-2-1 countdown and still held at GO: the car must turn on the first racing frame with no re-press. Tests: `SnappyControlsUITests.testSteerHeldThroughCountdownTurnsTheCarAtGo`, `RaceSessionTests.heldSteerDuringCountdownAppliesOnTheFirstRacingFrame`.
- A held steer when pause, finish or exit disables the pad: steering must clear. Existing test `HUDLayoutTests.releasingSteeringClearsAHeldDirection`; `ControlPad.onChange(of: steerEnabled)` keeps calling it.
- Boost tapped with zero charges (any tap during the countdown): no charge spent and no phantom boost later. Tests: `CarPhysicsTests.boostWithNoChargesDoesNothing`; boost stays disabled during the countdown.
- A held or jittery boost press: one request per press, consumed by exactly one frame. Test: `HUDLayoutTests.boostRequestIsConsumedOnce`.
- The higher turn rate near guardrails and in Advanced driving: the car still clamps to `maxLateral` and the 6 px Advanced dead zone is unchanged. Existing tests `CarPhysicsTests.railClampKeepsCarCentreInsideMaxLateral` and `CarPhysicsTests.advancedHasNoAutopilotAndHonoursDeadZone` must pass unchanged.

---

### Task 1: Snappier steering rate and launch

**Files:**

- Modify: `ios/ZoomTown/Game/CarPhysics.swift:9-29`
- Modify: `ios/ZoomTownTests/CarPhysicsTests.swift` (the `portedTuningMatchesTheWebValues` test and three new tests)
- Modify: `ios/SPEC.md:433`

**Interfaces:**

- Consumes: existing `CarTuning.steeringRate(speed:) -> Float`, `CarPhysics.step(delta:input:track:)`, `CarInput(steer:boost:advancedDrag:)`, `CarState.heading/speed`.
- Produces: `CarTuning.steerLow == 3.1`, `CarTuning.steerHigh == 2.8`, `CarTuning.acceleration == 8`; everything else in `CarTuning` unchanged.

- [ ] **Step 1: Write the failing tests in `ios/ZoomTownTests/CarPhysicsTests.swift`**

Rename `portedTuningMatchesTheWebValues` to `tuningMatchesTheAgreedValues` and change only these three assertions inside it:

```swift
#expect(abs(CarTuning.acceleration - 8) < 0.0001)
#expect(abs(CarTuning.steeringRate(speed: 0) - 3.1) < 0.0001)
#expect(abs(CarTuning.steeringRate(speed: CarTuning.cruise) - 2.8) < 0.0001)
```

Keep the rest of that test's web-parity assertions (cruise, boost, rail factors, advanced speeds, brake multipliers) unchanged. Add these tests to the suite:

```swift
@Test func launchReachesCruiseWithinOneAndAHalfSeconds() {
    var car = straightCar()
    let track = straightTrack
    for _ in 0..<90 { _ = car.step(delta: step, input: .neutral, track: track) }
    #expect(abs(car.state.speed - CarTuning.cruise) < 0.001)
}

@Test func fullLockAtCruiseTurnsFortyDegreesInAQuarterSecond() {
    var car = straightCar()
    let track = straightTrack
    _ = car.step(delta: step, input: .neutral, track: track)
    car.state.speed = CarTuning.cruise
    let startHeading = car.state.heading
    for _ in 0..<15 { _ = car.step(delta: step, input: CarInput(steer: -1), track: track) }
    // 2.8 rad/s for 0.25 s is 0.70 rad; allow for the small tangent pull.
    #expect(car.state.heading - startHeading > 0.65)
    #expect(car.state.heading - startHeading < 0.72)
}

@Test func boostWithNoChargesDoesNothing() {
    var car = straightCar()
    let track = straightTrack
    _ = car.step(delta: step, input: .neutral, track: track)
    let result = car.step(delta: step, input: CarInput(boost: true), track: track)
    #expect(result.state.boostCharges == 0)
    #expect(result.state.boostRemaining == 0)
    #expect(result.state.speed <= CarTuning.cruise)
}
```

`boostWithNoChargesDoesNothing` is a guard for Task 3 and may already pass.

- [ ] **Step 2: Run the tests and verify they fail**

Run from `ios/`:

```sh
xcodegen generate
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5' \
  -only-testing:ZoomTownTests/CarPhysicsTests
```

Expected: `launchReachesCruiseWithinOneAndAHalfSeconds`, `fullLockAtCruiseTurnsFortyDegreesInAQuarterSecond` and the three changed assertions in `tuningMatchesTheAgreedValues` FAIL; `boostWithNoChargesDoesNothing` passes.

- [ ] **Step 3: Implement the tuning in `ios/ZoomTown/Game/CarPhysics.swift`**

Change the `CarTuning` doc comment to note that `acceleration` and the steering rates are deliberately snappier than the web, then set:

```swift
/// Snappier launch than the web's 6: 0 to cruise in about 1.4 s.
static let acceleration: Float = 8
```

```swift
/// Steering eases from 3.1 rad/s when slow to 2.8 rad/s at cruise
/// (a 4.1 m turning radius at cruise).
static let steerLow: Float = 3.1
static let steerHigh: Float = 2.8
```

Do not change any other `CarTuning` value.

- [ ] **Step 4: Run the tests and verify they pass**

Run the Step 2 command again. Expected: all `CarPhysicsTests` PASS.

- [ ] **Step 5: Update `ios/SPEC.md:433`**

Replace "Car: acceleration reaches cruise in about two seconds; steering rate eases with speed;" with "Car: acceleration reaches cruise in about one and a half seconds; steering rate eases with speed (3.1 rad/s to 2.8 rad/s);". Keep the rest of the line.

- [ ] **Step 6: Commit**

```sh
git add ios/ZoomTown/Game/CarPhysics.swift ios/ZoomTownTests/CarPhysicsTests.swift ios/SPEC.md
git commit -m "feat(ios): sharpen assisted steering and launch response"
```

---

### Task 2: Snap the chase camera yaw to steering

**Files:**

- Modify: `ios/ZoomTown/Game/CameraRig.swift:24-30`
- Modify: `ios/ZoomTown/UI/RaceView.swift:620`
- Modify: `ios/ZoomTownTests/CameraRigTests.swift` (the `yawEaseUsesTheWebTimeConstant` test)
- Modify: `ios/SPEC.md:222`

**Interfaces:**

- Consumes: `CameraRig.yawEaseAlpha(delta:)` and `CameraRig.yawEaseSeconds`.
- Produces: `CameraRig.yawEaseSeconds == 0.05`.

- [ ] **Step 1: Update the failing test in `ios/ZoomTownTests/CameraRigTests.swift`**

Replace `yawEaseUsesTheWebTimeConstant` with:

```swift
@Test func yawEaseUsesTheSnappyTimeConstant() {
    // 1 - exp(-1) at the 0.05 s time constant, and no jump on a zero step.
    let alpha = CameraRig.yawEaseAlpha(delta: 0.05)
    #expect(abs(Double(alpha) - (1 - exp(-1))) < 0.0001)
    #expect(CameraRig.yawEaseAlpha(delta: 0) == 0)
}
```

- [ ] **Step 2: Run the test and verify it fails**

Run from `ios/`:

```sh
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5' \
  -only-testing:ZoomTownTests/CameraRigTests
```

Expected: `yawEaseUsesTheSnappyTimeConstant` FAILS (alpha at 0.05 s is `1 - exp(-0.05 / 0.18)` ≈ 0.242, not 0.632).

- [ ] **Step 3: Implement the time constant**

In `ios/ZoomTown/Game/CameraRig.swift` set `static let yawEaseSeconds: Float = 0.05` and update the comment above it and the struct doc line about the 0.18 s web constant to describe the quick 0.05 s ease. In `ios/ZoomTown/UI/RaceView.swift:620` change the comment to `// The chase yaw eases with a 0.05 s time constant.`

- [ ] **Step 4: Run the test and verify it passes**

Run the Step 2 command again. Expected: all `CameraRigTests` PASS.

- [ ] **Step 5: Update `ios/SPEC.md:222`**

Replace "Camera yaw eases with the web's 0.18 s time constant." with "Camera yaw eases with a 0.05 s time constant so steering responds immediately."

- [ ] **Step 6: Commit**

```sh
git add ios/ZoomTown/Game/CameraRig.swift ios/ZoomTown/UI/RaceView.swift ios/ZoomTownTests/CameraRigTests.swift ios/SPEC.md
git commit -m "feat(ios): snap the chase camera yaw to steering"
```

---

### Task 3: Countdown steering carry-over and touch-down boost

**Files:**

- Modify: `ios/ZoomTown/UI/HUD/ControlPad.swift`
- Modify: `ios/ZoomTown/UI/RaceView.swift` (ControlPad call site at ~101-108, DEBUG probe in the `ZStack`, remove the investigation NSLog blocks)
- Create: `ios/ZoomTownUITests/SnappyControlsUITests.swift`
- Modify: `ios/ZoomTownTests/RaceSessionTests.swift`
- Modify: `ios/ZoomTownTests/HUDLayoutTests.swift`
- Modify: `ios/SPEC.md:159-161` (section 5.2 controls)

**Interfaces:**

- Consumes: `RaceControls` (`steer: Double`, `advancedDrag: Double`, `requestBoost()`, `consumeBoost() -> Bool`, `releaseSteering()`), `RacePhase` (`.countdown`, `.racing`, `.paused`, `.finished`), `CarInput(steer:boost:advancedDrag:)`.
- Produces:
  - `ControlPad(controls: RaceControls, charges: Int, steerEnabled: Bool, boostEnabled: Bool, advanced: Bool = false, lang: Lang = .it)` — replaces the single `enabled` parameter.
  - `hud.debugProbe` accessibility element (DEBUG only) with value `steer=<Double> lateral=<Float>`.
  - `BoostButton` private view in `ControlPad.swift`; `hud.boost` stays an accessible button with the existing identifier, label and value format.

- [ ] **Step 1: Remove the temporary NSLog instrumentation from `ControlPad.swift` and `RaceView.swift`**

Delete the `#if DEBUG NSLog(...) #endif` block in `HoldSteerButton.press(_:)`, the `NSLog("[ZT-INPUT] advancedDrag change ...")` block in `AdvancedDragSurface.onChanged`, the `lastLoggedSteer` property in `RaceSceneDriver` and the `[ZT-TICK]` log block at the top of `tick(delta:)`. Keep `SteerLatencyProbeTests.swift` until Task 4.

- [ ] **Step 2: Add the DEBUG probe and the failing UI test**

In `ios/ZoomTown/UI/RaceView.swift`, inside the `ZStack` after `ControlPad(...)`, add:

```swift
#if DEBUG
Color.clear
    .frame(width: 1, height: 1)
    .allowsHitTesting(false)
    .accessibilityElement()
    .accessibilityIdentifier("hud.debugProbe")
    .accessibilityValue(
        "steer=\(controls.steer) lateral=\(session.carState.lateral)"
    )
#endif
```

Create `ios/ZoomTownUITests/SnappyControlsUITests.swift`:

```swift
import XCTest

/// The snappy controls contract: a steer press can start during the 3-2-1
/// countdown and carries into GO, and a boost tap spends exactly one charge.
@MainActor
final class SnappyControlsUITests: XCTestCase {
    private func launchRace() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-race-demo"]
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

        // Hold the steer button through the rest of the countdown and GO.
        left.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 4.5)

        let value = probeValue(app)
        XCTAssertGreaterThan(
            abs(lateral(from: value)), 2.0,
            "held steer did not move the car: \(value)"
        )
    }

    func testBoostTapSpendsACharge() {
        let app = launchRace()
        let boost = app.buttons["hud.boost"]
        XCTAssertTrue(boost.waitForExistence(timeout: 10))
        let countdown = app.staticTexts["hud.countdown"]
        XCTAssertTrue(countdown.waitForExistence(timeout: 5))
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: countdown)
        wait(for: [gone], timeout: 8)

        // The car drives straight through the first balloon, earning one charge.
        var charge = 0
        for _ in 0..<80 where charge < 1 {
            charge = firstNumber(in: boost.value as? String ?? "") ?? 0
            if charge < 1 { usleep(100_000) }
        }
        XCTAssertGreaterThanOrEqual(charge, 1, "first balloon did not grant a boost charge")

        boost.tap()
        var after = charge
        for _ in 0..<40 where after >= charge {
            after = firstNumber(in: boost.value as? String ?? "") ?? charge
            if after >= charge { usleep(100_000) }
        }
        XCTAssertEqual(after, charge - 1, "a boost tap did not spend exactly one charge")
    }
}
```

- [ ] **Step 3: Run the new UI tests and verify the countdown-hold test fails**

Run from `ios/`:

```sh
xcodegen generate
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5' \
  -only-testing:ZoomTownUITests/SnappyControlsUITests
```

Expected: `testSteerHeldThroughCountdownTurnsTheCarAtGo` FAILS with `held steer did not move the car`; `testBoostTapSpendsACharge` PASSES (the boost button still works as before).

- [ ] **Step 4: Implement the `ControlPad` changes**

In `ios/ZoomTown/UI/HUD/ControlPad.swift`:

- Replace `let enabled: Bool` with `let steerEnabled: Bool` and `let boostEnabled: Bool` (defaults `true` are not needed; `RaceView` passes both).
- Pass `enabled: steerEnabled` to `steerButton(...)`/`HoldSteerButton`.
- Change the release hook to `.onChange(of: steerEnabled) { _, isEnabled in if !isEnabled { controls.releaseSteering() } }`.
- Replace `boostButton` with `BoostButton(controls: controls, charges: charges, enabled: boostEnabled, lang: lang)`.
- Add the private `BoostButton` view with the same 66 pt gold/cream circle, bolt `Image(systemName: "bolt.fill")`, outer `.frame(width: 76, height: 76)`, `.contentShape(Circle())`, `.opacity(enabled ? 1 : 0.6)`, and:
  - `@State private var held = false`
  - `.gesture(DragGesture(minimumDistance: 0).onChanged { _ in guard enabled, !held else { return }; held = true; fire() }.onEnded { _ in held = false })`
  - `.onChange(of: enabled) { _, isEnabled in if !isEnabled { held = false } }`
  - `.accessibilityElement()`, `.accessibilityAddTraits(.isButton)`, `.accessibilityIdentifier("hud.boost")`, `.accessibilityLabel(L10n.key(.a11yBoost, lang: lang))`, `.accessibilityValue(L10n.format(.a11yCountValue, lang: lang, charges, maxCharges))` and `.accessibilityAction { guard enabled else { return }; fire() }`.
  - `fire()` calls `Haptics.medium()` then `controls.requestBoost()`.
- Update `ControlPad`'s doc comment to say the steer buttons are live during the countdown while boost is live only while racing.

- [ ] **Step 5: Update `ios/ZoomTown/UI/RaceView.swift`**

At the `ControlPad(...)` call site pass:

```swift
steerEnabled: phase == .racing || phase == .countdown,
boostEnabled: phase == .racing,
```

Keep `advanced: advanced` and `lang: lang`. Leave the advanced drag surface's `enabled: phase == .racing` unchanged.

- [ ] **Step 6: Add the unit tests**

In `ios/ZoomTownTests/RaceSessionTests.swift` add:

```swift
@Test func heldSteerDuringCountdownAppliesOnTheFirstRacingFrame() {
    let session = RaceSession()
    let track = testTrack
    session.start(track: track, car: .bear)
    let startHeading = session.carState.heading
    session.input = CarInput(steer: -1)
    for _ in 0..<60 { session.step(delta: step) }
    #expect(session.phase == .racing)
    #expect(abs(session.carState.heading - startHeading) < 0.0001)
    #expect(session.carState.speed == 0)

    session.step(delta: step)
    #expect(session.carState.heading > startHeading + 0.1)
    #expect(session.carState.speed > 0)
}
```

In `ios/ZoomTownTests/HUDLayoutTests.swift` add:

```swift
@Test @MainActor func boostRequestIsConsumedOnce() {
    let controls = RaceControls()
    #expect(!controls.consumeBoost())
    controls.requestBoost()
    #expect(controls.consumeBoost())
    #expect(!controls.consumeBoost())
}
```

- [ ] **Step 7: Run the new UI tests and unit tests**

Run from `ios/`:

```sh
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5' \
  -only-testing:ZoomTownUITests/SnappyControlsUITests \
  -only-testing:ZoomTownUITests/FlowTests \
  -only-testing:ZoomTownUITests/AccessibilityTests \
  -only-testing:ZoomTownTests/RaceSessionTests \
  -only-testing:ZoomTownTests/HUDLayoutTests
```

Expected: all PASS. `SnappyControlsUITests.testSteerHeldThroughCountdownTurnsTheCarAtGo` and `testBoostTapSpendsACharge` both pass, and `hud.boost` is still found as a button by `FlowTests` and `AccessibilityTests`.

- [ ] **Step 8: Update `ios/SPEC.md` section 5.2**

After the steer/boost layout line add: "The steer buttons accept a press during the countdown and carry it into GO; boost fires on touch-down and is enabled only while racing."

- [ ] **Step 9: Commit**

```sh
git add ios/ZoomTown/UI/HUD/ControlPad.swift ios/ZoomTown/UI/RaceView.swift \
  ios/ZoomTownUITests/SnappyControlsUITests.swift ios/ZoomTownTests/RaceSessionTests.swift \
  ios/ZoomTownTests/HUDLayoutTests.swift ios/SPEC.md
git commit -m "feat(ios): carry countdown steering into GO and fire boost on press"
```

---

### Task 4: Cleanup, docs and full verification

**Files:**

- Delete: `ios/ZoomTownUITests/SteerLatencyProbeTests.swift`
- Add: `docs/superpowers/specs/2026-12-21-ios-snappy-controls-design.md`, `docs/superpowers/plans/2026-12-21-ios-snappy-controls.md`

**Interfaces:**

- Consumes: everything from Tasks 1–3.
- Produces: a clean `ios/` project with no investigation leftovers.

- [ ] **Step 1: Remove the temporary probe test**

```sh
rm ios/ZoomTownUITests/SteerLatencyProbeTests.swift
cd ios && xcodegen generate
```

Confirm `rg -n 'ZT-INPUT|ZT-TICK|SteerLatencyProbe' ios docs` prints nothing.

- [ ] **Step 2: Run the documented checks from `ios/AGENTS.md`**

```sh
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5'
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'
xcodebuild -project ZoomTown.xcodeproj -scheme ZoomTown \
  -configuration Release -destination 'generic/platform=iOS Simulator' build
./scripts/archive.sh --dry-run
./scripts/validate-metadata.py
```

Expected: both test runs pass (the StoreKit-live tests may skip on the 26.5 runtime as documented in `AppStore/sandbox-evidence.md`; that skip is recorded as a skip, not a failure), the Release build succeeds, the dry run prints `DRY RUN` / resolved commands and `validate-metadata.py` ends with `OK: metadata, store manifest, ids, icon and screenshots pass`.

- [ ] **Step 3: Verify the Release build has no debug probe**

Confirm the `#if DEBUG` block in `RaceView.swift` wraps `hud.debugProbe`, and `SteerLatencyProbeTests.swift` is gone from the generated project.

- [ ] **Step 4: Commit the docs and cleanup**

```sh
git add -A ios docs/superpowers
git commit -m "docs(ios): record snappy controls design and remove investigation probes"
```

- [ ] **Step 5: Hand off**

Report the changed tuning values, the test results on both simulators, and that the fix is not yet in the submitted App Store build `1.0.0 (2)`; a new build (`1.0.0 (3)`) would need to be archived, uploaded and submitted after App Review finishes with the current submission.
