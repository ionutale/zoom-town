# Zoom Town App Store packet

Everything in this folder is the repo-side release packet for **Zoom Town**
(`com.aiu-media.zoomtown`, team `V3YLAFRD23`). Uploading and App Store Connect
setup are human steps; no credentials, signing profiles or API keys belong here.

```text
AppStore/
  README.md                 this release-packet reference
  CHECKLIST.md              full human-owned App Store Connect / TestFlight checklist
  metadata/
    app.json                machine-readable app, store, IAP and Game Center fields
    en-US/                  deliver-compatible listing fields
    it/                     deliver-compatible listing fields
    review_information/notes.txt   deliver review notes (not per locale)
  icon/zoom-town-icon.svg   icon source (rendered by scripts/generate-app-icon.sh)
  screenshots/              6.9-inch, 6.5-inch and 6.3-inch sets, IT and EN
  previews/                 App Preview masters and 886×1920 upload variants, IT and EN, with caption plates and timelines
  iap.md                    Full game product copy and manual setup
  game-center.md            best-stars leaderboard and seven achievements
  sandbox-evidence.md       required signed-sandbox purchase/restore/refund record
  privacy-policy.md         content for https://aiu-media.com/zoom-town/privacy
  support.md                content for https://aiu-media.com/zoom-town/support
```

The step-by-step, copy-paste portal checklist is
[`CHECKLIST.md`](CHECKLIST.md); it follows the SWISH 1.0 release workflow.

## Release identity

| Field                     | Value                                                                                            |
| ------------------------- | ------------------------------------------------------------------------------------------------ |
| App Store name            | `Zoom Town: Toy Kart Racing` (EN) / `Zoom Town: Gare di Kart` (IT); home-screen name `Zoom Town` |
| Subtitle                  | `Toy-town kart racing for kids` (EN) / `Kart nella città giocattolo` (IT)                        |
| Bundle ID                 | `com.aiu-media.zoomtown`                                                                         |
| Team                      | `V3YLAFRD23` (confirm the signed-in Apple ID can manage it)                                      |
| Version / build           | `1.0.0` / `1`                                                                                    |
| Platform                  | iPhone, iOS 18.0+, portrait only                                                                 |
| Price                     | Free download, one optional non-consumable at **$2.99**                                          |
| Categories                | Games > Racing, secondary Family                                                                 |
| Age rating                | 4+                                                                                               |
| Languages                 | English (U.S.) and Italian                                                                       |
| Privacy label             | Data Not Collected                                                                               |
| Analytics / ads / backend | None                                                                                             |

The icon is a full-bleed 1024×1024 RGB PNG with no alpha, no text and no rounded
corners: `ZoomTown/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`.
The editable source is `AppStore/icon/zoom-town-icon.svg`; regenerate the PNG
with `./scripts/generate-app-icon.sh` after changing it.

## Local checks

Run from `ios/`:

```bash
xcodegen generate
./scripts/generate-app-icon.sh --check
./scripts/validate-metadata.py
./scripts/archive.sh --dry-run
```

Expected:

- The icon check prints `OK: ... matches the SVG source`. It needs
  `rsvg-convert` and ImageMagick only when regenerating or checking the icon;
  the committed PNG is enough to build the app.
- The validator prints one row per locale and ends with
  `OK: metadata, store manifest, ids, icon and screenshots pass`, then
  `OK: 4 App Previews pass (EN/IT masters 1320x2868 + store variants 886x1920)`.
- The archive dry run prints the resolved team, bundle, archive, export and IPA
  paths plus the exact `xcodebuild archive` and `xcodebuild -exportArchive`
  commands, and says `Dry run: no Xcode archive or export commands were executed.`

The validator is offline by design: it checks that the URLs are https and that
they match `metadata/app.json`, but it cannot prove they are live. **The privacy
and support pages must be live before submission.**

## 1. Create the App Store Connect app record

1. Confirm the team and app id. The current team in `project.yml` and
   `ExportOptions.plist` is `V3YLAFRD23`; this is the one open logistics item in
   `SPEC.md` section 14. A team change touches: `project.yml`,
   `ExportOptions.plist`, `metadata/app.json`, the `TEAM_ID` constant in
   `scripts/validate-metadata.py`, the `TEAM_ID` default in `scripts/archive.sh`
   and this table. A version change also touches `MARKETING_VERSION`,
   `CURRENT_PROJECT_VERSION`, `metadata/app.json` and the `VERSION` / `BUILD`
   constants in the validator.
2. In App Store Connect create a new iOS app:
   - Name: `Zoom Town`
   - Primary language: English (U.S.)
   - Bundle ID: `com.aiu-media.zoomtown`
   - SKU: `zoomtown-ios-1`
   - User access: full access for the release manager
3. Add Italian as an additional store language.
4. Set the category **Games > Racing** and the secondary category **Family**.
5. Complete the age rating questionnaire for **4+**. The app has no violence,
   gambling, contests, user-generated content, chat, ads or unrestricted web
   access. It has one in-app purchase.
6. Set the price to **Free** and the availability to the intended storefronts.
   The US base price of the in-app purchase is **$2.99**.
7. Set the App Store Connect **Copyright** field to `2026 AIU Media` (or the
   legal entity that owns the app) and answer **Content Rights** with "The app
   contains no third-party content; AIU Media owns all rights." The app bundles
   only original code-built art, original voice/SFX and the OFL-licensed
   Fredoka font (`ZoomTown/Resources/Fonts/OFL.txt`). These are App Store
   Connect fields, not repo metadata; re-check them on every new app record.

## 2. Host the privacy and support pages

The metadata points at:

- Privacy: <https://aiu-media.com/zoom-town/privacy>
- Support: <https://aiu-media.com/zoom-town/support>

Both pages are live in the `aiu-media` site repo as bilingual (English +
Italian) pages and were verified returning 200 on 2026-12-20. The page copy is
kept in sync with `privacy-policy.md` and `support.md` from this packet. The
support page keeps the studio's existing contact form at
<https://aiu-media.com/en/#contact> (Italian at
<https://aiu-media.com/it/#contact>); there is no public email address. Do not
change the web app from this repository; hosting is a separate site change.

Check both URLs in a private browser window, on a phone, without a login:

- no redirect to the game or the App Store;
- the effective date is visible on the privacy page;
- the support page names Zoom Town and the Full game price;
- no tracking cookies or third-party embeds are added by the host.

## 3. In-app purchase and Family Sharing

Follow `iap.md`. In short:

- Product ID `com.aiu_media.zoomtown.full`, non-consumable, reference name
  `Full Game`, US price **$2.99**, **Family Sharing on**.
- English and Italian display name and description are in `iap.md` and
  `metadata/app.json`.
- Upload a review screenshot of the real Full game sheet. `./scripts/capture-screenshots.sh`
  writes `screenshots/{6.9-inch,6.5-inch}/{it,en}/07-full-game.png` with the
  StoreKit `displayPrice` from `SKTestSession`; never use a hardcoded or
  unavailable price. See `screenshots/README.md`.
- Attach the purchase to version 1.0 and submit it with the build.
- Test with a sandbox Apple ID: buy, restore, refund, re-lock, and a Family
  Sharing purchase from a second account.

## 4. Game Center and iCloud capabilities

Follow `game-center.md`. Before archiving, the App ID in the developer portal
must have:

- **Game Center** enabled, with leaderboard `zoomtown.beststars` (score 0–3)
  and the seven `zt.*` achievements;
- **iCloud** enabled with the key-value store identifier
  `$(TeamIdentifierPrefix)com.aiu-media.zoomtown`.

The app already carries `com.apple.developer.game-center` and the
`com.apple.developer.ubiquity-kvstore-identifier` entitlement. Missing portal
capabilities fail the signed archive or the upload; they cannot be fixed in the
repo alone.

## 5. Metadata and screenshots

The listing copy lives in `metadata/{en-US,it}/` and is fastlane-deliver
compatible. `metadata/app.json` is the structured source for the app record,
categories, IAP, Game Center, iCloud and screenshot slots.

If you use fastlane, point `deliver` at this folder and skip the binary and the
screenshots that are uploaded by hand:

```bash
fastlane deliver --app_identifier com.aiu-media.zoomtown \
  --metadata_path ios/AppStore/metadata \
  --skip_binary_upload --skip_screenshots \
  --api_key_path "$ASC_API_KEY_JSON"
```

Screenshots are in `screenshots/6.9-inch/` (1320×2868, iPhone 16 Pro Max, iOS
18.5) and `screenshots/6.5-inch/` (1242×2688, iPhone 11 Pro Max, iOS 18.5), each
with `it/` and `en/` sets of seven PNGs. They contain no alpha, no device frame
and no marketing text. The seventh shot is the Full game sheet with the live
StoreKit `displayPrice`; it is produced by `StoreKitScreenshotTests` inside the
capture script, not by a manual Xcode run. Upload the matching set for each
store language; see `screenshots/README.md` for the shot list and regeneration
command.

App Previews live in `previews/`: `iphone-6.9-{en,it}.mp4` are native
1320×2868 masters and `iphone-store-886x1920-{en,it}.mp4` are the 886×1920
upload variants for the App Store Connect "iPhone with Dynamic Island (medium
display)" slot. Each language has a `previews/captions/<lang>/` plate set and a
`previews/iphone-6.9-<lang>.timeline.json` with its scenario events, caption
cues, audio plan and loudness. The videos are recorded from the real Debug app
driven by the `#if DEBUG` `PreviewScenario` launch arguments
(`-ui-test-preview -demo-preview`), then composed with caption plates and an
offline mix of the app's bundled music, voice lines and effects. Regenerate
with `./scripts/capture-previews.sh` and
`python3 scripts/compose-previews.py`; see `previews/README.md` for the
scenario, caption copy and audio gains.

## 6. Archive and upload

Prerequisites: Xcode 27.2, XcodeGen 2.46, a signed-in Apple ID that can manage
`V3YLAFRD23`, and the App ID capabilities above.

```bash
cd ios
xcodegen generate
./scripts/archive.sh --dry-run
./scripts/archive.sh
```

Expected outputs:

- `build/ZoomTown.xcarchive` — signed Release archive.
- `build/export/ZoomTown.ipa` — App Store Connect IPA.
- `Done: .../build/export/ZoomTown.ipa` at the end of the script.

The script validates the team, bundle id, audio/font/localization assets,
App Store packet and export options before running Xcode. It runs
`xcodegen generate`, archives, exports and stops at the IPA. Keep `ios/build/`
out of git.

If the archive stops with `No Accounts`, sign in to Xcode with the team that
owns `V3YLAFRD23`. If it stops because the provisioning profile does not include
Game Center or iCloud, enable those capabilities on the App ID and let automatic
signing create a new profile. Both are release-account problems, not code
failures; the dry run still passes without them.

The upload flow mirrors the verified SWISH 1.0 release (`swish-3d`): archive
and export the IPA locally, then upload it with the signed-in Xcode account
(Path A in `ios/scripts/upload.md`). An App Store Connect API key is only a
fallback. The full human-owned portal checklist is in `CHECKLIST.md`.

Upload the IPA with the signed-in Xcode account path in `scripts/upload.md`, or
with the Transporter app. Wait for processing, answer the export compliance
question with **No** (the app declares `ITSAppUsesNonExemptEncryption=false`),
and attach the build to version 1.0.

## 7. TestFlight and device pass

Install the build from TestFlight on a real iPhone. This step cannot be done in
the simulator or in the repository, and it is required before submission.

Use a current iPhone on iOS 18 or later and a second device signed in to the same
Apple account for the iCloud merge check.

- [ ] Portrait lock: rotate the phone in every screen; the layout stays upright.
- [ ] First tap unlocks audio; the title music and engine loop start.
- [ ] The silent switch mutes the game and other audio keeps playing.
- [ ] Haptics fire on boost, balloon pop and the results card.
- [ ] 60 fps during a full three-lap race; no visible stutter or frame spike.
- [ ] Buy the Full game with a sandbox account; all six tracks and five cars
      unlock, including Snow Town and the polar bear snowplow.
- [ ] Restore Purchases on a clean install; the unlock returns.
- [ ] Refund the purchase in the sandbox; paid content re-locks, stars and flags
      survive, and the current selection falls back to Sunny Town and the Bear.
- [ ] Game Center sign-in shows the Best stars leaderboard and achievements;
      sign out and the game still plays and saves.
- [ ] iCloud merge between two devices keeps the highest stars and the newest
      car/circuit selection; settings stay per device.
- [ ] Reduced motion / Calm camera removes sway, confetti travel and orbiting
      stars.
- [ ] VoiceOver reads every button and HUD value; the tutorial is navigable.
- [ ] Background and foreground during a race, a purchase and a results card;
      no crash and no lost save.
- [ ] Snow Town on the smallest supported screen: HUD and controls fit inside
      the safe area.

Also check the store page itself in TestFlight's App Store preview: name,
subtitle, screenshots, category, age rating, privacy label and price all match
this packet.

## 8. Submit for review

Follow [`CHECKLIST.md`](CHECKLIST.md) for every App Store Connect field and
checkbox.

- [ ] Build attached to version 1.0; export compliance answered.
- [ ] `sandbox-evidence.md` completed on a signed build with a sandbox account:
      buy, reinstall, restore, refund, re-lock and stars preserved.
- [ ] Privacy policy and support URLs live and load.
- [ ] Privacy label = Data Not Collected; no tracking.
- [ ] IAP attached, Family Sharing on, review screenshot uploaded.
- [ ] Seven achievements and the leaderboard created and localized.
- [ ] Review notes from `metadata/review_information/notes.txt` pasted in (the
      `deliver`-compatible path).
- [ ] Copyright and Content Rights set in App Store Connect (section 1 step 7).
- [ ] App Review contact details filled in App Store Connect (not in this repo).
- [ ] Trademark check for "Zoom Town" and "Zoom" completed outside this repo.
- [ ] No `.p8`, key id, issuer id, password or provisioning profile tracked.

## 9. Final repo checks

```bash
cd ios
./scripts/generate-app-icon.sh --check
./scripts/validate-metadata.py
./scripts/archive.sh --dry-run
```

The release is ready to submit only when these pass, the signed archive and IPA
exist, a TestFlight build has passed section 7, and the two URLs are live.
