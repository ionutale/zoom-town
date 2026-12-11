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

Output: `AppStore/screenshots/{6.9-inch,6.5-inch}/{it,en}/`. The script uses the
stock `iPhone 17 Pro Max` (iOS 26.5) and `iPhone 11 Pro Max` (iOS 18.5)
simulators, creating them on first run when the runtimes are installed. If a
device or runtime is missing it stops with a clear error; override it with
`ZT_DEVICE_69_NAME` / `ZT_DEVICE_65_NAME` and the matching `*_OS` variables.
See `AppStore/screenshots/README.md` for the file list and the manual StoreKit
step for the Full game sheet. XcodeGen wires `ZoomTown.storekit` to the Run
action only, so a purchase/restore/refund pass uses Xcode's Run action, not the
headless test action.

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

## Layout

```text
ios/
  project.yml        XcodeGen source of truth
  ExportOptions.plist
  ZoomTown/
    App/             entry point, route, app model, root view
    Design/          Tokens (web palette) and Theme (semantic styles)
    Resources/       Info.plist, privacy manifest, entitlements, assets
      Audio/         bundled clips (Task 11)
      Fonts/         Fredoka TTF (Task 11)
  ZoomTownTests/     Swift Testing unit tests
  ZoomTownUITests/   XCUITest launch and flow tests
```

The audio folder and font folder are placeholders until Task 11. `UIAppFonts`
is intentionally absent until the Fredoka TTF is committed.
