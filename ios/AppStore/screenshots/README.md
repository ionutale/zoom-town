# App Store screenshots

Portrait PNG sets for the two required phone sizes. No device frames, no alpha.

| Folder      | Size        | Simulator                                                                                                                                         |
| ----------- | ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| `6.9-inch/` | 1320 x 2868 | iPhone 16 Pro Max, iOS 18.5                                                                                                                       |
| `6.5-inch/` | 1242 x 2688 | iPhone 11 Pro Max, iOS 18.5                                                                                                                       |
| `6.3-inch/` | 1206 x 2622 | Downscaled from the 6.9-inch captures; uploaded 2026-12-20 to the App Store Connect iPhone medium display slot, which rejects 6.9-inch dimensions |

Each size has an Italian (`it/`) and English (`en/`) set of seven PNGs:

1. `01-snow-town-garage.png` — Snow Town and the polar bear snowplow selected in the Full unlock.
2. `02-snow-town-race.png` — Snow Town race HUD, clear of the start gantry.
3. `03-sunny-town-race.png` — the normal Sunny Town race HUD.
4. `04-results.png` — a real three-star finish card.
5. `05-trophy.png` — the one-time three-star trophy over the finish card.
6. `06-profiles.png` — the three-child profile picker.
7. `07-full-game.png` — the Full game sheet with the StoreKit `displayPrice`.

## Regenerate

```sh
cd ios
./scripts/capture-screenshots.sh
```

The script builds a DEBUG app, boots both simulators, sets a clean 9:41 status
bar, launches deterministic demo arguments, strips alpha and validates every
file's exact pixel size. It does not commit raw captures; only the final PNGs
are kept. Race frames wait 11 s so the chase camera has cleared the start
gantry.

Both devices use stock simulator names. On a machine that has the required
runtimes but not the devices, the script creates them on first run:

```sh
xcrun simctl create "iPhone 11 Pro Max" \
  com.apple.CoreSimulator.SimDeviceType.iPhone-11-Pro-Max \
  com.apple.CoreSimulator.SimRuntime.iOS-18-5
xcrun simctl create "iPhone 16 Pro Max" \
  com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro-Max \
  com.apple.CoreSimulator.SimRuntime.iOS-18-5
```

If the runtime or device is missing, the script stops with a clear error rather
than failing silently. Point it at an existing device with
`ZT_DEVICE_69_NAME` / `ZT_DEVICE_65_NAME` and the matching `*_OS` variables.

The demo arguments are compiled out of Release. They seed a save and route to
an existing screen; results and the trophy still come from the real race finish
and recording path. Both capture devices stay on iOS 18.5 because the
iOS 26.4/26.5 simulator cannot load the StoreKit test configuration from an
`xcodebuild` run; the UI suite still runs on iPhone 17 Pro 26.5 and the release
packet carries a signed-sandbox checklist in `AppStore/sandbox-evidence.md`.

## Full game sheet

`simctl launch` has no StoreKit session, so a normal demo launch shows "Price
unavailable". The seventh shot therefore runs through the UI test target:
`StoreKitScreenshotTests` creates an `SKTestSession`, loads the committed
`ZoomTown.storekit` product and captures the sheet with its real
`displayPrice`. The capture script runs the test on each simulator, extracts
the screenshot attachment from the xcresult, strips alpha and applies the same
size check. No hardcoded or unavailable price is ever shipped.

The real purchase, restore-after-reinstall and refund re-lock pass is
`ZoomTownUITests/StoreKitLiveTests`, which runs in the normal UI suite on both
simulators.
