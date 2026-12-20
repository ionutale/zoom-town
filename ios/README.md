# Zoom Town — native iOS app

Native SwiftUI + RealityKit edition of Zoom Town for iPhone, portrait only,
iOS 18.0 minimum. The web SvelteKit app is untouched and keeps using `pnpm`.

## Prerequisites

- Xcode 27.2
- XcodeGen 2.46 (`brew install xcodegen`)

Debug builds use `CODE_SIGNING_ALLOWED=NO`, so simulator work needs no
signing. Release uses automatic signing with team `V3YLAFRD23` and bundle
`com.aiu-media.zoomtown`.

## Generate and run

```sh
cd ios
xcodegen generate
open ZoomTown.xcodeproj
```

Select an iPhone simulator and run. The scheme is `ZoomTown`; the Xcode
project is generated and not committed, so run `xcodegen generate` after
changing `project.yml` or adding files.

## Test

Primary simulator (iPhone 17 Pro, iOS 26.5):

```sh
cd ios
xcodegen generate
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5'
```

Deployment-floor check (iPhone 16 Pro, iOS 18.5):

```sh
cd ios
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'
```

## Build

Release simulator build without signing:

```sh
cd ios
xcodebuild -project ZoomTown.xcodeproj -scheme ZoomTown \
  -configuration Release -destination 'generic/platform=iOS Simulator' build
```

## Screenshots

Capture the 6.9-inch and 6.5-inch App Store sets (Italian and English) with the
deterministic DEBUG demo surfaces:

```sh
cd ios
./scripts/capture-screenshots.sh
```

Output: `AppStore/screenshots/{6.9-inch,6.5-inch}/{it,en}/`, seven PNGs per
locale. The script uses the stock `iPhone 16 Pro Max` (iOS 18.5) and
`iPhone 11 Pro Max` (iOS 18.5) simulators, creating them on first run when the
runtimes are installed. If a device or runtime is missing it stops with a clear
error; override it with `ZT_DEVICE_69_NAME` / `ZT_DEVICE_65_NAME` and the
matching `*_OS` variables. The seventh shot, the Full game sheet, runs through
`StoreKitScreenshotTests` with `SKTestSession` so the price is the real
StoreKit `displayPrice`; the script extracts the attachment from the xcresult.
See `AppStore/screenshots/README.md` for the file list.

## Archive and export

Signing for App Store distribution requires Xcode signed in to the
`V3YLAFRD23` team and the App ID configured for Game Center and iCloud.

```sh
cd ios
xcodebuild archive -project ZoomTown.xcodeproj -scheme ZoomTown \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath build/ZoomTown.xcarchive

xcodebuild -exportArchive -archivePath build/ZoomTown.xcarchive \
  -exportOptionsPlist ExportOptions.plist -exportPath build/export
```

Outputs live under the gitignored `ios/build/`.

Upload the IPA with the signed-in Xcode account (Organizer or the temporary
`destination=upload` ExportOptions command in `scripts/upload.md`), following
the human-owned portal checklist in `AppStore/CHECKLIST.md`. An App Store
Connect API key is only a fallback. Release signing, the signed archive, the
upload, TestFlight and App Store Connect setup remain the manual steps in
`AppStore/CHECKLIST.md`.

## Layout

```text
ios/
  project.yml        XcodeGen source of truth (app, unit/UI tests, shared scheme)
  ExportOptions.plist
  ZoomTown/
    App/             entry point, route, app model, root view, DEBUG demo hooks
    Model/           Profile, SaveData, Settings, IDs, StarRules, Entitlement
    Game/            spline, physics, rivals, balloons, camera, race session
    Render/          RealityKit scene, mesh builder, cars, balloons, effects
      Content/       five web circuits plus Snow Town
    Audio/           AVAudioEngine, sample bank, music ducker
    Services/        StoreKit, Game Center, iCloud, haptics, idle timer
    UI/              profile picker, garage, race HUD, results, settings
    Design/          tokens, theme, String Catalog lookup, Fredoka
    Resources/       Info.plist, privacy manifest, entitlements, assets
      Audio/         37 bundled m4a clips, IT/EN voice parity
      Fonts/         Fredoka TTF and OFL licence
      Localizable.xcstrings
  ZoomTownTests/     Swift Testing unit tests
  ZoomTownUITests/   XCUITest launch, flow, live StoreKit and screenshot tests
  AppStore/          metadata, screenshots, icon source, release packet, CHECKLIST.md
  scripts/           asset export, icon, screenshots, archive, metadata check
  docs/adr/          iOS architecture decisions
```

`Info.plist` declares `UIAppFonts` with the committed Fredoka TTF; audio,
fonts, the StoreKit configuration and all localizations ship inside the app
bundle. Release signing, the signed archive and TestFlight remain the manual
steps in `AppStore/README.md`.
