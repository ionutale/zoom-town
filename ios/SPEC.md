# Zoom Town — iOS v1 Specification

**Status:** approved 2026-12-10
**Platform:** iOS 18.0+, iPhone only, portrait
**Audience:** ages 5–7
**Source of truth:** this file for the native app. Shared game rules remain in `../docs/SPEC.md`; shared language in `../GLOSSARY.md`. Where this file differs, the delta is explicit.

## 1. Objective

A native iPhone edition of Zoom Town that a five-year-old can play unaided: the same rules, tracks, cars and voices as the web game, plus one iOS-exclusive track and car. The app is free to download with Sunny Town and Bear; a one-time $2.99 Full unlock opens everything.

1.0 is fully offline single-player. Game Center and iCloud are optional Apple services that enhance the game when available; the game never requires either. There is no custom backend, no ads, no analytics, no subscriptions and no multiplayer in 1.0.

Success means:

- The shared acceptance rules in `../docs/SPEC.md` pass on iPhone.
- 60 fps on a mid-range iPhone, with a stable 30 fps fallback.
- The free-to-unlock flow works with Restore Purchases and Family Sharing.
- Game Center and iCloud degrade gracefully when unavailable.
- An App Store 4+ release in 2027.

## 2. Scope

### 2.1 In scope for 1.0

- Native SwiftUI app with a RealityKit 3D scene; no WebView, no Capacitor, no SceneKit.
- Portrait iPhone layout, iOS 18.0 minimum; iPad runs the iPhone app in compatibility mode.
- Five web tracks: Sunny Town, Park Loop, Harbor Dash, Dino Valley, Candy Hills.
- Four web cars and drivers: Bear, Bunny, Fox, Cat.
- iOS-exclusive Snow Town track and polar bear snowplow car.
- Three profile slots with shape avatars, no names and no typing.
- Tutorial, garage, track picker, race, pause, results, trophy and settings.
- 3 laps, 15 balloons, boost charges, rivals, guardrails, auto-recover, autopilot and advanced driving.
- Italian and English UI, voice and App Store metadata; Italian is the default.
- Haptics, safe areas, screen wake lock, reduced motion and VoiceOver labels for controls.
- Game Center achievements and a best-stars leaderboard.
- iCloud progress sync.
- StoreKit non-consumable Full unlock at $2.99 with Restore and Family Sharing.
- App Store assets, TestFlight and release scripts.

### 2.2 Out of scope / non-goals for 1.0

- Multiplayer, online races, race codes and any custom backend.
- Android, web changes, a landscape layout, an iPad-native layout, Mac Catalyst.
- Augmented reality, ARKit sessions or an ARView host.
- Ads, subscriptions, loot boxes, currency, shops, accounts, chat or user-generated content.
- Third-party analytics, crash SDKs or any third-party runtime dependency.
- In-app web views, external links or a PWA install flow.
- Importing web saves or syncing progress with the web game.
- New gameplay rules beyond the explicit deltas in section 3.
- Per-track star records, total-star totals and per-track leaderboards.

### 2.3 1.1 roadmap (not implemented in 1.0)

- Live online races with Game Center friends only.
- Two to four racers, invitation-based; no public matchmaking, no race codes and no custom backend.
- Free for everyone; online is not part of the Full unlock.
- No chat or user-generated content. Balloons are per-racer; karts do not collide.
- The online design is deferred until 1.0 is stable. Nothing in 1.0 may depend on it.

## 3. Product rules

### 3.1 Inherited rules

The iOS app inherits `../docs/SPEC.md` sections 3–12, 14 and 15 with these exceptions:

- No PWA install sheet, service worker, offline banner, boot-recovery card, keyboard hints or landscape overlay.
- Native save, native audio and haptics replace the web equivalents.
- The iOS app uses a single best-star rating per profile, exactly like the web save. It does not add per-track stars.

The shared rules that must not drift:

- Portrait only; the car accelerates itself; no brake, reverse or gear control.
- A race is three laps; five balloons per lap; fifteen per race.
- One star for finishing, two at eight balloons, three at fifteen.
- Stars are best-ever and never decrease.
- Guardrails clamp the car; auto-recover handles stuck or wrong-way; autopilot engages after five idle seconds in assisted mode and disengages on the first steering input.
- Advanced driving replaces the two steering buttons with drag steering and has no autopilot.
- Rivals never block, never take balloons and never make the child lose.
- A five-year-old must be able to play unaided, without reading.
- No ads, external links, analytics, accounts, chat or runtime network requests to a custom service.
- No emoji in UI, art or assets. Plain symbols are allowed.
- Audio and art are bundled; nothing is fetched from a CDN at runtime.

### 3.2 iOS deltas

#### Free tier and Full unlock

- The app is free to download.
- The Free tier is exactly Sunny Town and Bear.
- All other tracks and cars are visible but locked. Snow Town and the polar bear snowplow are locked until purchase.
- Stars earned in the Free tier are saved and carry into the Full unlock.
- Car unlocks by stars are disabled in the iOS app. The web's `carsForStars` progression does not run here. Owning the Full unlock makes all five cars available; without it, only Bear is available. This is a deliberate deviation from the web rules (see `docs/adr/0003-storekit-full-unlock.md`).
- The trophy requires three stars and the Full unlock. A child who reaches three stars in the Free tier sees the trophy once after purchasing.
- The Full unlock is a single non-consumable product: `com.aiu_media.zoomtown.full` at $2.99 (US base price), with Family Sharing enabled.
- The unlock entry lives in Settings and as a static "Full game" card in the garage. The results screen never stops the child with a purchase prompt.
- The price shown in the UI comes from StoreKit's `displayPrice`; it is never hardcoded.
- Restore Purchases is available on the unlock screen and in Settings.
- There is no custom parental gate. The standard StoreKit purchase sheet and Apple's Ask to Buy are the barrier. This is an accepted risk recorded in section 14.

#### Stars, cars and trophy

- `ProfileData.bestStars` is an integer from 0 to 3, exactly as in `../src/lib/save.ts`.
- No per-track star records exist.
- The Game Center leaderboard is `Best stars`, score 0–3. Ties are expected; it is a light social signal, not a competitive ranking.
- The in-game trophy is shown once when `bestStars >= 3` and the Full unlock is owned. `trophySeen` prevents repeats.
- The seven proposed Game Center achievements are listed in section 6.6. They are event-based and never gate play.

#### Online services

- Game Center and iCloud are optional. The app boots and plays with no network and with no Apple account.
- No custom backend, no race codes, no WebSocket relay, no server-side profile.
- Game Center authentication is attempted silently. If it needs UI, the child can ignore it and keep playing; Settings exposes a Game Center row.
- iCloud sync is local-first. The device remains usable if iCloud is unavailable, and no conflict UI is shown to the child.

## 4. iOS-only content

### 4.1 Snow Town

- The sixth track: a snowy toy town, three laps, same width, balloons, guardrails and stars.
- Signature landmarks, proposed: ice arch, chalet, snowman, frozen pond, pine forest, snow banks.
- A distinct cold palette that still matches the toy-town art direction.
- Present in the track picker with its own mini-map; locked in the Free tier.
- Included in the Full unlock.

### 4.2 Polar bear snowplow

- The fifth driver: a white polar bear with a scarf.
- The fifth car: a toy snowplow, cosmetic only; identical speed, acceleration, steering and boost.
- Included in the Full unlock; available immediately after purchase.
- The existing four cars keep their drivers, shapes, colours and personality sounds.

### 4.3 App icon

- New iOS icon: the polar bear driving the snowplow through a snowy toy town.
- Flat toy style, no text, full-bleed 1024 x 1024 source; Apple applies the squircle mask.
- Snow Town also leads the App Store screenshot set.

## 5. Experience

### 5.1 Screen flow

```
Profile picker (star / flower / moon)
  -> Garage (car choice, track choice; locked content marked)
    -> GO
      -> Tutorial (first race only, skippable)
        -> Countdown 3-2-1-GO
          -> Race (3 laps)
            -> Results (stars, balloons, unlock or trophy)
              -> Again | Home
```

Settings, pause, Game Center status, iCloud status and the Full game entry are reachable from the profile screen and the garage. The maximum to driving is three taps: profile, car, GO.

### 5.2 Controls and layout

- Portrait only. No landscape layout.
- Steer left and right buttons at the bottom, boost above them, pause at the top right. The steer buttons accept a press during the countdown and carry it into GO; boost fires on touch-down and is enabled only while racing.
- Touch targets at least 64 pt with forgiving hit areas.
- Drag steering in Advanced mode; 6 px dead zone, 64 px to full lock.
- Safe-area insets for the notch and home indicator.
- Screen wake lock during a race; restore the idle timer on pause and exit.
- Haptics: light on buttons, medium on balloon pickup, soft on bump, success on trophy.

### 5.3 Unlock and restore UX

- The Full game card shows the StoreKit price, a short parent-facing description, Restore Purchases and a Family Sharing note.
- Locked tracks and cars show a lock symbol. Tapping one opens the Full game sheet; the child cannot accidentally purchase without Apple's authentication.
- No child-facing nag after a race.
- After a successful purchase, the garage and track picker refresh without a relaunch.
- After a refund or entitlement loss, paid content locks again; progress and stars stay.

### 5.4 Accessibility and safety

- No reading required for any action; icons, voice and animation carry the flow.
- Never colour-only: cars have silhouette and colour; balloons have shape stripes; stars have fill state.
- Reduced motion disables camera sway, screenshake and confetti travel; functional feedback remains.
- Sound-off is remembered; no audio autoplay before the first tap.
- VoiceOver labels for every button, picker, sheet and HUD control; the race itself remains visual.
- No ads, external links, analytics, accounts, chat or user-generated content.
- Game Center leaderboards show Apple-managed player names; the app itself never displays or collects them.

## 6. Technical architecture

### 6.1 Stack

- Swift 6 language mode with the Swift 6.4 toolchain (Xcode 27.2).
- SwiftUI for all UI; RealityKit with `RealityView` for the 3D scene.
- iOS 18.0 deployment target; iPhone only (`TARGETED_DEVICE_FAMILY = 1`); portrait.
- XcodeGen 2.46 generates `ZoomTown.xcodeproj` from `project.yml`.
- No third-party runtime dependencies.
- Audio via AVAudioEngine; persistence via Codable JSON; sync via `NSUbiquitousKeyValueStore`; services via GameKit and StoreKit 2.
- Bundle id `com.aiu-media.zoomtown`; team `V3YLAFRD23` (confirm before signing).

### 6.2 Modules

```
ZoomTown/
  App/          app entry, route, app model, environment
  Model/        Profile, SaveData, StarRules, Entitlement, Settings, TrackCatalog
  Game/         TrackSpline, TrackGeometry, CarPhysics, RivalAI, BalloonField,
                CameraRig, RaceSession, RacePhase, HUDState
  Render/       RealityScene, MeshBuilder, MaterialPalette, TrackScene,
                CarScene, BalloonScene, EffectsScene, SkyScene
  Audio/        AudioEngine, SampleBank, MusicDucker
  Services/     StoreService, GameCenterService, CloudSaveService, Haptics
  UI/           RootView, ProfilePicker, Garage, TrackPicker, Tutorial,
                RaceHUD, PauseMenu, Results, Trophy, Settings, FullGameView,
                GameCenterView, CloudStatusView
  Design/       Theme, Tokens, L10n, Fredoka font registration
  Resources/    Assets.xcassets, audio, fonts, Info.plist,
                PrivacyInfo.xcprivacy, entitlements
```

### 6.3 Renderer

- One `RealityView` owns the scene. SwiftUI owns menus, HUD and overlays. RealityView is the only render host; there is no ARView or AR session.
- Tracks and scenery are code-built meshes, matching the web's no-external-art rule.
- Static geometry is merged per material into shared `MeshResource` values. Repeated props share meshes and materials. A render spike must measure real draw counts and frame time before the content is expanded.
- No real-time shadows and no post-processing. Use flat/unlit or high-roughness materials, contact-shadow blobs and a sky dome or background colour.
- A `PerspectiveCamera` entity runs the chase camera: about 4.8 m above and 8.5 m behind, 68 degree vertical FOV, 71 during boost, 65 in calm mode. Camera yaw eases with a 0.05 s time constant so steering responds immediately.
- The game loop uses `SceneEvents.Update`; delta is clamped to 50 ms so a backgrounded app cannot teleport the car.
- HUD data is published at about 20 Hz through an `@Observable` `HUDState`; SwiftUI renders the ribbon, balloon dots, lap pips, boost meter, speedometer and pause button.
- Balloon pops and confetti use pooled entities or a particle emitter; if RealityKit authoring is too limited, confetti stays a SwiftUI overlay. The spike decides, and the choice is recorded in the ADR or plan notes.

### 6.4 Game logic port

| Web source                    | iOS responsibility                                           |
| ----------------------------- | ------------------------------------------------------------ |
| `src/lib/game/track.ts`       | `TrackSpline`, `TrackCatalog`, `TrackScene`, `TrackGeometry` |
| `src/lib/game/car.ts`         | `CarPhysics`, `CarScene`                                     |
| `src/lib/game/rivals.ts`      | `RivalAI`                                                    |
| `src/lib/game/balloons.ts`    | `BalloonField`, `BalloonScene`                               |
| `src/lib/game/camera.ts`      | `CameraRig`                                                  |
| `src/lib/game/decorations.ts` | `TrackScene` props                                           |
| `src/lib/game/merge.ts`       | `MeshBuilder` merging                                        |
| `src/lib/game/effects.ts`     | `EffectsScene`                                               |
| `src/lib/game/audio.ts`       | `AudioEngine`, `SampleBank`, `MusicDucker`                   |
| `src/lib/game/rules.ts`       | `StarRules`                                                  |
| `src/lib/save.ts`             | `SaveData`, `SaveStore`                                      |
| `src/lib/i18n.ts`             | `Localizable.xcstrings`, `L10n`                              |
| `src/routes/+page.svelte`     | `AppModel`, `RootView`, `RaceSession`                        |
| `src/lib/components/*`        | SwiftUI screens and HUD                                      |

The port is a translation, not a redesign. Where RealityKit cannot express a web detail, match the behaviour and record the visual delta.

### 6.5 Save and iCloud

`SaveData` is Codable and versioned:

```
SaveData
  version: Int = 1
  profiles: [Profile?]  // exactly 3
  settings: Settings

Profile
  avatar: star | flower | moon
  bestStars: Int 0...3
  selectedCar: CarID
  selectedTrack: TrackID
  tutorialSeen: Bool
  trophySeen: Bool
  updatedAt: Date
```

- The unlocked car list is derived, not persisted: without the Full unlock it is `[bear]`; with it, all five cars.
- Local save: JSON in Application Support, written atomically. Corrupt saves boot fresh; a newer save is read field by field, never wiped.
- Device settings live in UserDefaults: sound, language, reduced motion, advanced driving, music volume, effects volume.
- No web save import.

iCloud uses `NSUbiquitousKeyValueStore` under `zoomtown.save.v1`:

- Merge per profile: highest `bestStars`; union of unlocked cars is irrelevant because the list is derived; `tutorialSeen` and `trophySeen` are ORed; avatar, selected car and selected track come from the newer `updatedAt`.
- Settings stay per device.
- Sync on launch, foreground, after every save and after a purchase.
- If iCloud is unavailable, the local save remains the source of truth; no conflict UI.

### 6.6 Game Center

- Optional authentication; never blocks play.
- Leaderboard `zoomtown.beststars`, score 0–3, formatted as stars.
- Proposed achievements, each reported at the race event and queued in UserDefaults if Game Center is unavailable:
  - `zt.first_race` — finish any race.
  - `zt.eight_balloons` — finish with at least eight balloons.
  - `zt.three_stars` — finish with all fifteen balloons.
  - `zt.snow_day` — finish Snow Town.
  - `zt.snow_perfect` — finish Snow Town with three stars.
  - `zt.snowplow_rider` — finish Snow Town driving the polar bear snowplow.
  - `zt.trophy` — see the trophy.
- Achievements never gate content and never change the save.
- If Game Center is unavailable, the game plays exactly the same; pending achievements retry on a later authenticated launch.

### 6.7 StoreKit

- Product: `com.aiu_media.zoomtown.full`, non-consumable, US base price $2.99, Family Sharing enabled.
- Entitlement comes from `Transaction.currentEntitlements`; no custom receipt server.
- Restore Purchases calls `AppStore.sync()` and re-reads entitlements.
- The Full unlock gates every track except Sunny Town, every car except Bear, and Snow Town.
- A refund or entitlement loss re-locks paid content but preserves stars and flags.
- There is no custom parental gate; the standard StoreKit sheet and Ask to Buy are the barrier.

### 6.8 Audio

- AVAudioEngine with preloaded `AVAudioPlayerNode` buffers for the 37 committed `.m4a` files.
- Music loops; voice ducks music; engine loop follows speed; one-shots for balloons, boost, stars, bumps, rails, UI and countdown.
- No speech synthesis and no runtime fetch. Italian and English voice folders are bundled.
- `AVAudioSession` category `.ambient`, respecting the silent switch and mixing with other audio.
- Audio unlocks on the first user gesture; mute and levels persist.

### 6.9 Localization and art

- Italian default, English second; String Catalog with key parity; no inline `lang ==` branches.
- Fredoka variable font bundled as TTF under the OFL; SF Rounded fallback if the font fails to load.
- Code-built art in the established toy-town style; no external art or textures.
- No emoji; plain symbols only.

### 6.10 Performance and quality bar

- 60 fps on an iPhone 13/15-class device; stable 30 fps fallback; no frame spike over 50 ms on lap one.
- Measure with Instruments on iPhone 16 Pro (iOS 18.5) and iPhone 17 Pro (iOS 26.5); do not assume the web's draw-call budget transfers to RealityKit.
- Cold start under 2 seconds on a mid-range device.
- Memory stays within a comfortable budget for a 2.2 MB asset set plus generated meshes.
- No console errors or unhandled rejections.

### 6.11 Privacy and security

- No analytics, ads, tracking, accounts, chat or user-generated content.
- No custom network service; Game Center, iCloud and StoreKit are Apple services.
- `PrivacyInfo.xcprivacy` declares no tracking and no collected data; required-reason APIs are declared if used.
- `ITSAppUsesNonExemptEncryption = false`; no custom cryptography.
- A privacy policy and support page must be live before submission.

## 7. Commands

Run from `ios/` unless noted:

```sh
# Generate the Xcode project
xcodegen generate

# Unit and UI tests on the current simulator
xcodebuild test \
  -project ZoomTown.xcodeproj \
  -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5'

# iOS 18 floor check
xcodebuild test \
  -project ZoomTown.xcodeproj \
  -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'

# Export bundled audio, font and icon sources from the web repo
./scripts/export-assets.sh

# Print the archive commands without running Xcode
./scripts/archive.sh --dry-run

# Signed Release archive and App Store IPA
./scripts/archive.sh

# Validate App Store metadata
./scripts/validate-metadata.py
```

The web repo keeps using `pnpm`; do not change the web scripts.

## 8. Project structure

```
ios/
  project.yml
  ExportOptions.plist
  SPEC.md
  AGENTS.md
  ZoomTown/
    App/
    Model/
    Game/
    Render/
    Audio/
    Services/
    UI/
    Design/
    Resources/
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
  docs/
    adr/
```

The implementation plan lives at `../docs/superpowers/plans/2026-12-10-zoom-town-ios.md`.

## 9. Code style

- One type per file where practical; small, focused files.
- `@Observable` app and session models; `@MainActor` on UI-facing state.
- Explicit types on public interfaces; avoid force unwraps and `try!` outside tests.
- Swift 6 concurrency; services are protocols with live and fake implementations.
- Naming: `TrackSpline`, `CarPhysics`, `RaceSession`, `HUDState`, `SaveStore`, `StoreService`.
- UI copy only through the String Catalog; Italian and English keys must match.
- Example:

```swift
struct StarRules {
    static let laps = 3
    static let balloonsPerLap = 5
    static let totalBalloons = laps * balloonsPerLap

    static func stars(forBalloons balloons: Int) -> Int {
        if balloons >= totalBalloons { return 3 }
        if balloons >= totalBalloons / 2 { return 2 }
        return 1
    }
}
```

## 10. Testing strategy

### Unit

- Track: closed spline length > 0; sampling at t = 0 and t = 1 agrees; lateral clamp keeps the car within half-width; lap wrap does not double-count.
- Car: acceleration reaches cruise in about one and a half seconds; steering rate eases with speed (3.1 rad/s to 2.8 rad/s); boost lasts two seconds and restores exactly; rail contact reduces target speed; auto-recover returns to the last safe point; autopilot engages after five idle seconds and releases on input; advanced driving has no autopilot and honours the dead zone.
- Rules: 0–7 balloons gives one star, 8–14 gives two, 15 gives three; best stars never decrease; trophy requires three stars and the Full unlock.
- Save: round-trip; corrupt save falls back; newer save preserves known fields; reset only the current profile; selected car falls back to Bear when locked.
- Entitlement: free tier exposes Sunny Town and Bear only; Full unlock exposes six tracks and five cars; restore and refund transition correctly.
- iCloud merge: max stars, OR flags, newer selection wins, settings untouched.
- Game Center: achievement mapping, pending queue, leaderboard score 0–3.
- Localization: Italian and English keys are identical.

### UI

- Boot, profile, garage, GO, countdown, race, results, again.
- Free tier shows five locked tracks and four locked cars; Sunny Town and Bear play.
- Full unlock sheet shows the StoreKit price; purchase unlocks without relaunch; restore works; refund re-locks.
- Settings: sound, music, effects, language, reduced motion, advanced driving, reset profile.
- Tutorial plays once per profile, can be skipped and replayed.
- Pause, restart, home, trophy.
- Rotate to landscape: no landscape layout is presented; the app stays portrait.
- Accessibility labels exist for every control.

### Device and services

- iPhone 17 Pro (iOS 26.5) and iPhone 16 Pro (iOS 18.5); iPhone SE for the small screen.
- iPad compatibility launch: the app runs letterboxed; no iPad layout is promised.
- Game Center sandbox: authenticate, report an achievement, submit a score, sign out and play offline.
- iCloud: two simulators or devices with the same Apple ID; offline edit on one, merge on the other.
- StoreKit test configuration: purchase, restore and refund.
- Instruments: 60 fps, memory and launch time.

## 11. Boundaries

### Always

- Keep the app portrait iPhone and iOS 18.
- Keep the game playable offline without Game Center or iCloud.
- Keep Italian and English in parity.
- Keep all audio and art bundled; no runtime CDN.
- Run unit and UI tests before claiming a task done.
- Verify on the iOS 18 floor as well as the current simulator.
- Keep the web app, web spec and web deploy untouched.

### Ask first

- Adding any third-party dependency or SDK.
- Changing the price, the product id or the Free tier contents.
- Adding a backend, online race, race code or custom account.
- Adding analytics, ads, subscriptions or external links.
- Changing the App Store name, subtitle, category or age rating.
- Changing the shared game rules or the root glossary.

### Never

- Add a WebView, Capacitor, SceneKit or a browser fallback.
- Add landscape, an iPad-native layout or Mac Catalyst.
- Add a custom parental gate or a child-facing purchase nag.
- Add ads, subscriptions, loot boxes, currency or accounts.
- Add third-party analytics or a custom network service in 1.0.
- Ship emoji, external art or runtime-fetched assets.
- Modify `../src`, `../static`, `../docs/SPEC.md`, `../GLOSSARY.md` without an explicit request.

## 12. Success criteria

- The app builds and runs on iPhone 17 Pro (iOS 26.5) and iPhone 16 Pro (iOS 18.5).
- The full flow is playable from profile to three-lap race to results without reading.
- The Free tier exposes exactly Sunny Town and Bear; everything else is locked.
- The Full unlock purchases, restores and survives relaunch; refunds re-lock paid content.
- Game Center and iCloud are optional and never block play.
- Stars never decrease; the trophy appears once at three stars with the Full unlock.
- Italian and English are complete, including voice.
- 60 fps on the target device with a stable fallback.
- No analytics, ads, accounts, custom backend or runtime network.
- Archive and upload scripts produce a signed IPA; App Store metadata validates.
- TestFlight build installs and passes the device checklist.

## 13. App Store checklist

- App record with name `Zoom Town`, subtitle `Toy-town kart racing for kids`.
- Bundle `com.aiu-media.zoomtown`; team `V3YLAFRD23` (confirm).
- Category Games > Racing, secondary Family; age rating 4+.
- Free app with one non-consumable IAP `com.aiu_media.zoomtown.full` at $2.99, Family Sharing on.
- Game Center leaderboard `zoomtown.beststars` and seven achievements created in App Store Connect.
- iCloud capability and `com.apple.developer.game-center` entitlement enabled.
- 1024 px icon, launch screen, iPhone screenshots at 6.9-inch and 6.5-inch, Italian and English metadata.
- Privacy policy URL and support URL live before submission.
- Privacy manifest; export compliance; no tracking.
- TestFlight internal build; review notes explaining the free tier, the single IAP and the optional Game Center/iCloud.
- Trademark check for "Zoom Town" and "Zoom" before submission.
- App Store Connect price and availability set for the intended storefronts.

## 14. Risks and open questions

- **Unit economics:** at $2.99, net revenue is roughly $2.54 per sale under the Small Business Program. Meaningful side income implies thousands of sales; ASO, screenshots and launch marketing carry the plan.
- **No parental gate:** accepted; the standard StoreKit sheet and Ask to Buy are the only barrier. The unlock UI must stay parent-facing and never nag the child.
- **RealityKit port:** the renderer is a rewrite. The render spike must prove frame time and draw counts before content is expanded.
- **Snow Town and icon:** new code-built art, track layout and icon; no external art.
- **Game Center and iCloud:** require capability setup, sandbox testing and graceful offline behavior.
- **Trademark:** "Zoom Town" has no exact US App Store match, but "Zoom" is a famous mark. Legal clearance is outside this spec.
- **1.1 online:** unbuilt; Game Center-only, friends-only, no backend. Do not let 1.0 depend on it.
- **Open logistics:** privacy and support URLs; team id confirmation; final icon; screenshot set; App Store Connect ids; TestFlight.

## 15. Sources of truth

- `../docs/SPEC.md` — web game rules; inherited except where this file says otherwise.
- `../GLOSSARY.md` — shared domain language, including the iOS app terms.
- `../ART-STYLE.md` — palette, shapes and motion.
- `docs/adr/` — iOS architecture decisions.
- `../docs/superpowers/plans/2026-12-10-zoom-town-ios.md` — implementation plan.
