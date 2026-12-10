# $2.99 non-consumable Full unlock

**Status:** accepted

The web game is free and fully playable. The iOS app is a free download with one non-consumable Full unlock at $2.99 (US base), Family Sharing enabled, rather than paid upfront, ads or a subscription.

**Free tier:** Sunny Town and Bear only. All other tracks and cars are visible but locked, including Snow Town and the polar bear snowplow. Stars earned in the Free tier carry into the Full unlock.

**Unlock rules:** the Full unlock makes all six tracks and all five cars available immediately. Star-based car unlocks are disabled on iOS because the purchase already opens the garage. `bestStars` stays a single 0–3 rating, exactly as in the web save. The in-game trophy needs three stars and the Full unlock. The unlock entry is parent-facing and uses the standard StoreKit sheet; there is no custom parental gate and no child-facing purchase nag. Restore Purchases is required; refunds re-lock paid content but preserve progress.

**Considered and rejected:** paid upfront (worse discovery against a free web game), ads (wrong for ages 5–7), subscription (wrong for a one-time kids game), a custom parental gate (declined by the product owner).

**Consequences:** the car-unlock reward loop is replaced by the purchase, so the trophy becomes the main three-star goal. Unit economics depend on volume at $2.99; the App Store screenshots and Snow Town hook carry the conversion burden. Entitlement checks and Family Sharing must be tested in StoreKit configuration and sandbox.
