# Zoom Town iOS 1.0 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a native SwiftUI + RealityKit iPhone edition of Zoom Town with a free Sunny Town/Bear tier, a $2.99 non-consumable Full unlock, optional Game Center and iCloud, and no backend.

**Architecture:** SwiftUI owns every screen and overlay; one RealityView owns the 3D race scene. Game rules and procedural track meshes are ported from the web TypeScript into Swift modules, with the web `docs/SPEC.md` as the rule source. StoreKit, Game Center and iCloud sit behind protocols so the game is fully testable offline.

**Tech Stack:** Swift 6.4 / Xcode 27.2, SwiftUI, RealityKit, AVFoundation, GameKit, StoreKit 2, XcodeGen 2.46, XCTest/XCUITest. No third-party dependencies.

**Spec:** `ios/SPEC.md` (repo root: `/Users/ionutale/developer-playground/kids-racing`).

## Global Constraints

- iOS 18.0 deployment; iPhone only (`TARGETED_DEVICE_FAMILY = 1`); portrait only.
- Bundle `com.aiu-media.zoomtown`; team `V3YLAFRD23` (confirm before signing).
- Swift 6 language mode; strict concurrency; `@MainActor` UI and race state.
- Free tier is exactly Sunny Town and Bear. Full unlock product is `com.aiu_media.zoomtown.full`, non-consumable, US base $2.99, Family Sharing on.
- One `bestStars` 0–3 per profile; no per-track stars; no total-star totals.
- No ads, subscriptions, analytics, third-party SDKs, accounts, chat, custom backend, race codes or runtime network.
- Italian default and English in parity; all copy in the String Catalog.
- All art, audio and fonts bundled; no runtime CDN; no emoji.
- Portrait iPhone, 64 pt touch targets, 60 fps on iPhone 13/15 class.
- Run both simulator checks before claiming done: iPhone 17 Pro (iOS 26.5) and iPhone 16 Pro (iOS 18.5).
- Use `xcodegen` and `xcodebuild` in `ios/`; `pnpm` stays in the web repo.

## Review Focus

- **Purchase restore after reinstall or refund:** paid content must unlock after Restore and re-lock after refund while stars and flags survive.
- **iCloud merge with offline edits on two devices:** highest stars win, tutorial/trophy flags OR, newer selection wins, settings stay local, nothing is wiped.
- **Free-tier gating leak:** every locked track, car and Snow Town entry is unreachable without the entitlement, and the results screen never nags the child.
- **Corrupt or newer save:** the app boots without wiping stars or unlocked progress and falls back the selected car to Bear.
- **RealityKit frame time on iPhone 16 Pro and small screens:** 60 fps target, readable HUD, controls inside safe areas, no clipped boost or pause.

## File Structure

```
ios/
  project.yml
  ExportOptions.plist
  README.md
  SPEC.md
  AGENTS.md
  ZoomTown/
    App/
      ZoomTownApp.swift
      AppModel.swift
      AppRoute.swift
      RootView.swift
    Model/
      IDs.swift
      Profile.swift
      Settings.swift
      SaveData.swift
      StarRules.swift
      Entitlement.swift
      SaveStore.swift
    Game/
      TrackSpline.swift
      TrackCatalog.swift
      CarPhysics.swift
      CarInput.swift
      RivalAI.swift
      BalloonField.swift
      CameraRig.swift
      RacePhase.swift
      RaceSession.swift
      HUDState.swift
    Render/
      RealityScene.swift
      MeshBuilder.swift
      MaterialPalette.swift
      SkyScene.swift
      TrackScene.swift
      CarScene.swift
      BalloonScene.swift
      EffectsScene.swift
      Content/
        SunnyTownScene.swift
        ParkLoopScene.swift
        HarborDashScene.swift
        DinoValleyScene.swift
        CandyHillsScene.swift
        SnowTownScene.swift
    Audio/
      AudioEngine.swift
      SampleBank.swift
      MusicDucker.swift
    Services/
      StoreService.swift
      GameCenterService.swift
      CloudSaveService.swift
      Haptics.swift
    UI/
      ProfilePicker.swift
      GarageView.swift
      TrackPicker.swift
      TutorialView.swift
      RaceView.swift
      PauseMenu.swift
      ResultsView.swift
      TrophyView.swift
      SettingsView.swift
      FullGameView.swift
      GameCenterView.swift
      CloudStatusView.swift
      HUD/
        RaceHUD.swift
        Speedometer.swift
        TrackRibbon.swift
        ControlPad.swift
    Design/
      Theme.swift
      Tokens.swift
      L10n.swift
    Resources/
      Info.plist
      PrivacyInfo.xcprivacy
      ZoomTown.entitlements
      Assets.xcassets
      Fonts/Fredoka-Variable.ttf
      Audio/
      ZoomTown.storekit
  ZoomTownTests/
  ZoomTownUITests/
  AppStore/
    metadata/
    screenshots/
  scripts/
    export-assets.sh
    archive.sh
    validate-metadata.py
    capture-screenshots.sh
  docs/adr/
```

---

### Task 0: Scaffold the project and app shell

**Files:**

- Create: `ios/project.yml`, `ios/README.md`, `ios/ExportOptions.plist`
- Create: `ios/ZoomTown/App/ZoomTownApp.swift`, `AppModel.swift`, `AppRoute.swift`, `RootView.swift`
- Create: `ios/ZoomTown/Design/Theme.swift`, `Tokens.swift`
- Create: `ios/ZoomTown/Resources/Info.plist`, `PrivacyInfo.xcprivacy`, `ZoomTown.entitlements`
- Create: `ios/ZoomTown/Resources/Assets.xcassets` (AppIcon placeholder, AccentColor, LaunchBackground)
- Create: `ios/ZoomTownTests/AppSmokeTests.swift`
- Create: `ios/ZoomTownUITests/LaunchTests.swift`

**Interfaces:**

- Produces: `@main struct ZoomTownApp: App`
- Produces: `@MainActor @Observable final class AppModel { var route: AppRoute }`
- Produces: `enum AppRoute { case profiles, garage, race, settings }`
- Produces: `RootView` rendering `AppModel.route`
- Produces: `Theme` and `Tokens` with the web palette values copied from `../src/lib/styles/tokens.css`

- [ ] **Step 1: Write `project.yml`**

Target `ZoomTown` is an application, iOS 18.0, iPhone only, portrait, bundle `com.aiu-media.zoomtown`, team `V3YLAFRD23`, Swift 6 mode, strict concurrency complete, no third-party packages. Add `ZoomTownTests` and `ZoomTownUITests` targets. Debug uses `CODE_SIGNING_ALLOWED=NO`; Release uses automatic signing. Include the Game Center and iCloud entitlements, `PrivacyInfo.xcprivacy`, the audio folder and the Fredoka TTF as resources. `Info.plist` sets `CFBundleDisplayName` "Zoom Town", portrait orientation, `UIRequiresFullScreen`, `ITSAppUsesNonExemptEncryption=false`, and the launch background.

- [ ] **Step 2: Write the failing smoke tests**

```swift
// ZoomTownTests/AppSmokeTests.swift
import Testing
@testable import ZoomTown

@Test func appModelStartsAtProfiles() {
    let model = AppModel()
    #expect(model.route == .profiles)
}

// ZoomTownUITests/LaunchTests.swift
func testAppLaunchesInPortraitAndShowsTitle() {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.staticTexts["ZoomTown.Title"].waitForExistence(timeout: 5))
}
```

- [ ] **Step 3: Run the tests to verify failure**

Run: `xcodegen generate && xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5'`
Expected: FAIL because `AppModel`, `AppRoute`, `RootView` and the title do not exist.

- [ ] **Step 4: Implement the minimal shell**

`ZoomTownApp` owns an `AppModel` in `@State`; `RootView` switches on `route`; the profiles case shows the "Zoom Town" title with accessibility identifier `ZoomTown.Title`. Add `ios/README.md` with the build, test and archive commands. Copy palette values into `Tokens.swift` and `Theme.swift`; do not retune them.

- [ ] **Step 5: Run the tests to verify pass, then commit**

Run the same command. Expected: PASS. Then:

```bash
git add ios/project.yml ios/README.md ios/ExportOptions.plist ios/ZoomTown ios/ZoomTownTests ios/ZoomTownUITests
git commit -m "feat(ios): scaffold native app shell"
```

---

### Task 1: Core IDs, profile, settings, star rules and entitlement

**Files:**

- Create: `ios/ZoomTown/Model/IDs.swift`, `Profile.swift`, `Settings.swift`, `SaveData.swift`, `StarRules.swift`, `Entitlement.swift`
- Test: `ios/ZoomTownTests/ModelRulesTests.swift`

**Interfaces:**

- Produces: `enum AvatarID: String, Codable, CaseIterable { case star, flower, moon }`
- Produces: `enum Lang: String, Codable { case it, en }`
- Produces: `enum CarID: String, Codable, CaseIterable { case bear, bunny, fox, cat, polarBear }`
- Produces: `enum TrackID: String, Codable, CaseIterable { case sunnyTown, parkLoop, harborDash, dinoValley, candyHills, snowTown }`
- Produces: `struct Profile: Codable, Equatable { var avatar: AvatarID; var bestStars: Int; var selectedCar: CarID; var selectedTrack: TrackID; var tutorialSeen: Bool; var trophySeen: Bool; var updatedAt: Date }`
- Produces: `struct Settings: Codable, Equatable { var sound: Bool; var lang: Lang; var reducedMotion: Bool; var advancedDriving: Bool; var musicVolume: Double; var effectsVolume: Double }`
- Produces: `static Settings.default` with sound true, Italian, full volumes
- Produces: `struct SaveData: Codable, Equatable { var version: Int; var profiles: [Profile?]; var settings: Settings }` with `version` defaulting to 1
- Produces: `static SaveData.default` with three empty slots and default settings
- Produces: `SaveData.encoded() throws -> Data`, `SaveData.decode(from: Data) throws -> SaveData`
- Produces: `enum Entitlement { case free, full }`
- Produces: `func availableCars(for: Entitlement) -> [CarID]`, `func availableTracks(for: Entitlement) -> [TrackID]`
- Produces: `func trophyEarned(bestStars: Int, entitlement: Entitlement) -> Bool`
- Produces: `StarRules.stars(forBalloons:)`, `StarRules.totalBalloons`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func starsFollowWebThresholds() {
    #expect(StarRules.stars(forBalloons: 0) == 1)
    #expect(StarRules.stars(forBalloons: 7) == 1)
    #expect(StarRules.stars(forBalloons: 8) == 2)
    #expect(StarRules.stars(forBalloons: 14) == 2)
    #expect(StarRules.stars(forBalloons: 15) == 3)
}

@Test func freeTierExposesOnlySunnyTownAndBear() {
    #expect(availableTracks(for: .free) == [.sunnyTown])
    #expect(availableCars(for: .free) == [.bear])
    #expect(availableTracks(for: .full).count == 6)
    #expect(availableCars(for: .full).count == 5)
}

@Test func trophyRequiresThreeStarsAndFullUnlock() {
    #expect(trophyEarned(bestStars: 3, entitlement: .free) == false)
    #expect(trophyEarned(bestStars: 3, entitlement: .full) == true)
    #expect(trophyEarned(bestStars: 2, entitlement: .full) == false)
}
```

- [ ] **Step 2: Run to verify failure**

Run: `xcodebuild test ... -only-testing:ZoomTownTests/ModelRulesTests`
Expected: FAIL with missing types.

- [ ] **Step 3: Implement the types**

Copy the numeric rules from `../src/lib/game/rules.ts` and `../src/lib/save.ts`. `bestStars` clamps to 0...3 on decode. `trophySeen` is not part of `trophyEarned`; that function only answers the condition.

- [ ] **Step 4: Run to verify pass, then commit**

Run the focused test; expected PASS. Commit:

```bash
git add ios/ZoomTown/Model ios/ZoomTownTests/ModelRulesTests.swift
git commit -m "feat(ios): add core model rules"
```

---

### Task 2: Save store, validation and profile reset

**Files:**

- Create: `ios/ZoomTown/Model/SaveStore.swift`
- Test: `ios/ZoomTownTests/SaveStoreTests.swift`

**Interfaces:**

- Produces: `protocol SaveStoring { func load() -> SaveData; func save(_ data: SaveData) }`
- Produces: `final class FileSaveStore: SaveStoring` writing `Application Support/ZoomTown/save.v1.json` atomically
- Produces: a test fake `InMemorySaveStore(raw: Data)` implementing `SaveStoring`
- Produces: `SaveData.withProfile(_:at:)`, `SaveData.recordingResult(stars:car:at:entitlement:slot:) -> RecordingResult`
- Produces: `struct RecordingResult { let save: SaveData; let trophy: Bool; let recorded: Bool }`
- Produces: `func normalize(_ profile: Profile, entitlement: Entitlement) -> Profile`
- Produces: `func resetProfile(_ data: SaveData, slot: Int) -> SaveData`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func saveRoundTripsThreeProfiles() throws {
    var data = SaveData.default
    data.profiles[0] = Profile(avatar: .star, bestStars: 2, selectedCar: .bunny,
        selectedTrack: .parkLoop, tutorialSeen: true, trophySeen: false, updatedAt: .now)
    let decoded = try SaveData.decode(from: data.encoded())
    #expect(decoded == data)
}

@Test func corruptSaveFallsBackToDefault() {
    let store = InMemorySaveStore(raw: Data("not json".utf8))
    #expect(store.load() == .default)
}

@Test func recordingResultNeverLosesStars() {
    var data = SaveData.default
    data.profiles[0] = Profile(avatar: .star, bestStars: 0, selectedCar: .bear,
        selectedTrack: .sunnyTown, tutorialSeen: false, trophySeen: false, updatedAt: .now)
    let first = data.recordingResult(stars: 3, car: .bear, at: .now,
        entitlement: .free, slot: 0)
    let second = first.save.recordingResult(stars: 1, car: .bear, at: .now,
        entitlement: .free, slot: 0)
    #expect(second.save.profiles[0]?.bestStars == 3)
    #expect(first.recorded && second.recorded)
}

@Test func resetOnlyClearsOneSlot() { /* set two slots, reset 0, slot 1 survives */ }

@Test func selectedCarFallsBackToBearWhenNotOwned() { /* free entitlement + cat -> bear */ }
```

- [ ] **Step 2: Run to verify failure**

Run: `xcodebuild test ... -only-testing:ZoomTownTests/SaveStoreTests`
Expected: FAIL.

- [ ] **Step 3: Implement the store and validation**

Validate every field on decode: avatar fallback `star`, stars clamp 0...3, selected car fallback `bear`, selected track fallback `sunnyTown`, volumes clamp 0...1, sound missing means true, language missing means `it`. A newer version keeps every known field; it never wipes. `recordingResult(stars:car:at:entitlement:slot:)` requires both slot and entitlement, uses `max(bestStars, stars)`, sets `tutorialSeen = true`, sets `trophySeen` only when `trophyEarned` is true, and updates `updatedAt`. It returns `RecordingResult`; `recorded == false` and the save unchanged when the slot has no profile.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Model/SaveStore.swift ios/ZoomTownTests/SaveStoreTests.swift
git commit -m "feat(ios): add versioned local save"
```

---

### Task 3: Track spline and catalog

**Files:**

- Create: `ios/ZoomTown/Game/TrackSpline.swift`, `TrackCatalog.swift`
- Test: `ios/ZoomTownTests/TrackSplineTests.swift`

**Interfaces:**

- Produces: `struct TrackSample { let position: SIMD3<Float>; let tangent: SIMD3<Float>; let normal: SIMD3<Float>; let progress: Float }`
- Produces: `struct TrackProjection { let progress: Float; let lateral: Float }`
- Produces: `struct TrackSpline { let length: Float; func sample(at t: Float) -> TrackSample; func project(_ position: SIMD3<Float>) -> TrackProjection; func clamp(_ lateral: Float) -> Float }`
- Produces: `struct TrackDef { let id: TrackID; let length: Float; let width: Float; let spline: TrackSpline; let theme: TrackTheme }`
- Produces: `enum TrackCatalog { static let all: [TrackDef]; static func def(for: TrackID) -> TrackDef }`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func everyTrackIsClosedAndPositiveLength() {
    for track in TrackCatalog.all {
        let start = track.spline.sample(at: 0).position
        let end = track.spline.sample(at: 1).position
        #expect(track.length > 0)
        #expect(simd_distance(start, end) < 0.001)
    }
}

@Test func lateralClampKeepsCarOnRoad() {
    let track = TrackCatalog.def(for: .sunnyTown)
    #expect(abs(track.spline.clamp(4.1)) <= track.width / 2)
    #expect(abs(track.spline.clamp(-4.1)) <= track.width / 2)
}

@Test func lapWrapDoesNotDoubleCount() { /* progress 0.99 + delta wraps once */ }
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement the spline and copy the five circuit definitions**

Port the control points, lengths, widths and theme ids from `../src/lib/game/track.ts`. Do not retune. `sunnyTown` is the default and the only free track. Keep one `width = 8` and the car width `1.4` in the same tuning file.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Game/TrackSpline.swift ios/ZoomTown/Game/TrackCatalog.swift ios/ZoomTownTests/TrackSplineTests.swift
git commit -m "feat(ios): port track spline and catalog"
```

---

### Task 4: Car physics, guardrails, boost, autopilot and recovery

**Files:**

- Create: `ios/ZoomTown/Game/CarInput.swift`, `CarPhysics.swift`
- Test: `ios/ZoomTownTests/CarPhysicsTests.swift`

**Interfaces:**

- Produces: `struct CarInput { var steer: Double; var boost: Bool; var advancedDrag: Double? }`
- Produces: `static let CarInput.neutral`
- Produces: `struct CarState { var progress: Float; var lateral: Float; var speed: Float; var heading: Float; var boostCharges: Int; var boostRemaining: Double; var onRail: Bool; var autopilot: Bool }`
- Produces: `static let CarState.neutral`
- Produces: `struct CarStepResult { let state: CarState; let pickupEvents: [PickupEvent]; let railContact: Bool; let recovered: Bool }`
- Produces: `struct CarPhysics { var state: CarState; init(); mutating func step(delta: Double, input: CarInput, track: TrackDef) -> CarStepResult }`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func carAcceleratesToCruise() {
    var car = CarPhysics()
    let track = TrackCatalog.def(for: .sunnyTown)
    for _ in 0..<120 { _ = car.step(delta: 1.0 / 60.0, input: .neutral, track: track) }
    #expect(car.state.speed > 10.5 && car.state.speed <= 11.6)
}

@Test func boostLastsTwoSecondsAndReturnsToCruise() { /* charges 1 -> speed multiplier -> exactly cruise after 2s */ }
@Test func railClampKeepsLateralInsideHalfWidth() { /* steer hard for 3s; |lateral| <= 4 */ }
@Test func autopilotEngagesAfterFiveIdleSecondsAndReleasesOnInput() { }
@Test func advancedHasNoAutopilotAndHonoursDeadZone() { }
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement the physics**

Port constants and behaviour from `../src/lib/game/car.ts`: cruise 11.5 assisted, 13.9 advanced (14.4 on long straights), acceleration 6 m/s², steering 2.2 to 1.6 rad/s, boost 1.4x assisted and 1.15x advanced for 2 s, charges max 3, guardrail 10% target-speed reduction, stuck under 0.4 m/s for 2 s, wrong-way 1.5 s, auto-recover to the last safe point, autopilot after 5 s idle and off on the first steer input. Keep the values in one tuning enum.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Game/CarInput.swift ios/ZoomTown/Game/CarPhysics.swift ios/ZoomTownTests/CarPhysicsTests.swift
git commit -m "feat(ios): port car physics and assistance"
```

---

### Task 5: Rivals and balloons

**Files:**

- Create: `ios/ZoomTown/Game/RivalAI.swift`, `BalloonField.swift`
- Test: `ios/ZoomTownTests/RivalsAndBalloonsTests.swift`

**Interfaces:**

- Produces: `struct RivalState { let lane: Float; let progress: Float; let speed: Float }`
- Produces: `struct RivalBump { let rivalIndex: Int; let push: SIMD2<Float> }`
- Produces: `struct RivalAI { var lastBump: RivalBump?; mutating func step(delta: Double, player: CarState, track: TrackDef) -> [RivalState] }`
- Produces: `struct BalloonField { var collected: Int; mutating func collect(player: CarState, track: TrackDef) -> Balloon?; func visible(on lap: Int) -> [Balloon]; func visible() -> [Balloon]; mutating func setLap(_ lap: Int); mutating func reset() }`
- Produces: `struct Balloon { let progress: Float; let lateral: Float; let lap: Int }`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func threeRivalsFollowLanesAndRubberBand() {
    var ai = RivalAI()
    let track = TrackCatalog.def(for: .sunnyTown)
    let rivals = ai.step(delta: 1.0 / 60.0, player: .neutral, track: track)
    #expect(rivals.count == 3)
    #expect(Set(rivals.map(\.lane)) == Set([-2.25, 0, 2.25]))
}

@Test func fiveBalloonsSpawnPerLapAndOnlyCurrentLapCollects() {
    let field = BalloonField()
    #expect(field.visible(on: 0).count == 5)
    #expect(field.visible(on: 1).count == 5)
    #expect(field.visible(on: 2).count == 5)
}
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement the port**

Rivals: lane offsets, speed multipliers 0.94/1.00/1.06, ±8% rubber band at 25 m, 2.6 m avoidance, soft bump 0.16 m with 0.6 s cooldown, never collect balloons. Expose the bump as `lastBump`; Task 6 applies its push through the car guardrail. Balloons: five per lap at `0.06, 0.24, 0.42, 0.60, 0.78`, offsets `-1.4, 0, 1.4, 0, -1.4`, only the current lap is collectable. Copy values from `../src/lib/game/rivals.ts` and `balloons.ts`. The rubber-band direction follows the web code even though the web SPEC prose is stale.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Game/RivalAI.swift ios/ZoomTown/Game/BalloonField.swift ios/ZoomTownTests/RivalsAndBalloonsTests.swift
git commit -m "feat(ios): port rivals and balloons"
```

---

### Task 6: Race session, phases, stars, results and trophy

**Files:**

- Create: `ios/ZoomTown/Game/RacePhase.swift`, `RaceSession.swift`, `HUDState.swift`
- Modify: `ios/ZoomTown/Game/CarPhysics.swift` (add the guardrail-clamped `nudge` used by `RivalBump`)
- Test: `ios/ZoomTownTests/RaceSessionTests.swift`

**Interfaces:**

- Produces: `enum RacePhase { case attract, countdown, racing, paused, finished }`
- Produces: `struct HUDState { var balloons: Int; var lap: Int; var boostCharges: Int; var speedKPH: Int; var autopilot: Bool; var rivals: [RivalDot]; var playerProgress: Float }`
- Produces: `@MainActor @Observable final class RaceSession { var phase: RacePhase; var hud: HUDState; func start(track: TrackDef, car: CarID); func step(delta: Double); func pause(); func resume(); func finish(save: SaveData, slot: Int, entitlement: Entitlement) -> (result: RaceResult, save: SaveData) }`
- Produces: `struct RaceResult { let stars: Int; let balloons: Int; let trophy: Bool; let recorded: Bool }`
- Produces: `extension CarPhysics { mutating func nudge(_ push: SIMD2<Float>) }` applying the guardrail clamp.
- Consumes: `RivalAI.lastBump`, `BalloonField.collect(player:track:)`, `BalloonField.setLap(_:)`, `SaveData.recordingResult(...)`.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func countdownThenThreeLapsFinishOnce() { /* 3-2-1, progress wraps, finish only at lap 3 */ }
@Test func starsNeverDecreaseAcrossResults() { /* result 3 then 1 -> save bestStars 3 */ }
@Test func trophyOnlyWithFullUnlockAndThreeStars() { /* free 3 stars -> false; full 3 stars -> true */ }
@Test func pauseFreezesSimulation() { /* no movement while paused */ }
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement the session**

The phase machine starts at `attract`, countdown is 3-2-1-GO, racing runs until lap 3 crossing, paused freezes, finished emits one result. HUD publishes at about 20 Hz. Each step runs `CarPhysics`, `RivalAI.step(delta:player:track:)`, applies `lastBump` through `CarPhysics.nudge`, then `BalloonField.collect(player:track:)` after setting the current lap. `finish(save:slot:entitlement:)` computes stars from balloons, calls `recordingResult(stars:car:at:entitlement:slot:)`, returns the updated save, exposes `.trophy` and `.recorded` in `RaceResult`, and never lowers `bestStars`. Empty/invalid slots return `recorded == false`.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Game/RacePhase.swift ios/ZoomTown/Game/RaceSession.swift ios/ZoomTown/Game/HUDState.swift ios/ZoomTownTests/RaceSessionTests.swift
git commit -m "feat(ios): add race session and results"
```

---

### Task 7: RealityKit render spike

**Files:**

- Create: `ios/ZoomTown/Render/RealityScene.swift`, `MeshBuilder.swift`, `MaterialPalette.swift`, `SkyScene.swift`, `TrackScene.swift`, `CarScene.swift`
- Test: `ios/ZoomTownTests/MeshBuilderTests.swift`

**Interfaces:**

- Produces: `enum MeshBuilder { static func makeEntity(name: String, parts: [MeshPart], palette: MaterialPalette) -> Entity }`
- Produces: `struct MeshPart { let positions: [SIMD3<Float>]; let normals: [SIMD3<Float>]; let indices: [UInt32]; let color: SIMD4<Float> }`
- Produces: `extension MeshPart { static func box(size: SIMD3<Float>, color: SIMD4<Float>) -> MeshPart }`
- Produces: `enum MaterialPalette { static func material(for color: SIMD4<Float>) -> RealityKit.Material }`
- Produces: `func makeRaceScene(track: TrackDef, car: CarID) -> Entity`
- Produces: `SkyScene.makeSky() -> Entity`

- [ ] **Step 1: Write the failing test**

```swift
@Test func mergedEntityHasOnePartPerMaterialAndExpectedBounds() {
    let parts = [
        MeshPart.box(size: .init(1, 1, 1), color: .red),
        MeshPart.box(size: .init(2, 1, 1), color: .red),
        MeshPart.box(size: .init(1, 1, 1), color: .blue)
    ]
    let entity = MeshBuilder.makeEntity(name: "test", parts: parts, palette: .toyTown)
    #expect(entity.components[ModelComponent.self]?.mesh != nil)
    let bounds = entity.visualBounds(relativeTo: nil)
    #expect(bounds != nil)
    #expect((bounds?.extents.x ?? 0) > 0)
}
```

- [ ] **Step 2: Run to verify failure**

Run focused test; expected FAIL.

- [ ] **Step 3: Implement the spike scene**

Build Sunny Town as generated meshes, one merged entity per material, plus a car entity, a sky dome or background and a chase camera. Use flat/high-roughness materials, no real-time shadows and no post-processing. Use RealityView only; there is no ARView or AR fallback. Measure draw counts and frame time on iPhone 16 Pro (iOS 18.5). If RealityKit cannot merge a detail cheaply, reduce repeated geometry and record the delta.

- [ ] **Step 4: Run the test and the manual check**

Run focused test; expected PASS. Launch on iPhone 16 Pro simulator; confirm the scene renders and the HUD-safe-area frame is correct. The 60 fps proof comes on a real device in Task 18; the simulator check is visual only. Commit:

```bash
git add ios/ZoomTown/Render ios/ZoomTownTests/MeshBuilderTests.swift
git commit -m "feat(ios): add realitykit scene spike"
```

---

### Task 8: Game loop, camera and race UI

**Files:**

- Create: `ios/ZoomTown/Game/CameraRig.swift`, `ios/ZoomTown/UI/RaceView.swift`, `UI/HUD/RaceHUD.swift`, `Speedometer.swift`, `TrackRibbon.swift`, `ControlPad.swift`
- Modify: `ios/ZoomTown/Render/RealityScene.swift`, `ios/ZoomTown/App/RootView.swift`, `ios/ZoomTown/App/AppModel.swift`
- Test: `ios/ZoomTownTests/CameraRigTests.swift`, `ios/ZoomTownUITests/RaceFlowTests.swift`

**Interfaces:**

- Produces: `struct CameraRig { func transform(car: CarState, speed: Float, boost: Bool, calm: Bool) -> (position: SIMD3<Float>, target: SIMD3<Float>, fov: Float) }`
- Produces: `RaceView(session: RaceSession)` using SwiftUI `RealityView`; it replaces the temporary `.race` debug host.
- Produces: HUD accessibility ids `hud.pause`, `hud.boost`, `hud.steerLeft`, `hud.steerRight`, `hud.speed`, `hud.lap`, `hud.balloons`
- Consumes: `RaceSession.input`, `step(delta:)`, `carState`, `rivals`, `visibleBalloons`, `hud`, `countdown`, `phase`, `pause()`, `resume()`.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func chaseCameraUsesExpectedFov() {
    let rig = CameraRig()
    #expect(rig.transform(car: .neutral, speed: 0, boost: false, calm: false).fov == 68)
    #expect(rig.transform(car: .neutral, speed: 0, boost: true, calm: false).fov == 71)
    #expect(rig.transform(car: .neutral, speed: 0, boost: false, calm: true).fov == 65)
}
```

```swift
func testRaceDemoShowsHUD() {
    let app = XCUIApplication()
    app.launchArguments = ["-race-demo"]
    app.launch()
    XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["hud.pause"].exists)
}
```

The full profile -> garage -> tutorial -> HUD flow belongs to Tasks 10 and 17; the profile and garage screens are placeholders until then.

- [ ] **Step 2: Run to verify failure**

Run unit and UI focused tests; expected FAIL.

- [ ] **Step 3: Implement the loop, camera and HUD**

Run `SceneEvents.Update` with a 50 ms delta clamp. Camera: 4.8 m above, 8.5 m behind, 68 degree FOV, 71 boost, 65 calm; yaw ease 0.18 s; look-ahead about 9 m. HUD uses SwiftUI over RealityView; controls sit inside safe areas; pause is top-right; boost is above the steer row. The speedometer is an arc with digits; the ribbon is a Canvas with player and rival dots.

Task 8 replaces the temporary `.race` debug host with `RaceView`; do not build the real profile, garage or tutorial screens yet. Add a DEBUG-only `-race-demo` launch argument that starts Sunny Town with Bear so the HUD test can run before Task 10. Pass advanced drag as `dx / 64` without applying the dead zone in the UI; `CarPhysics` owns the dead zone. Use RealityView only; there is no ARView or AR session. The session's `input` is set before each step; the camera entity and car/rival/balloon entities are updated from `RaceSession` each frame.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Game/CameraRig.swift ios/ZoomTown/UI/RaceView.swift ios/ZoomTown/UI/HUD ios/ZoomTownTests/CameraRigTests.swift ios/ZoomTownUITests/RaceFlowTests.swift
git commit -m "feat(ios): wire game loop camera and hud"
```

---

### Task 9: Five web tracks and decoration content

**Files:**

- Create: `ios/ZoomTown/Render/Content/SunnyTownScene.swift`, `ParkLoopScene.swift`, `HarborDashScene.swift`, `DinoValleyScene.swift`, `CandyHillsScene.swift`
- Create: `ios/ZoomTown/Render/EffectsScene.swift`, `BalloonScene.swift`
- Test: `ios/ZoomTownTests/TrackContentTests.swift`

**Interfaces:**

- Produces: `protocol TrackContentBuilding { func makeScene() -> Entity }`
- Produces: `TrackContentRegistry.scene(for: TrackID) -> Entity`
- Consumes: `MeshBuilder`, `MaterialPalette`, `TrackDef`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func everyWebTrackBuildsANonEmptyScene() {
    for id in [TrackID.sunnyTown, .parkLoop, .harborDash, .dinoValley, .candyHills] {
        #expect(TrackContentRegistry.scene(for: id).children.count > 0)
    }
}
```

- [ ] **Step 2: Run to verify failure**

Run focused test; expected FAIL.

- [ ] **Step 3: Port the track content**

Copy the landmark, palette, house, tree, hill, flower, rock, lamp, flag, cloud and signature-prop definitions from `../src/lib/game/track.ts` and `decorations.ts`. Build merged meshes per material, share repeated meshes and materials, and keep scenery non-collidable. Port balloon visuals and the two effects. Measure each track before adding the next.

- [ ] **Step 4: Run to verify pass and manual frame check, then commit**

Run focused test; expected PASS. Launch each track and check for missing landmarks and obvious frame drops. Commit:

```bash
git add ios/ZoomTown/Render/Content ios/ZoomTown/Render/EffectsScene.swift ios/ZoomTown/Render/BalloonScene.swift ios/ZoomTownTests/TrackContentTests.swift
git commit -m "feat(ios): port five track environments"
```

---

### Task 10: Profiles, garage, track picker, tutorial and settings

**Files:**

- Create: `ios/ZoomTown/UI/ProfilePicker.swift`, `GarageView.swift`, `TrackPicker.swift`, `TutorialView.swift`, `SettingsView.swift`, `PauseMenu.swift`, `ResultsView.swift`, `TrophyView.swift`
- Modify: `ios/ZoomTown/App/AppModel.swift`, `AppRoute.swift`, `RootView.swift`
- Test: `ios/ZoomTownUITests/FlowTests.swift`, `SettingsTests.swift`

**Interfaces:**

- Produces: `AppRoute { case profiles, garage, race, settings }`
- Produces: `AppModel.createProfile(avatar:)`, `selectCar(_:)`, `selectTrack(_:)`, `resetProfile(slot:)`
- Produces: accessibility ids `profile.star`, `profile.flower`, `profile.moon`, `garage.go`, `garage.car.<id>`, `garage.track.<id>`, `settings.open`, `settings.reset.<slot>`, `tutorial.skip`, `results.again`, `results.home`

- [ ] **Step 1: Write the failing UI tests**

```swift
func testThreeTapsToDrivingAndTutorial() {
    let app = XCUIApplication()
    app.launch()
    app.buttons["profile.star"].tap()
    app.buttons["garage.go"].tap()
    XCTAssertTrue(app.otherElements["tutorial.root"].waitForExistence(timeout: 10))
    app.buttons["tutorial.skip"].tap()
    XCTAssertTrue(app.buttons["hud.boost"].waitForExistence(timeout: 10))
}

func testSettingsPersistLanguageAndVolumes() { /* open settings, switch to English, relaunch, check label */ }
func testResetNeedsThreeSecondHold() { /* hold ring completes; cancel leaves profile intact */ }
```

- [ ] **Step 2: Run to verify failure**

Run focused UI tests; expected FAIL.

- [ ] **Step 3: Implement the screens**

Profile picker: three avatars, no names. Garage: car picker, track picker with mini-maps, GO. Tutorial: three beats with animated thumbs and voice; skippable; replayable from pause. Results: stars, balloons, again/home; no purchase prompt. Trophy: once per profile. Settings: sound, music, effects, language, reduced motion, advanced driving, reset with a three-second hold. Leave the Full game, Game Center and iCloud rows for Tasks 13–15. Pause: resume, restart, tutorial, sound, home.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused UI tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/UI ios/ZoomTown/App ios/ZoomTownUITests
git commit -m "feat(ios): add profiles garage tutorial and settings"
```

---

### Task 11: Audio engine and bundled samples

**Files:**

- Create: `ios/ZoomTown/Audio/AudioEngine.swift`, `SampleBank.swift`, `MusicDucker.swift`
- Create: `ios/scripts/export-assets.sh` copying `../static/audio` into `ios/ZoomTown/Resources/Audio`
- Test: `ios/ZoomTownTests/AudioTests.swift`

**Interfaces:**

- Produces: `final class AudioEngine { func preload() async; func play(_ event: AudioEvent); func setMuted(_:); func setMusicVolume(_:); func setEffectsVolume(_:); func duckForVoice(_:) }`
- Produces: `enum AudioEvent { case click, beep, rail, bump, pop, boost, star, unlock, trophy, countdown, engineLoop, musicLoop, voice(voiceID: String, lang: Lang) }`
- Produces: `SampleBank.voiceIDs: [String]`
- Produces: `SampleBank.url(for: AudioEvent, lang: Lang) -> URL?`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func everyVoiceFileExistsInBothLanguages() {
    for lang in [Lang.it, .en] {
        #expect(SampleBank.voiceIDs.allSatisfy { SampleBank.url(for: .voice(voiceID: $0, lang: lang), lang: lang) != nil })
    }
}
@Test func muteSilencesAllEventsAndUnmuteRestores() { /* volume nodes inspected via a fake engine */ }
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement the engine and export script**

Use AVAudioEngine with player nodes. Preload after the first frame. Music loops; voice ducks the music; the engine loop follows speed; one-shots use the committed `.m4a` files. Category `.ambient`; handle interruptions. The export script copies the 37 audio files and verifies counts and Italian/English parity. Add the Fredoka TTF to Resources and register it in Info.plist.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Audio ios/scripts/export-assets.sh ios/ZoomTown/Resources/Audio ios/ZoomTown/Resources/Fonts ios/ZoomTown/Resources/Info.plist ios/ZoomTownTests/AudioTests.swift
git commit -m "feat(ios): add audio engine and bundled samples"
```

---

### Task 12: Snow Town and the polar bear snowplow

**Files:**

- Create: `ios/ZoomTown/Render/Content/SnowTownScene.swift`
- Modify: `ios/ZoomTown/Game/TrackCatalog.swift`, `ios/ZoomTown/Render/CarScene.swift`
- Test: `ios/ZoomTownTests/SnowTownTests.swift`

**Interfaces:**

- Produces: `TrackCatalog.def(for: .snowTown)` with the sixth track
- Produces: `CarScene.makeEntity(for: .polarBear)` with the snowplow
- Consumes: the same track and car interfaces as the web tracks

- [ ] **Step 1: Write the failing tests**

```swift
@Test func snowTownIsSixthTrackAndPolarBearIsFifthCar() {
    #expect(TrackCatalog.all.count == 6)
    #expect(TrackCatalog.def(for: .snowTown).width == 8)
    #expect(CarID.allCases.count == 5)
}
@Test func snowTownIsLockedInFreeTier() {
    #expect(availableTracks(for: .free).contains(.snowTown) == false)
    #expect(availableTracks(for: .full).contains(.snowTown) == true)
}
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Build Snow Town and the snowplow**

Add the snowy spline, palette, ice arch, chalet, snowman, frozen pond, pine forest and snow banks. Snow Town uses the same width, three laps, five balloons per lap and guardrail math. Build the polar bear driver and snowplow car as cosmetic code-built art. Add Snow Town to the track picker mini-map.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Render/Content/SnowTownScene.swift ios/ZoomTown/Game/TrackCatalog.swift ios/ZoomTown/Render/CarScene.swift ios/ZoomTownTests/SnowTownTests.swift
git commit -m "feat(ios): add snow town and polar bear"
```

---

### Task 13: StoreKit Full unlock and free-tier gating

**Files:**

- Create: `ios/ZoomTown/Services/StoreService.swift`, `ios/ZoomTown/UI/FullGameView.swift`, `ios/ZoomTown/Resources/ZoomTown.storekit`
- Modify: `ios/ZoomTown/Model/Entitlement.swift`, `RootView.swift`, `GarageView.swift`, `TrackPicker.swift`, `SettingsView.swift`
- Test: `ios/ZoomTownTests/StoreGatingTests.swift`, `ios/ZoomTownUITests/UnlockTests.swift`

**Interfaces:**

- Produces: `protocol StoreServicing { var entitlement: Entitlement { get }; func loadProduct() async throws -> Product; func purchase() async throws -> Entitlement; func restore() async throws -> Entitlement }`
- Produces: `func canSelect(track: TrackID, entitlement: Entitlement) -> Bool`
- Produces: `func canSelect(car: CarID, entitlement: Entitlement) -> Bool`
- Produces: `final class StoreService: StoreServicing` using StoreKit 2
- Produces: `FullGameView` showing `displayPrice`, Restore and the Family Sharing note
- Produces: accessibility ids `unlock.fullGame`, `unlock.restore`, `unlock.buy`, `unlock.close`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func freeTierCannotSelectLockedTrackOrCar() {
    #expect(canSelect(track: .snowTown, entitlement: .free) == false)
    #expect(canSelect(car: .cat, entitlement: .free) == false)
    #expect(canSelect(track: .snowTown, entitlement: .full) == true)
}
@Test func refundRelocksPaidContentAndKeepsStars() { /* fake entitlement change + saved 3 stars */ }
```

```swift
func testUnlockSheetShowsStorePriceAndRestore() {
    let app = XCUIApplication()
    app.launch()
    app.buttons["profile.star"].tap()
    app.buttons["unlock.fullGame"].tap()
    XCTAssertTrue(app.buttons["unlock.restore"].exists)
    XCTAssertTrue(app.staticTexts["unlock.price"].exists)
}
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement the store and gating**

Product `com.aiu_media.zoomtown.full`, non-consumable, $2.99, Family Sharing. Read `Transaction.currentEntitlements` at launch and on purchase; listen for transaction updates; restore calls `AppStore.sync()`. Gate the track picker, car picker, Snow Town entry and Settings card through `Entitlement`. The unlock sheet uses the StoreKit price, Restore and a Family Sharing note. No custom parental gate and no results-screen purchase prompt. Locked content shows a lock, not a star pip.

- [ ] **Step 4: Run to verify pass, then commit**

Run unit and UI focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Services/StoreService.swift ios/ZoomTown/UI/FullGameView.swift ios/ZoomTown/Resources/ZoomTown.storekit ios/ZoomTown/Model/Entitlement.swift ios/ZoomTown/UI ios/ZoomTownUITests/UnlockTests.swift ios/ZoomTownTests/StoreGatingTests.swift
git commit -m "feat(ios): add storekit full unlock"
```

---

### Task 14: Game Center achievements and best-stars leaderboard

**Files:**

- Create: `ios/ZoomTown/Services/GameCenterService.swift`, `ios/ZoomTown/Services/AchievementCatalog.swift`, `ios/ZoomTown/UI/GameCenterView.swift`
- Modify: `ios/ZoomTown/UI/SettingsView.swift`
- Test: `ios/ZoomTownTests/GameCenterTests.swift`

**Interfaces:**

- Produces: `protocol GameCenterServicing { func authenticate() async; func report(_ id: AchievementID); func submit(bestStars: Int); var isAuthenticated: Bool { get } }`
- Produces: `struct RaceEvents { let balloons: Int; let track: TrackID; let car: CarID; let stars: Int; let trophy: Bool; let isFirstRace: Bool; var achievements: [AchievementID] }`
- Produces: `enum AchievementID: String, CaseIterable { case firstRace = "zt.first_race", eightBalloons = "zt.eight_balloons", threeStars = "zt.three_stars", snowDay = "zt.snow_day", snowPerfect = "zt.snow_perfect", snowplowRider = "zt.snowplow_rider", trophy = "zt.trophy" }`
- Produces: `final class GameCenterService: GameCenterServicing` with a pending queue in UserDefaults
- Produces: `static func GameCenterService.score(bestStars: Int) -> Int` returning the 0–3 score
- Produces: leaderboard id `zoomtown.beststars`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func achievementMappingMatchesRaceEvents() {
    let events = RaceEvents(balloons: 15, track: .snowTown, car: .polarBear, stars: 3, trophy: true, isFirstRace: true)
    #expect(events.achievements == [.firstRace, .eightBalloons, .threeStars, .snowDay, .snowPerfect, .snowplowRider, .trophy])
}
@Test func pendingAchievementsQueueAndFlush() { /* fake reporter, sign out, flush later */ }
@Test func leaderboardScoreIsBestStars() { #expect(GameCenterService.score(bestStars: 3) == 3) }
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement the service**

Authenticate silently; never block the game. Report at race finish; queue unsent achievements in UserDefaults and flush after authentication. Submit the best-stars score 0–3. Settings shows Game Center status and a sign-in entry if needed. No leaderboard UI beyond the standard Game Center view.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Services/GameCenterService.swift ios/ZoomTown/Services/AchievementCatalog.swift ios/ZoomTown/UI/GameCenterView.swift ios/ZoomTownTests/GameCenterTests.swift
git commit -m "feat(ios): add game center achievements"
```

---

### Task 15: iCloud progress sync and merge

**Files:**

- Create: `ios/ZoomTown/Services/CloudSaveService.swift`, `ios/ZoomTown/UI/CloudStatusView.swift`
- Modify: `ios/ZoomTown/UI/SettingsView.swift`
- Test: `ios/ZoomTownTests/CloudMergeTests.swift`

**Interfaces:**

- Produces: `protocol CloudSaveServicing { func load() -> SaveData?; func save(_ data: SaveData) }`
- Produces: `final class CloudSaveService: CloudSaveServicing` using `NSUbiquitousKeyValueStore`
- Produces: `func merge(local: SaveData, cloud: SaveData) -> SaveData`

- [ ] **Step 1: Write the failing tests**

```swift
@Test func mergeTakesMaxStarsOrsFlagsAndNewerSelection() {
    let older = Profile(avatar: .star, bestStars: 1, selectedCar: .bear, selectedTrack: .sunnyTown,
        tutorialSeen: false, trophySeen: false, updatedAt: Date(timeIntervalSince1970: 100))
    let newer = Profile(avatar: .flower, bestStars: 2, selectedCar: .bunny, selectedTrack: .parkLoop,
        tutorialSeen: true, trophySeen: false, updatedAt: Date(timeIntervalSince1970: 200))
    let merged = merge(local: SaveData(version: 1, profiles: [older], settings: .default),
                       cloud: SaveData(version: 1, profiles: [newer], settings: .default))
    #expect(merged.profiles[0]?.bestStars == 2)
    #expect(merged.profiles[0]?.avatar == .flower)
    #expect(merged.profiles[0]?.selectedCar == .bunny)
    #expect(merged.profiles[0]?.tutorialSeen == true)
}
@Test func settingsStayLocal() { /* local lang it, cloud lang en -> it */ }
@Test func cloudUnavailableKeepsLocalSave() { /* fake store returns nil */ }
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement the service and merge**

Key `zoomtown.save.v1`; JSON data in `NSUbiquitousKeyValueStore`. Merge per slot with max stars, OR flags, newer `updatedAt` selection; settings always local. Sync on launch, foreground, after save and after purchase. No conflict UI; the local save stays usable if the cloud is unavailable.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Services/CloudSaveService.swift ios/ZoomTownTests/CloudMergeTests.swift
git commit -m "feat(ios): sync progress through icloud"
```

---

### Task 16: Localization, accessibility, haptics and polish

**Files:**

- Create: `ios/ZoomTown/Resources/Localizable.xcstrings`, `ios/ZoomTown/Design/L10n.swift`, `ios/ZoomTown/Services/Haptics.swift`
- Modify: all UI files for accessibility labels and dynamic type where the layout allows
- Test: `ios/ZoomTownTests/LocalizationTests.swift`, `ios/ZoomTownUITests/AccessibilityTests.swift`

**Interfaces:**

- Produces: `L10n.key(_:)` reading the String Catalog
- Produces: `static L10n.keys(lang: Lang) -> [String]` for the parity test
- Produces: `Haptics.light()`, `.medium()`, `.soft()`, `.success()`
- Produces: accessibility ids for every interactive control

- [ ] **Step 1: Write the failing tests**

```swift
@Test func italianAndEnglishHaveIdenticalKeys() {
    #expect(Set(L10n.keys(lang: .it)) == Set(L10n.keys(lang: .en)))
}
```

```swift
func testEveryControlHasAnAccessibilityLabel() { /* iterate ids, assert label non-empty */ }
```

- [ ] **Step 2: Run to verify failure**

Run focused tests; expected FAIL.

- [ ] **Step 3: Implement copy, labels and haptics**

Port every user-facing string from `../src/lib/i18n.ts` into the String Catalog, both languages. No inline language branches. Add VoiceOver labels and values, reduced-motion behavior, 64 pt targets and haptic feedback. Keep the layout readable on iPhone SE and iPhone 17 Pro.

- [ ] **Step 4: Run to verify pass, then commit**

Run focused tests; expected PASS. Commit:

```bash
git add ios/ZoomTown/Resources/Localizable.xcstrings ios/ZoomTown/Design/L10n.swift ios/ZoomTown/Services/Haptics.swift ios/ZoomTown/UI ios/ZoomTownTests/LocalizationTests.swift ios/ZoomTownUITests/AccessibilityTests.swift
git commit -m "feat(ios): add localization accessibility and haptics"
```

---

### Task 17: Full UI test suite and screenshot capture

**Files:**

- Create: `ios/ZoomTownUITests/StoreScreenshotTests.swift`, `FreeTierTests.swift`, `TrophyTests.swift`, `PauseTests.swift`
- Create: `ios/scripts/capture-screenshots.sh`
- Create: `ios/AppStore/screenshots/`
- Test: the UI suite

- [ ] **Step 1: Write the failing tests**

```swift
func testFreeTierShowsFiveLockedTracksAndFourLockedCars() { }
func testUnlockRestoresAndPersistsAcrossRelaunch() { }
func testTrophyAppearsOnceAtThreeStarsWithFullUnlock() { }
func testPauseRestartHomeAndTutorialReplay() { }
```

- [ ] **Step 2: Run to verify failure**

Run focused UI tests; expected FAIL.

- [ ] **Step 3: Implement the tests and capture script**

Use StoreKit test configuration for purchases and restore. Capture 6.9-inch and 6.5-inch screenshots for Snow Town, the garage, a race, results and the Full game sheet, in Italian and English. Keep screenshots text-free where possible.

- [ ] **Step 4: Run to verify pass, then commit**

Run the UI suite; expected PASS. Commit:

```bash
git add ios/ZoomTownUITests ios/scripts/capture-screenshots.sh ios/AppStore/screenshots
git commit -m "test(ios): add full ui suite and screenshots"
```

---

### Task 18: App Store assets, archive, TestFlight and device pass

**Files:**

- Create: `ios/AppStore/metadata/` (name, subtitle, description, keywords, privacy URL, support URL, review notes, IT/EN)
- Create: `ios/scripts/archive.sh`, `ios/scripts/validate-metadata.py`, `ios/scripts/upload.md`
- Modify: `ios/ExportOptions.plist`, `ios/ZoomTown/Resources/Assets.xcassets/AppIcon.appiconset`
- Create: the final Snow Town polar-bear 1024 px icon

- [ ] **Step 1: Write the metadata and icon**

Name `Zoom Town`; subtitle `Toy-town kart racing for kids`; Games > Racing with Family secondary; 4+; privacy policy and support URLs; $2.99 IAP metadata; seven achievements and the best-stars leaderboard; Family Sharing note; review notes explaining the free tier and optional Apple services. Generate the icon as a full-bleed 1024 square, no text, no rounded corners.

- [ ] **Step 2: Write the archive and validation scripts**

Model them on `../../word-rope-ios-native` (outside this repo, resolved from `ios/`) and the `archive.sh`/`validate-metadata.py` pattern. Fail before touching Xcode when the team id is empty, the bundle id mismatches, or the generated content is missing. Produce `build/ZoomTown.xcarchive` and `build/export/ZoomTown.ipa`.

- [ ] **Step 3: Run the full verification**

```sh
cd ios
xcodegen generate
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5'
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'
xcodebuild -project ZoomTown.xcodeproj -scheme ZoomTown \
  -configuration Release -destination 'generic/platform=iOS Simulator' build
./scripts/archive.sh --dry-run
./scripts/validate-metadata.py
```

Expected: all tests PASS, Release builds, the dry run prints resolved paths, metadata validates.

- [ ] **Step 4: Device and TestFlight pass**

Install on a real iPhone over TestFlight. Check: portrait lock, audio after the first tap, silent switch, haptics, 60 fps, purchase, restore, refund re-lock, Game Center sign-in and sign-out, iCloud merge between two devices, reduced motion, VoiceOver labels, no crash on background/foreground.

- [ ] **Step 5: Commit**

```bash
git add ios/AppStore ios/scripts ios/ExportOptions.plist ios/ZoomTown/Resources/Assets.xcassets
git commit -m "chore(ios): add app store assets and release scripts"
```

---

## Self-Review

- **Spec coverage:** every 1.0 scope item maps to a task: rules (1–6), renderer (7–9, 12), UI (8, 10, 16), audio (11), StoreKit (13), Game Center (14), iCloud (15), tests and screenshots (17), App Store (18). The 1.1 online roadmap is explicitly out of scope and has no task.
- **Type consistency:** `Profile`, `SaveData`, `CarID`, `TrackID`, `Entitlement`, `StoreServicing`, `GameCenterServicing` and `CloudSaveServicing` are defined once and reused. `bestStars` is 0–3 everywhere; no task introduces per-track stars.
- **Review focus coverage:** purchase restore/refund (Task 13), iCloud merge (Task 15), free-tier gating (Tasks 1, 13, 17), corrupt/newer save (Task 2), RealityKit frame time and small screens (Tasks 7, 9, 16, 18).
- **Open logistics:** privacy/support URLs, team id confirmation, final icon, screenshot set and App Store Connect ids remain in `ios/SPEC.md` section 14 and must be resolved before Task 18.

## Execution Handoff

Plan complete and saved to `docs/superpowers/plans/2026-12-10-zoom-town-ios.md`. Review it, then choose an execution method:

- **Subagent-driven** — a fresh subagent implements each task and a fresh reviewer checks it before the next one starts. Most thorough; best for a long greenfield port where interfaces matter.
- **Native** — I implement the tasks in this session and a fresh reviewer checks the whole branch at the end. Cheapest and fastest; fewer independent checks.

For this plan I recommend **subagent-driven**, because the port has long dependency chains (physics → session → renderer → UI) and a mistake in the core math would propagate through many tasks. Does the plan capture what you want, and which approach should we use?
