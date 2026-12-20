# Zoom Town — App Store checklist

This is the human-owned release work: App Store Connect, the Apple Developer
portal, TestFlight and a physical iPhone. Everything in `ios/AppStore` and
`ios/scripts` is prepared and validator-checked; never commit API keys, `.p8`
files, Apple ID passwords or App Review contact details to this repository.

The workflow mirrors the SWISH 1.0 release in `swish-3d`: the account holder
works in App Store Connect and the Developer portal from this checklist, and
the build is archived, exported and uploaded with the Xcode signed-in account
(see `ios/scripts/upload.md`). An App Store Connect API key is only a fallback.

## Constants

| Field                 | Value                                                                               |
| --------------------- | ----------------------------------------------------------------------------------- |
| App name              | **Zoom Town**                                                                       |
| Bundle ID             | `com.aiu-media.zoomtown` (note: no `.ios` suffix)                                   |
| SKU                   | `zoomtown-ios-1`                                                                    |
| Version / build       | `1.0.0 (1)`                                                                         |
| Team                  | `V3YLAFRD23` (seller: Doina utale)                                                  |
| Primary language      | **English (U.S.)**; additional store language **Italian**                           |
| App languages         | Italian (default) and English, in parity                                            |
| Price                 | **Free** download, one optional non-consumable at **$2.99** US base                 |
| Categories            | Primary **Games > Racing**; secondary **Family**                                    |
| Age rating            | **4+**                                                                              |
| Availability          | All territories (175 countries or regions)                                          |
| Devices / orientation | iPhone only, portrait only, iOS 18.0+                                               |
| Support URL           | <https://aiu-media.com/zoom-town/support>                                           |
| Privacy URL           | <https://aiu-media.com/zoom-town/privacy>                                           |
| Marketing URL         | Not supplied in the packet (leave empty)                                            |
| Copyright             | `2026 AIU Media`                                                                    |
| In-app purchase       | `com.aiu-media.zoomtown.full` — Full Game, non-consumable, $2.99, Family Sharing on |
| Game Center           | Leaderboard `zoomtown.beststars` + 7 achievements (100 points)                      |
| iCloud                | `NSUbiquitousKeyValueStore` key `zoomtown.save.v1`                                  |
| Release               | **Automatically release this version** after approval                               |

## Prepared artifacts

| Artifact                                                     | Location                                                                                                                           |
| ------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------- |
| Listing copy (EN + IT)                                       | `ios/AppStore/metadata/{en-US,it}/{name,subtitle,keywords,promotional_text,description,release_notes,privacy_url,support_url}.txt` |
| Review notes                                                 | `ios/AppStore/metadata/review_information/notes.txt`                                                                               |
| Machine-readable store facts (app, IAP, Game Center, iCloud) | `ios/AppStore/metadata/app.json`                                                                                                   |
| App icon (1024×1024 RGB, no alpha)                           | `ios/ZoomTown/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` — source `ios/AppStore/icon/zoom-town-icon.svg`       |
| Screenshots — 6.9-inch (1320×2868)                           | `ios/AppStore/screenshots/6.9-inch/{it,en}/` — 7 PNGs per locale                                                                   |
| Screenshots — 6.5-inch (1242×2688)                           | `ios/AppStore/screenshots/6.5-inch/{it,en}/` — 7 PNGs per locale                                                                   |
| Screenshot order                                             | `01-snow-town-garage`, `02-snow-town-race`, `03-sunny-town-race`, `04-results`, `05-trophy`, `06-profiles`, `07-full-game`         |
| Screenshot notes                                             | `ios/AppStore/screenshots/README.md`                                                                                               |
| IAP copy and steps                                           | `ios/AppStore/iap.md`                                                                                                              |
| Game Center copy and steps                                   | `ios/AppStore/game-center.md`                                                                                                      |
| Privacy policy copy                                          | `ios/AppStore/privacy-policy.md` — live at <https://aiu-media.com/zoom-town/privacy>                                               |
| Support copy                                                 | `ios/AppStore/support.md` — live at <https://aiu-media.com/zoom-town/support>                                                      |
| Sandbox purchase evidence record                             | `ios/AppStore/sandbox-evidence.md`                                                                                                 |
| Metadata/asset validator                                     | `python3 ios/scripts/validate-metadata.py`                                                                                         |
| Archive/export script                                        | `ios/scripts/archive.sh` (`--dry-run`, `--build-number N`)                                                                         |
| Upload guide                                                 | `ios/scripts/upload.md`                                                                                                            |
| Developer build/test guide                                   | `ios/README.md`                                                                                                                    |

The privacy and support pages were deployed on 2026-12-20 from the `aiu-media`
site repo as bilingual (English + Italian) pages at the exact URLs above. The
pages are reachable over HTTPS without a redirect and without a login; content
matches `privacy-policy.md` and `support.md`.

## 0. First gate — App ID capabilities and app record

Complete this **before** archiving/uploading. The build uses automatic signing
for team `V3YLAFRD23` with the Game Center and iCloud entitlements; archive or
upload can fail without these.

- [x] Sign in to Xcode → Settings → Accounts with the Apple ID that has App
      Manager/Admin access to team `V3YLAFRD23` (verified by the successful
      2026-12-20 archive/export with automatic signing).
- [x] Apple Developer portal → Certificates, Identifiers & Profiles →
      Identifiers: App ID `com.aiu-media.zoomtown` exists with **Game Center**
      enabled and **iCloud** enabled with the key-value store identifier
      `$(TeamIdentifierPrefix)com.aiu-media.zoomtown` (the app carries
      `com.apple.developer.game-center` and
      `com.apple.developer.ubiquity-kvstore-identifier` in
      `ZoomTown/Resources/ZoomTown.entitlements`; the 2026-12-20 distribution
      profile and exported IPA both carry these entitlements).
- [ ] App Store Connect → My Apps → **+** → New App (skip if the record
      already exists):
  - Platform **iOS**.
  - Name **Zoom Town**.
  - Primary language **English (U.S.)**.
  - Bundle ID **com.aiu-media.zoomtown**.
  - SKU **zoomtown-ios-1**.
  - User access: Full Access.
- [ ] Confirm the app record bundle ID is `com.aiu-media.zoomtown` (not
      `com.aiu-media.zoomtown.ios`).
- [ ] Add **Italian** as an additional store language on the app record.

> Status 2026-12-20: the Xcode upload attempt failed with `App record with
bundle identifier "com.aiu-media.zoomtown" not found on App Store Connect`,
> so the app record has **not** been created yet. Create it above, add Italian,
> then rerun the Path A upload in `ios/scripts/upload.md`.

## 1. Agreements, pricing and availability

App Store Connect → Business and Pricing.

- [ ] **Free Apps Agreement** is active.
- [ ] **Paid Applications Agreement** is active (required to sell the $2.99
      Full game in-app purchase).
- [ ] Tax and banking information required by the account is current.
- [ ] Pricing: **Free** ($0.00 USD base), availability **all territories**
      (175 countries or regions).
- [ ] Distribution: public App Store, iPhone only, portrait.

## 2. App information

App Store Connect → the app → App Information.

- [ ] Name: **Zoom Town**.
- [ ] Subtitle (English U.S.): `Toy-town kart racing for kids`.
- [ ] Subtitle (Italian): `Kart nella città giocattolo`.
- [ ] Category: **Games**, primary subcategory **Racing** (shown as
      **Games > Racing**). Try to set secondary category **Family**.
      Note: the current App Store Connect UI removes Games subcategories from
      the Secondary Category dropdown while Games is selected as Primary (as
      recorded by SWISH 1.0 on 2026-12-17). If **Family** is not offered,
      leave secondary blank and record the limitation here: `__________`.
- [ ] Content rights: answered **No, this app does not contain, show, or
      access third-party content** (original AIU Media code, original art and
      audio; the bundled Fredoka font is OFL-licensed and its licence ships at
      `ZoomTown/Resources/Fonts/OFL.txt`).
- [ ] Age rating: questionnaire completed truthfully → **4+** (no ads,
      gambling, contests, UGC, chat, accounts or unrestricted web access; one
      in-app purchase; no data collection).
- [ ] App Privacy: **Data Not Collected**; **no tracking**; no analytics or
      third-party SDKs. The bundled `PrivacyInfo.xcprivacy` declares
      UserDefaults access reason `CA92.1` only.
- [ ] Privacy Policy URL: <https://aiu-media.com/zoom-town/privacy>.
- [ ] Support URL: <https://aiu-media.com/zoom-town/support>.
- [ ] Export compliance: `ITSAppUsesNonExemptEncryption = false`; build
      metadata shows "App Uses Non-Exempt Encryption: No".
- [ ] Primary language **English (U.S.)** with Italian added; app localizations
      English and Italian only.
- [ ] App Compliance (China mainland): **Security Assessment** → answered
      **No**; **AI Generated or Synthetic Content** → answered **No**; both
      show **Active** (the same declarations were required before adding a
      version for review on SWISH 1.0).

## 3. In-app purchase — Full game

App Store Connect → the app → Monetization → In-App Purchases. Full copy is in
`ios/AppStore/iap.md` and `ios/AppStore/metadata/app.json`.

- [ ] Create one **Non-Consumable**:
  - Product ID: `com.aiu-media.zoomtown.full`
  - Reference name: `Full Game`
  - US base price: **$2.99** (Apple's tier equivalent outside the US)
  - **Family Sharing: On**
  - No subscription, no consumables, no other products.
- [ ] Add localizations:
  - English (U.S.): Display name `Full Game`; Description
    `All six tracks and all five cars, shared with your family.`
  - Italian: Display name `Gioco completo`; Description
    `Tutti e sei i tracciati e tutte e cinque le auto, condivisibili con la famiglia.`
- [ ] Upload the review screenshot of the real Full game sheet:
  - English: `ios/AppStore/screenshots/6.9-inch/en/07-full-game.png`
  - Italian: `ios/AppStore/screenshots/6.9-inch/it/07-full-game.png`
  - (The same shots exist under `6.5-inch/` if App Store Connect asks for
    that slot; never hardcode or fake the price.)
- [ ] Add the purchase to version `1.0.0` (In-App Purchases section) so it is
      submitted with the first build and reviewed together. Status Ready to
      Submit.
- [ ] After TestFlight install, complete `AppStore/sandbox-evidence.md` with a
      sandbox Apple ID: buy, reinstall + Restore Purchases, refund + re-lock,
      and a Family Sharing purchase from a second account. Record the evidence
      and sign-off in that file.

## 4. Game Center and iCloud

App Store Connect → the app → Services → Game Center. Copy is in
`ios/AppStore/game-center.md` and `metadata/app.json`.

### 4a. Leaderboard (1)

- [ ] Create `zoomtown.beststars`: format **Integer**, sort order **High to
      Low**, submission type **Best Score**; scores submitted are 0–3 stars.
      Display name in English (U.S.) and Italian: `Best stars`. No
      friend restriction.

### 4b. Achievements (7, total 100 points)

Create every row with the exact ID, points, English and Italian title and
description below. Hidden = No, Achievable More Than Once = No.

| ID                  | Points | English title — description                                        | Italian title — description                                                    |
| ------------------- | -----: | ------------------------------------------------------------------ | ------------------------------------------------------------------------------ |
| `zt.first_race`     |     10 | First race — Finish your first race.                               | Prima gara — Completa la tua prima gara.                                       |
| `zt.eight_balloons` |     10 | Eight balloons — Finish a race with at least eight balloons.       | Otto palloncini — Completa una gara con almeno otto palloncini.                |
| `zt.three_stars`    |     15 | Three stars — Finish a race with three stars.                      | Tre stelle — Completa una gara con tre stelle.                                 |
| `zt.snow_day`       |     15 | Snow day — Finish Snow Town.                                       | Giorno di neve — Completa Snow Town.                                           |
| `zt.snow_perfect`   |     20 | Snow perfect — Finish Snow Town with three stars.                  | Neve perfetta — Completa Snow Town con tre stelle.                             |
| `zt.snowplow_rider` |     10 | Snowplow rider — Finish Snow Town driving the polar bear snowplow. | Sullo spazzaneve — Completa Snow Town guidando lo spazzaneve dell'orso polare. |
| `zt.trophy`         |     20 | Trophy — See the three-star trophy.                                | Trofeo — Guarda il trofeo delle tre stelle.                                    |

- [ ] Check the portal total: **7 achievements**, **100 points**, and
      **1 leaderboard**.
- [ ] Achievement images: the app ships no achievement art and never loads it
      at runtime. Leave image slots empty unless App Store Connect makes an
      image mandatory; if mandatory, request original generated art first.
- [ ] Enable the **Game Center** checkbox on version `1.0.0` and confirm the
      leaderboard and achievements are attached to the version.
- [ ] Do not change Game Center IDs after release: they are stable and changing
      them orphans player progress.

### 4c. iCloud

- [ ] Enable **iCloud** with the key-value store identifier
      `$(TeamIdentifierPrefix)com.aiu-media.zoomtown` (section 0).
- [ ] After TestFlight install, verify on two devices signed in to the same
      Apple account: highest stars and the newest car/circuit selection merge
      through `zoomtown.save.v1`; device settings stay per device.

## 5. Archive, export and upload (Xcode signed-in account)

Follow `ios/scripts/upload.md`. Gate 0 (section 0) must be complete first.

- [ ] From `ios/`: `xcodegen generate`.
- [x] From `ios/`: `./scripts/archive.sh --dry-run` → validation passed and
      the resolved commands were printed (2026-12-20).
- [x] From `ios/`: `./scripts/archive.sh --build-number 1` →
      `** ARCHIVE SUCCEEDED **` and `** EXPORT SUCCEEDED **`; outputs
      `ios/build/ZoomTown.xcarchive` and `ios/build/export/ZoomTown.ipa`
      (2026-12-20).
- [x] Confirm the IPA is `1.0.0 (1)`, distribution-signed, carries the Game
      Center entitlement and
      `com.apple.developer.ubiquity-kvstore-identifier`, and has
      `get-task-allow=false` (verified 2026-12-20 in `DistributionSummary.plist`
      and `codesign --entitlements`).
- [ ] Upload with Path A in `ios/scripts/upload.md` (Organizer, or
      `xcodebuild -exportArchive` with a temporary `ExportOptions.plist` whose
      `destination` is `upload`, using the signed-in Xcode account) →
      `Uploading "ZoomTown.ipa" is complete.`, `Upload succeeded.`,
      `** EXPORT SUCCEEDED **`.
- [ ] App Store Connect → TestFlight → Build Uploads: wait for the build to
      leave **Processing** and show **Validated**. Check Build SDK, Minimum
      iOS 18.0, Device Family iPhone, localizations, **App Uses Non-Exempt
      Encryption: No**, App Icon included, Game Center and iCloud entitlements.
- [ ] Answer the export compliance question with **No**.
- [ ] Record the delivery date, build status and any delivery UUID in the
      release log below.
- [ ] Fallback only if the Xcode account cannot upload: Path B in
      `ios/scripts/upload.md` (requires the App Store Connect API key id and
      issuer UUID, kept outside the repo), or upload the exported IPA from
      Organizer.

Results recorded for build `1.0.0 (1)` (updated by the release agent):

- Archive/export: **PASS 2026-12-20** — `./scripts/archive.sh --build-number 1`
  produced `ios/build/ZoomTown.xcarchive` and
  `ios/build/export/ZoomTown.ipa` (`1.0.0 (1)`, Apple Distribution,
  `get-task-allow=false`, `beta-reports-active=true`, Game Center and iCloud
  entitlements).
- Upload: **BLOCKED 2026-12-20** — the signed-in Xcode Path A upload
  (`xcodebuild -exportArchive` with `destination=upload`) failed with
  `App record with bundle identifier "com.aiu-media.zoomtown" not found on App
Store Connect.` The archive and IPA remain in `ios/build/`. Create the app
  record (section 0), then rerun the Path A command in
  `ios/scripts/upload.md`.

## 6. TestFlight (internal)

- [ ] App Store Connect → TestFlight → Internal Testing: create an internal
      group (for example **Zoom Town internal**) with automatic distribution
      enabled and add the team admins as internal testers.
- [ ] Distribute build `1.0.0 (1)` to the internal group.
- [ ] Install the build from TestFlight on the physical iPhone (iOS 18+) and
      on the second Apple device signed in to the same Apple account.
- [ ] Complete the device checks in section 7 and `sandbox-evidence.md`, then
      have the account holder sign off for submission.

## 7. Version page — `1.0.0`

App Store Connect → the app → iOS App → `1.0.0`.

- [ ] Paste the listing copy from `ios/AppStore/metadata/en-US/` for English
      (U.S.) and `ios/AppStore/metadata/it/` for Italian:
  - `promotional_text.txt`, `description.txt`, `keywords.txt`,
    `release_notes.txt` (What's New in This Version).
  - `name.txt` and `subtitle.txt` are inherited from App Information.
  - `privacy_url.txt` and `support_url.txt` match section 2.
- [ ] Copyright: `2026 AIU Media`.
- [ ] App Review Information → Notes: paste
      `ios/AppStore/metadata/review_information/notes.txt`.
- [ ] App Review contact: fill with the studio's existing App Review contact
      details used for SWISH / Letter Buckets (entered in App Store Connect
      only, never committed to this repo). **Sign-in required** is unchecked;
      no demo account is needed.
- [ ] Screenshots: upload the 7 PNGs per locale in order (`01-snow-town-garage`
      → `07-full-game`) from `ios/AppStore/screenshots/6.9-inch/en/` for the
      English localization and `6.9-inch/it/` for Italian in the iPhone 6.9-inch
      display slot. If App Store Connect also offers the 6.5-inch slot, upload
      the matching `6.5-inch/{en,it}/` sets.
- [ ] Build: select `1.0.0 (1)`.
- [ ] In-App Purchases: attach `com.aiu-media.zoomtown.full` (section 3).
- [ ] Game Center: enabled on the version with the leaderboard and all seven
      achievements (section 4).
- [ ] Version release: select **Automatically release this version**.
- [ ] Save with no red/yellow warnings; reload and confirm every field,
      media, build and review note persisted.

## 8. TestFlight device smoke test (iPhone and second device)

Reference checklist — the full detail is in `ios/AppStore/README.md` section 7
and `ios/AppStore/sandbox-evidence.md`. Account holder runs these on the
signed TestFlight build.

- [ ] First launch from TestFlight opens in portrait to the profile picker;
      no login or network needed; Airplane Mode still works.
- [ ] Three profile shapes; garage shows free tier Sunny Town + Bear only; Go
      starts a race; first race shows the tutorial; Skip tutorial is available.
- [ ] Full game card and sheet show the real localized `displayPrice`; purchase
      with sandbox account unlocks all six circuits and five cars including
      Snow Town and the polar bear snowplow.
- [ ] Reinstall + Restore Purchases restores the unlock; refund re-locks paid
      content while stars, tutorial flag and trophy flag survive; selection
      falls back to Sunny Town and Bear. Family Sharing purchase checked from a
      second account.
- [ ] Audio starts after the first tap; silent switch mutes the game and mixes
      with other audio; music and effects sliders work; settings persist.
- [ ] Haptics fire on boost, balloon pop and results card.
- [ ] 60 fps during a full three-lap race on the physical iPhone; portrait
      stays locked on every screen.
- [ ] Game Center: signed out the game still plays and saves; signed in, the
      Best stars leaderboard and achievements report; sign out does not change
      progress.
- [ ] iCloud merge between two devices keeps highest stars and newest
      car/circuit selection; settings stay per device.
- [ ] Reduced motion / Calm camera; VoiceOver reads buttons and HUD; tutorial
      navigable; background/foreground during race, purchase and results card;
      Snow Town fits on the smallest supported screen.
- [ ] Store page preview in TestFlight matches name, subtitle, screenshots,
      categories, age rating, privacy label and price.

## 9. Submit for review and monitor

- [ ] All sections above checked; `sandbox-evidence.md` completed and signed
      off by the account holder.
- [ ] Click **Submit for Review** (version `1.0.0`, build `1.0.0 (1)`, IAP
      attached).
- [ ] Confirm the submission shows **Waiting for Review** (or later) and
      record the date/status in the release log.
- [ ] Watch for reviewer questions; answer from `review_notes.txt` and this
      checklist.
- [ ] After approval the version releases automatically; verify section 10.

## 10. After approval — verify the public release

- [ ] `curl -s 'https://itunes.apple.com/lookup?bundleId=com.aiu-media.zoomtown&country=us'`
      returns the app; confirm name **Zoom Town**, seller Doina utale, price
      free, category Games > Racing, iPhone, minimum iOS 18.0, Game Center
      enabled, support and privacy URLs.
- [ ] Open the public App Store product page and confirm screenshots in
      English and Italian, the $2.99 Full game in-app purchase, age rating 4+
      and the Data Not Collected privacy label.
- [ ] Confirm <https://aiu-media.com/zoom-town/privacy> and
      <https://aiu-media.com/zoom-town/support> return 200 in both languages.
- [ ] Add the App Store link to the repo `README.md` and mention it in the
      AIU Media catalog notes only if separately requested.

## 11. Release log

| Date       | Event                                                                                                                                                                                                                                                                                                                                                                                           |
| ---------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | Bilingual (English + Italian) Zoom Town privacy and support pages deployed on `aiu-media.com` at `/zoom-town/privacy` and `/zoom-town/support`; both verified live, HTTP 200, no redirect.                                                                                                                                                                                                      |
| 2026-12-20 | `./scripts/archive.sh --build-number 1` → `** ARCHIVE SUCCEEDED **` / `** EXPORT SUCCEEDED **`; `ios/build/ZoomTown.xcarchive` and `ios/build/export/ZoomTown.ipa` confirmed `1.0.0 (1)`, Apple Distribution, `get-task-allow=false`, `beta-reports-active=true`, Game Center + iCloud entitlements. Fixed `archive.sh` to normalize Xcode's `Zoom Town.ipa` export filename to `ZoomTown.ipa`. |
| 2026-12-20 | Upload via signed-in Xcode (Path A) failed: `App record with bundle identifier "com.aiu-media.zoomtown" not found on App Store Connect.` App record must be created in the portal (section 0) before retrying the upload.                                                                                                                                                                       |
|            |                                                                                                                                                                                                                                                                                                                                                                                                 |

## Rollback / hold rules

- If App Review rejects the build, keep the archive/IPA; fix, raise the build
  number with `./scripts/archive.sh --build-number N`, upload the new build,
  attach it to the version and resubmit.
- If either privacy or support URL stops returning 200, fix and redeploy it
  before submitting.
- In-app purchase product ID `com.aiu-media.zoomtown.full` and all Game Center
  IDs are stable: changing them after release breaks existing purchases or
  player progress.
- If the signed-in Xcode account cannot upload, use the Path B API-key
  fallback in `ios/scripts/upload.md` or upload the exported IPA from
  Organizer.
- Never commit `.p8` keys, key ids, issuer ids, passwords, provisioning
  profiles or App Review contact details.
