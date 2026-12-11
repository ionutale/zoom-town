# App Store screenshots

Portrait PNG sets for the two required phone sizes. No device frames, no alpha.

| Folder | Size | Simulator |
| --- | --- | --- |
| `6.9-inch/` | 1320 x 2868 | iPhone 17 Pro Max, iOS 26.5 |
| `6.5-inch/` | 1242 x 2688 | iPhone 11 Pro Max, iOS 18.5 |

Each size has an Italian (`it/`) and English (`en/`) set:

1. `01-snow-town-garage.png` — Snow Town and the polar bear snowplow selected in the Full unlock.
2. `02-snow-town-race.png` — Snow Town race HUD.
3. `03-sunny-town-race.png` — the normal Sunny Town race HUD.
4. `04-results.png` — a real three-star finish card.
5. `05-trophy.png` — the one-time three-star trophy over the finish card.
6. `06-profiles.png` — the three-child profile picker.

## Regenerate

```sh
cd ios
./scripts/capture-screenshots.sh
```

The script builds a DEBUG app, boots both simulators, sets a clean 9:41 status
bar, launches deterministic demo arguments, strips alpha and validates every
file's exact pixel size. It does not commit raw captures; only the final PNGs
are kept.

Both devices use stock simulator names. On a machine that has the required
runtimes but not the devices, the script creates them on first run:

```sh
xcrun simctl create "iPhone 11 Pro Max" \
  com.apple.CoreSimulator.SimDeviceType.iPhone-11-Pro-Max \
  com.apple.CoreSimulator.SimRuntime.iOS-18-5
xcrun simctl create "iPhone 17 Pro Max" \
  com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max \
  com.apple.CoreSimulator.SimRuntime.iOS-26-5
```

If the runtime or device is missing, the script stops with a clear error rather
than failing silently. Point it at an existing device with
`ZT_DEVICE_69_NAME` / `ZT_DEVICE_65_NAME` and the matching `*_OS` variables.

The demo arguments are compiled out of Release. They seed a save and route to
an existing screen; results and the trophy still come from the real race finish
and recording path.

## Full game sheet

The Full game sheet is intentionally omitted from this set. StoreKit is wired
to the scheme's Run action only, and the headless demo/test launch has no
product, so the sheet would read "Price unavailable". To capture it, run the
app from Xcode with the `ZoomTown` scheme (Run > Options > StoreKit
Configuration: `ZoomTown.storekit`), wait for the real `displayPrice`, and take
the screenshot from the simulator. Never ship a screenshot with a hardcoded or
unavailable price.

The real StoreKit purchase, restore and refund pass is also a manual run with
that configuration; the UI suite's `StoreScreenshotTests` covers the DEBUG
full-entitlement selection and persistence path instead.
