# Full game in-app purchase

Source of truth for the single non-consumable. The product is also configured in
`ZoomTown/Resources/ZoomTown.storekit` for local testing. App Store Connect is
the real store; this file is the copy to paste there.

| Field             | Value                                                            |
| ----------------- | ---------------------------------------------------------------- |
| Product ID        | `com.aiu_media.zoomtown.full`                                    |
| Type              | Non-consumable                                                   |
| Reference name    | `Full Game`                                                      |
| Price             | US base price **$2.99** (Apple's tier equivalent outside the US) |
| Family Sharing    | **On**                                                           |
| Subscription      | None                                                             |
| Review screenshot | Full game sheet, captured from a StoreKit-enabled run            |
| Review notes      | See `metadata/review_information/notes.txt`                      |

## Localizations

### English (U.S.)

Display name: `Full Game`

Description: `All six tracks and all five cars, shared with your family.`

### Italian

Display name: `Gioco completo`

Description: `Tutti e sei i tracciati e tutte e cinque le auto, condivisibili con la famiglia.`

## Behaviour the purchase must keep

- The product unlocks all six circuits and all five cars, including the polar
  bear snowplow. Sunny Town and the Bear stay free.
- The entitlement is read from `Transaction.currentEntitlements`; there is no
  receipt server and no account.
- Restore Purchases calls `AppStore.sync()` and re-reads entitlements.
- A refund or any entitlement loss re-locks paid tracks and cars, falls back to
  Sunny Town and the Bear for the current selection, and preserves stars,
  tutorial flags and the trophy flag.
- There is no custom parental gate. The StoreKit sheet and Ask to Buy are the
  barrier. The Full game card is parent-facing and never nags during play.
- No ads, no subscriptions, no consumables, no currency and no other products.

## App Store Connect steps

1. Open the app record, then **Monetization > In-App Purchases**.
2. Create a **Non-Consumable** with product ID
   `com.aiu_media.zoomtown.full` and reference name `Full Game`.
3. Set the US price to **$2.99**, enable **Family Sharing**, and add the English
   and Italian display name and description above.
4. Upload the review screenshot of the Full game sheet. Do not fake a price: run
   the app from Xcode with the `ZoomTown` scheme and the `ZoomTown.storekit`
   configuration, wait for the real `displayPrice`, then capture it. See
   `AppStore/screenshots/README.md`.
5. Add the purchase to the 1.0 version and submit it with the first build.
6. Test with a sandbox Apple ID: buy, restore, refund, re-lock and Family
   Sharing from a second account. The device checklist is in
   `AppStore/README.md`.
