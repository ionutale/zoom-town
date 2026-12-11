# Upload the Zoom Town IPA

`./scripts/archive.sh` stops at `ios/build/export/ZoomTown.ipa`. Uploading needs
an App Store Connect API key that is never committed to this repository.

## 1. Create the API key

1. In App Store Connect open **Users and Access > Integrations > App Store
   Connect API**.
2. Create a key with the **App Manager** role. Download the `.p8` file once;
   Apple cannot show it again.
3. Store the key outside the repository, for example in
   `~/.appstoreconnect/private_keys/`. Keep the key id and issuer id in your
   shell environment or password manager.
4. Save the downloaded file as
   `~/.appstoreconnect/private_keys/AuthKey_<key id>.p8`; `altool` looks there
   by default.

Do not add the `.p8`, the key id or the issuer id to git. `AppStore/README.md`
and `validate-metadata.py` both reject a tracked private key.

## 2. Validate and upload with altool

From the repository root:

```bash
export ASC_KEY_ID="<key id>"
export ASC_ISSUER_ID="<issuer id>"

xcrun altool --validate-app \
  -f ios/build/export/ZoomTown.ipa \
  -t ios \
  --api-key "$ASC_KEY_ID" \
  --api-issuer "$ASC_ISSUER_ID" \
  --verbose

xcrun altool --upload-app \
  -f ios/build/export/ZoomTown.ipa \
  -t ios \
  --api-key "$ASC_KEY_ID" \
  --api-issuer "$ASC_ISSUER_ID" \
  --verbose
```

`--api-key` is the key id, not a path. `--api-issuer` is the issuer id from
the same page. A successful upload prints `No errors uploading` and a delivery
UUID; processing usually takes a few minutes.

## 3. Alternative: Transporter

1. Open the **Transporter** app from the Mac App Store.
2. Sign in with an Apple ID that can manage team `V3YLAFRD23`.
3. Drag `ios/build/export/ZoomTown.ipa` into the window and click **Deliver**.
4. Wait for the "Delivered" state; Transporter shows the same processing warning
   as altool.

Transporter does not replace the metadata in `AppStore/metadata`; the listing is
entered in App Store Connect or uploaded separately (see
`AppStore/README.md`).

## 4. Attach the build and use TestFlight

1. In App Store Connect open the Zoom Town app record and wait until the build
   leaves **Processing**.
2. On the 1.0 version page, select the build. Answer the export compliance
   question with **No** for non-exempt encryption; `Info.plist` already sets
   `ITSAppUsesNonExemptEncryption=false`.
3. Add the build to an **Internal Testing** group first. Install it from
   TestFlight on a real iPhone and run the device checklist in
   `AppStore/README.md`.
4. Only after the internal build passes, add external testers or submit for
   review.

## 5. Expected output and failure notes

- Archive: `ios/build/ZoomTown.xcarchive`
- IPA: `ios/build/export/ZoomTown.ipa`
- Upload success: `No errors uploading '<path>'` and a delivery UUID.
- If the upload fails with a signing or provisioning error, the archive itself
  succeeded but the App ID is missing a capability (Game Center or iCloud) or
  the team has no App Store distribution profile. Fix the capability in the
  developer portal, then re-run `./scripts/archive.sh`; do not patch the IPA.
- If the upload fails with a version/build error, increment the build with
  `./scripts/archive.sh --build-number <n>` and archive again.
