# Upload Zoom Town to App Store Connect

Uploading is account-holder work. Never commit an API key, `.p8` file, key id or
issuer id to this repository.

> Verified 2026-12-20: `./scripts/archive.sh --build-number 2` produced
> `ios/build/ZoomTown.xcarchive` and `ios/build/export/ZoomTown.ipa`
> (`1.0.0 (2)`, distribution-signed, Game Center + iCloud entitlements), and
> the Path A upload with the signed-in Xcode account succeeded
> (`Uploading "Zoom Town.ipa" is complete.`, `Upload succeeded.`,
> `** EXPORT SUCCEEDED **`). Build `1.0.0 (2)` processed as Ready to Submit,
> was attached to version `1.0.0`, and the app was submitted for review. The
> earlier build 1 upload carried the old hyphenated IAP product ID and is not
> the submitted build.
>
> Build `1.0.0 (3)` (2026-12-21, snappy controls) was archived, exported and
> uploaded the same way (`Upload succeeded.`) and attached to version `1.0.0`
> for the resubmission.

## Path A: Xcode's signed-in account (no API key needed)

This is the path proven by the SWISH and Letter Buckets releases. The Mac must
be signed in to Xcode (Settings > Accounts) with an Apple ID that has App
Manager or Admin access to team `V3YLAFRD23`.

### Before uploading — gate 0

Complete section 0 of `ios/AppStore/CHECKLIST.md`: the App ID
`com.aiu-media.zoomtown` exists with **Game Center** and **iCloud** enabled,
the App Store Connect app record exists (name **Zoom Town: Toy Kart Racing**, iOS, primary
language English (U.S.), bundle id `com.aiu-media.zoomtown`, SKU
`zoomtown-ios-1`), and Xcode is signed in to the team. Upload fails with
`App record with bundle identifier "com.aiu-media.zoomtown" not found on App
Store Connect` until the app record exists.

### Archive and export the IPA

```bash
cd ios
./scripts/archive.sh --dry-run
./scripts/archive.sh --build-number 1
# -> ios/build/ZoomTown.xcarchive
# -> ios/build/export/ZoomTown.ipa
```

`archive.sh` runs `xcodegen generate`, validates the App Store packet,
archives with automatic signing for team `V3YLAFRD23` and exports the
App Store Connect IPA. It stops at the IPA; uploading is a separate step.

### Upload from Xcode Organizer (GUI)

1. Open Xcode > Window > Organizer > Archives.
2. Select the `ZoomTown` archive for version `1.0.0 (2)`.
3. Click **Distribute App** > **App Store Connect** > **Upload**.
4. Keep the default options (upload symbols, manage version and build number
   automatically off) and click **Upload**.
5. Wait for "Uploaded" and the delivery confirmation.

### Command line upload with the same Xcode account

Make a temporary copy of `ExportOptions.plist` with `destination` set to
`upload`, then export/upload the archive with the signed-in account:

```bash
cd ios
TMP_PLIST="$(mktemp -t ZoomTownUploadOptions).plist"
cp ExportOptions.plist "$TMP_PLIST"
plutil -replace destination -string upload "$TMP_PLIST"
mkdir -p build/upload
xcodebuild -exportArchive \
  -archivePath build/ZoomTown.xcarchive \
  -exportOptionsPlist "$TMP_PLIST" \
  -exportPath build/upload \
  -allowProvisioningUpdates
rm -f "$TMP_PLIST"
```

A successful run ends with `Uploading "ZoomTown.ipa" is complete.`,
`Upload succeeded.` and `** EXPORT SUCCEEDED **`. The build then shows as
Processing in App Store Connect → TestFlight → Build Uploads. No API key is
needed for this path.

If Xcode's account cannot upload, upload the exported
`ios/build/export/ZoomTown.ipa` from Organizer or fall through to Path B.

## Path B: App Store Connect API key (fallback)

The key is a human-held secret. Store it outside the repository in altool's
standard lookup directory:

```bash
mkdir -p "$HOME/.appstoreconnect/private_keys"
mv ~/Downloads/AuthKey_<KEY_ID>.p8 \
  "$HOME/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8"
chmod 600 "$HOME/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8"
```

Export the key id and issuer UUID in the shell (use your own values; do not
write them into the repo):

```bash
export ASC_KEY_ID="<KEY_ID>"
export ASC_ISSUER_ID="<ISSUER_UUID>"
```

Validate before uploading:

```bash
xcrun altool --validate-app \
  -f ios/build/export/ZoomTown.ipa \
  -t ios \
  --api-key "$ASC_KEY_ID" \
  --api-issuer "$ASC_ISSUER_ID" \
  --verbose
```

Fix every validation error before uploading. Common causes:

- the bundle id in the IPA is not `com.aiu-media.zoomtown`;
- the version/build already exists for this app record (raise
  `--build-number` and archive again);
- the App Store provisioning profile or Apple Distribution certificate is
  missing (rerun `scripts/archive.sh` so automatic signing can create it);
- the app record does not exist yet, or the App ID lacks the Game Center or
  iCloud capability.

Then upload:

```bash
xcrun altool --upload-app \
  -f ios/build/export/ZoomTown.ipa \
  -t ios \
  --api-key "$ASC_KEY_ID" \
  --api-issuer "$ASC_ISSUER_ID" \
  --verbose
```

The command prints a delivery UUID. Processing usually takes a few minutes; the
build appears under TestFlight and on the version page only after processing
finishes. A non-zero exit or an `ERROR ITMS-...` line is a failure.

## After upload

1. Wait until the build leaves **Processing** and shows **Validated** in App
   Store Connect → TestFlight → Build Uploads. Confirm `App Uses Non-Exempt
Encryption: No`, the app icon is included, minimum iOS 18.0, iPhone only,
   and the Game Center and iCloud entitlements.
2. Answer the export compliance question with **No** (the app declares
   `ITSAppUsesNonExemptEncryption=false` in `Info.plist`).
3. Create/reuse an **Internal Testing** group (for example **Zoom Town
   internal**), add the team admins as internal testers, and distribute the
   build.
4. Install the build from TestFlight on a real iPhone (iOS 18+) and complete
   the device checks in `ios/AppStore/README.md` section 7 and
   `ios/AppStore/sandbox-evidence.md`.
5. Complete the App Store Connect sections in `ios/AppStore/CHECKLIST.md`:
   app information, in-app purchase, Game Center, version page metadata,
   screenshots and build, review information, automatic release.
6. Only after the device pass is signed off, click **Submit for Review**.

## Expected output and failure notes

- Archive: `ios/build/ZoomTown.xcarchive`
- IPA: `ios/build/export/ZoomTown.ipa`
- Upload success: `Uploading "ZoomTown.ipa" is complete.` and
  `Upload succeeded.`
- If the archive fails with a signing or provisioning error, the App ID is
  missing a capability (Game Center or iCloud) or the team has no App Store
  distribution profile. Fix the capability in the developer portal, then rerun
  `./scripts/archive.sh --build-number N`.
- If the upload fails with a version/build error, raise the build number with
  `./scripts/archive.sh --build-number <n>` and archive again.

## Secret hygiene

- `.p8`, `AuthKey_*`, `.env` and `ios/build/` are ignored.
- Never put `ASC_KEY_ID` or `ASC_ISSUER_ID` in `project.yml`, an Xcode scheme,
  `ExportOptions.plist` or a committed shell profile.
- Revoke a leaked key in App Store Connect > Integrations immediately.
