# iCloud progress sync through the key-value store

**Status:** accepted

The save is three tiny profiles plus device settings. The game must stay usable offline and must not grow an account system or conflict UI. We chose `NSUbiquitousKeyValueStore` with the local JSON save as the source of truth, rather than CloudKit or a custom backend.

**Merge policy:** per profile slot, take the highest `bestStars`, OR `tutorialSeen` and `trophySeen`, and take avatar, selected car and selected track from the profile with the newer `updatedAt`. Device settings stay local. The unlocked car list is derived from the StoreKit entitlement, not synced.

**Consequences:** no sign-in screen, no server and no conflict dialog. The payload is far below the key-value store limit. A refund or Family Sharing change can re-lock content independently on each device while progress remains. If iCloud is unavailable, the local save simply wins; the game never blocks.
