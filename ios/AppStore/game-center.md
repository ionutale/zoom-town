# Game Center configuration

The app reports only these ids. They are stable: changing one breaks the
achievement or leaderboard that children have already earned.

Source of truth in code: `ZoomTown/Services/AchievementCatalog.swift`.
Structured copy for validation: `metadata/app.json`.

## Leaderboard

| Field          | Value                                                    |
| -------------- | -------------------------------------------------------- |
| Leaderboard ID | `zoomtown.beststars`                                     |
| Reference name | `Best stars`                                             |
| Score range    | 0 to 3                                                   |
| Format         | Stars (integer, 0–3)                                     |
| Submission     | After each finished race, from the profile's best result |
| Ties           | Expected; this is a light social signal, not a ranking   |

The app has no custom leaderboard screen. Settings opens Apple's Game Center
dashboard.

## Achievements

Seven achievements, 100 points total. Each is reported once at the race event
and queued in `UserDefaults` if Game Center is unavailable.

| ID                  | Points | English title / description                                        | Italian title / description                                                    |
| ------------------- | ------ | ------------------------------------------------------------------ | ------------------------------------------------------------------------------ |
| `zt.first_race`     | 10     | First race — Finish your first race.                               | Prima gara — Completa la tua prima gara.                                       |
| `zt.eight_balloons` | 10     | Eight balloons — Finish a race with at least eight balloons.       | Otto palloncini — Completa una gara con almeno otto palloncini.                |
| `zt.three_stars`    | 15     | Three stars — Finish a race with three stars.                      | Tre stelle — Completa una gara con tre stelle.                                 |
| `zt.snow_day`       | 15     | Snow day — Finish Snow Town.                                       | Giorno di neve — Completa Snow Town.                                           |
| `zt.snow_perfect`   | 20     | Snow perfect — Finish Snow Town with three stars.                  | Neve perfetta — Completa Snow Town con tre stelle.                             |
| `zt.snowplow_rider` | 10     | Snowplow rider — Finish Snow Town driving the polar bear snowplow. | Sullo spazzaneve — Completa Snow Town guidando lo spazzaneve dell'orso polare. |
| `zt.trophy`         | 20     | Trophy — See the three-star trophy.                                | Trofeo — Guarda il trofeo delle tre stelle.                                    |

Achievements never gate content and never change the save. A child can stay
signed out and play the whole game; pending reports retry on a later
authenticated launch.

## App Store Connect steps

1. Enable **Game Center** for the app id `com.aiu-media.zoomtown` in the
   Certificates, Identifiers & Profiles portal, then enable the capability in
   the app record.
2. Create the leaderboard `zoomtown.beststars`: score 0–3, integer, formatted as
   stars, best score, no friends-only restriction.
3. Create the seven achievements with the exact ids, points, titles and
   descriptions above. Localize both English and Italian.
4. Upload the achievement images App Store Connect asks for (512×512 PNG is the
   current maximum-size reference). If a slot accepts no image, leave it empty;
   the app never loads achievement art from a CDN or from the bundle.
5. Enable the **iCloud** capability with the key-value store identifier
   `$(TeamIdentifierPrefix)com.aiu-media.zoomtown`.
6. Verify in the Game Center sandbox: authenticate, finish a race, report one
   achievement, submit a best-stars score, sign out, and play offline. Signing
   out must not change the game or the save.
