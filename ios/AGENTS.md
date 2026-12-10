# Zoom Town iOS rules

These rules apply to `ios/` and take precedence over the root web `AGENTS.md` for the native app. The web app, web spec and web deploy stay untouched.

## Non-negotiables

- **Native SwiftUI + RealityKit.** No WebView, Capacitor, SceneKit or browser fallback.
- **Portrait iPhone only.** iOS 18.0 minimum, `TARGETED_DEVICE_FAMILY = 1`. No landscape layout, no iPad-native layout, no Mac Catalyst.
- **Offline-first.** 1.0 has no custom backend, no multiplayer, no race codes and no WebSocket relay. Game Center and iCloud are optional Apple services; the game is fully playable without either.
- **Free tier is exactly Sunny Town and Bear.** The Full unlock is a $2.99 non-consumable that opens all six tracks, all five cars, Snow Town and the polar bear snowplow. Family Sharing and Restore Purchases are required. No custom parental gate; rely on the standard StoreKit sheet and Ask to Buy.
- **No ads, subscriptions, analytics, third-party SDKs, accounts, chat or user-generated content.**
- **Italian and English in parity**, Italian default. All UI copy lives in the String Catalog; no inline language branches.
- **All art, audio and fonts are bundled.** No runtime CDN, no external art, no speech synthesis. No emoji.
- **Ages 5–7.** A five-year-old must play unaided, without reading, and must never lose. Touch targets at least 64 pt.
- **One best-star rating per profile (0–3).** No per-track stars, no total-star totals, no per-track leaderboards.
- **Swift 6 language mode.** Strict concurrency, `@MainActor` UI state, no force unwraps outside tests, one type per file where practical.
- **The web app is read-only.** Do not modify `../src`, `../static`, `../docs/SPEC.md`, `../GLOSSARY.md` or the web deploy without an explicit request.

## Services

- **StoreKit:** product `com.aiu-media.zoomtown.full`, non-consumable, US base $2.99, Family Sharing on. The UI price comes from `displayPrice`, never hardcoded. Entitlement from `Transaction.currentEntitlements`; no receipt server.
- **Game Center:** leaderboard `zoomtown.beststars` (0–3) and the seven `zt.*` achievements in `SPEC.md` section 6.6. Optional authentication; never block play; queue unsent achievements.
- **iCloud:** `NSUbiquitousKeyValueStore` key `zoomtown.save.v1`, progress only. Device settings stay local. Local-first; no conflict UI.
- **No custom network service in 1.0.**

## Ask first

- Adding any third-party dependency or SDK.
- Changing the price, the product id or the Free tier contents.
- Adding a backend, online race, race code or custom account.
- Adding analytics, ads, subscriptions or external links.
- Changing the App Store name, subtitle, category or age rating.
- Changing shared game rules or the root glossary.

## Never

- Add a WebView, Capacitor, SceneKit or browser fallback.
- Add ARView, an AR session or any augmented-reality host.
- Add landscape, an iPad-native layout or Mac Catalyst.
- Add a custom parental gate or a child-facing purchase nag.
- Add ads, subscriptions, loot boxes, currency or accounts.
- Add third-party analytics or a custom network service in 1.0.
- Ship emoji, external art or runtime-fetched assets.
- Modify the web app to support iOS.

## Sources of truth

- `ios/SPEC.md` — the iOS contract.
- `../GLOSSARY.md` — shared domain language.
- `../docs/SPEC.md` — inherited web game rules.
- `ios/docs/adr/` — architecture decisions.
- `../docs/superpowers/plans/2026-12-10-zoom-town-ios.md` — implementation plan.

## Checks before claiming done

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

The web repo keeps using `pnpm`; the iOS project uses `xcodebuild`.
