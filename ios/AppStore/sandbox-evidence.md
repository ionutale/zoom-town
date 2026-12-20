# Signed-sandbox StoreKit evidence

**Status: required release artifact.** The Full unlock is the app's only money
path. It must be exercised on a signed build with a sandbox Apple ID before the
build is attached to version 1.0 or uploaded to TestFlight. Do not submit with
only the automated fake or simulator evidence.

## Why this checklist exists

The live UI tests drive the real StoreKit path:

- `ZoomTownUITests/StoreKitLiveTests` — load the committed product, buy it,
  verify all paid content, reinstall, restore, refund and re-lock, and check the
  child's stars survive.
- `ZoomTownUITests/StoreKitScreenshotTests` — load the real `displayPrice` for
  the Full game sheet.

Both pass on the iOS 18.5 simulator floor. On the iOS 26.4/26.5 simulator they
skip with a recorded reason: `xcodebuild test` from the command line cannot sync
the StoreKit test configuration on that runtime (`SKInternalErrorDomain Code=3`,
FB22237318). The skip is not a pass. The signed-sandbox run below is the release
gate for a current-runtime device.

Automated evidence to attach with this checklist:

```sh
cd ios
xcodegen generate                       # also patches the Test action StoreKit config
xcodebuild test -project ZoomTown.xcodeproj -scheme ZoomTown \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5' \
  -only-testing:ZoomTownUITests/StoreKitLiveTests \
  -only-testing:ZoomTownUITests/StoreKitScreenshotTests
```

Expected: both pass on iOS 18.5. On iOS 26.5 they report
`XCTSkip` with the FB22237318 reason.

## Required setup

- [ ] A signed Release build from the release commit (`xcodegen generate`;
      `./scripts/archive.sh`), installed through TestFlight or Xcode.
- [ ] A sandbox Apple ID signed in to the test iPhone, with the app's IAP
      available in App Store Connect (product `com.aiu_media.zoomtown.full`,
      non-consumable, $2.99 US base, Family Sharing on).
- [ ] A second sandbox account in the same Family Sharing group for the
      Family Sharing check.
- [ ] A clean install first: delete the app, then install the signed build. No
      cached Full entitlement from a previous run.
- [ ] Screen recording enabled and the app build number visible in Settings or
      the TestFlight build page.

Record for each run: commit, build number, device model, iOS version, date,
sandbox account label (never the password), and the StoreKit transaction id
(redact the middle if sharing outside the release ticket).

## 1. Free tier and price

- [ ] On a clean install the garage shows Sunny Town and Bear only; the other
      five tracks and four cars are locked.
- [ ] The Full game card and the Full game sheet show a real localized
      `displayPrice`, not "Price unavailable" and not a hardcoded amount.
- [ ] The Family Sharing note and Restore Purchases are visible.
- [ ] Tapping a locked car or track opens the same sheet; the results screen
      never shows a purchase prompt.

## 2. Purchase

- [ ] Buy the Full game with the sandbox account. Confirm the standard StoreKit
      sheet and complete it.
- [ ] The sheet closes without a relaunch; the garage card disappears.
- [ ] All six circuits and all five cars are selectable, including Snow Town
      and the polar bear snowplow.
- [ ] A profile with three saved stars shows the trophy once after the purchase;
      dismissing it and returning does not show it again.
- [ ] Force-quit and relaunch. The app is still full; the paid car and circuit
      selections persist.

## 3. Restore after reinstall

- [ ] Delete the app, reinstall the same signed build, and sign in to the same
      sandbox Apple ID. If StoreKit resolves the non-consumable immediately,
      the app may be full on launch; that is correct for StoreKit 2.
- [ ] Otherwise open the Full game sheet and tap Restore Purchases. The sheet
      closes and the app becomes full without a relaunch.
- [ ] Also run Restore Purchases from Settings on the full build. It must not
      show an error or lose the Full entitlement.
- [ ] If testing Family Sharing, install on the second account's device and
      confirm the shared purchase unlocks the app.

## 4. Refund and re-lock

Use one of these, in order of preference:

1. **Sandbox refund through Apple** — follow Apple's current "Test refunds"
   instructions for the sandbox account's purchase history. Record the refund
   confirmation. This is the release-grade evidence.
2. **Xcode Run with StoreKit Test on a device** — if Apple's sandbox refund
   path is not available in the test window, run the app from Xcode with
   `ZoomTown.storekit` (Run > Options > StoreKit Configuration), buy, then use
   the StoreKit transaction manager or `SKTestSession.refundTransaction` on the
   same device. Record that this is a StoreKit Test refund, not a production
   refund.

Checks after the refund settles (foreground the app, or relaunch if needed):

- [ ] Paid tracks and cars lock again; the Full game card returns.
- [ ] Stars, tutorial state and the trophy-seen state survive.
- [ ] The saved paid car/track falls back to Bear and Sunny Town.
- [ ] The free tier is still playable and can buy again.

## 5. Release sign-off

- [ ] All boxes above checked; the screen recording and transaction evidence
      are attached to the release ticket.
- [ ] `StoreKitLiveTests` and `StoreKitScreenshotTests` pass on the iOS 18.5
      floor in the same release commit.
- [ ] `./scripts/archive.sh --dry-run`, `./scripts/validate-metadata.py` and the
      icon/screenshot checks pass.
- [ ] Release manager name and date recorded.

This document is the required evidence record for the money path. The signed
archive, TestFlight install, live privacy/support URLs and App Store Connect
setup remain the other manual release blockers in `AppStore/README.md`.
