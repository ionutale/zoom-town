# App Preview videos

Portrait App Preview recordings of the real DEBUG app on the iPhone 17 Pro Max
simulator (1320×2868, iOS 26.5), with caption plates and an offline mix of the
app's own bundled audio. English is the primary listing; Italian is second.

| File | Size | Use |
| --- | --- | --- |
| `iphone-6.9-en.mp4`, `iphone-6.9-it.mp4` | 1320×2868 | Native masters: 30 fps, H.264 High / yuv420p, AAC stereo 48 kHz |
| `iphone-store-886x1920-en.mp4`, `iphone-store-886x1920-it.mp4` | 886×1920 | App Store Connect upload variants for the "iPhone with Dynamic Island (medium display)" slot |
| `iphone-6.9-{en,it}.timeline.json` | — | Provenance: scenario events, caption cues and plates, audio plan, loudness |
| `captions/{en,it}/*.png` | — | Rendered caption plates used by the encoder |

English runs 25.94 s and Italian 25.83 s (the App Store range is 15–30 s).
Exact streams, loudness and the audio plan are recorded in each
`*.timeline.json`.

## Scenario

The capture script launches the Debug build with:

```text
-ui-test-preview -demo-preview -reset-save -demo-lang en   # or it
```

- `-demo-preview` seeds the save: Full unlock, Snow Town and the Polar Bear
  selected, 2 saved stars, trophy unseen, opening on the garage.
- Warm-up before the timeline starts: call `AppModel.startRace()`, wait until
  the race screen has rendered a few frames, then return to the garage. The
  first race scene build takes the simulator a couple of seconds; doing it
  here keeps the garage → race cut immediate inside the recorded take. Nothing
  from warm-up is inside the trimmed window.
- Hold the garage about 2 s (caption 1), then call `AppModel.startRace()` — the
  GO button's own entry point — into the real 3-2-1-GO countdown.
- While racing, `PreviewScenario.drive` runs before each simulation step:
  pure-pursuit steering toward the next balloon's lateral offset (6 m lookahead)
  through `RaceControls.steer`, and taps `RaceControls.requestBoost()` 0.5 s
  after the first balloon. The steering magnitude never drops below 0.06, so
  the 5 s idle autopilot (AUTO) never takes over.
- Balloons pop at about 3 s, 8 s and 15 s of racing. At 15.5 s
  `session.finishForDemo(balloons: 15)` takes the real finish path, which earns
  three stars and the one-time trophy.
- The trophy is dismissed after 2.4 s; the results card holds for 2.6 s
  (caption 8) while the scenario writes `preview-timeline.json` to the app's
  Documents folder.

`PreviewScenario` and its call sites are wrapped in `#if DEBUG`, so Release
builds compile none of it and launches without `-ui-test-preview` run none of
it.

## Captions

| # | English | Italian |
| --- | --- | --- |
| 1 | TOY-TOWN KART RACING | KART NELLA CITTÀ GIOCATTOLO |
| 2 | BIG BUTTONS. NO READING. | PULSANTI GRANDI. SENZA LEGGERE. |
| 3 | COLLECT THE BALLOONS | RACCOGLI I PALLONCINI |
| 4 | TAP THE BOLT TO BOOST | TOCCA IL FULMINE: TURBO |
| 5 | SIX CIRCUITS. FIVE CARS. | SEI CIRCUITI. CINQUE AUTO. |
| 6 | NO TIMERS. NO LOSING. | NESSUN TIMER. NESSUNO PERDE. |
| 7 | THREE STARS EARN A TROPHY | TRE STELLE, UN TROFEO |
| 8 | NO ADS. NO ACCOUNTS. | NIENTE PUBBLICITÀ. NIENTE ACCOUNT. |

`compose-previews.py` renders each cue with Pillow and the app's bundled
Fredoka Bold: ink text on a cream capsule with an ink outline and a gold
accent bar, flat fills only (no text shadows). Plates stay within 86% of the
frame width and sit at 22% of the frame height, clear of the race HUD and the
bottom controls, and fade in/out for 0.18 s. Cue timing comes from the scenario
events: opening over the garage, buttons over the countdown, balloons as racing
starts, boost on the lightning tap, circuits after the boost, no-timers through
the chase, trophy when it appears, and the closing line over the results card.

## Audio mix

`simctl io recordVideo` captures video only. The composer mixes the app's own
bundled assets (nothing generated, downloaded or borrowed) using the same
relative gains as `AudioLevels` and `RaceView`:

| Cue | Source | Time | Gain |
| --- | --- | --- | --- |
| Music bed | `Audio/music/town-loop.m4a` | 0 s to end, 0.5 s / 0.8 s fades | −7 dB (raised from the in-game 0.18 bed so it reads on a phone speaker) |
| Engine loop | `Audio/sfx/engine.m4a` | first countdown digit to finish, looped, 0.15 s / 0.25 s fades | −19 dB |
| Countdown 3, 2, 1 | `Audio/sfx/beep.m4a` + `Audio/voice/<lang>/count_{3,2,1}.m4a` | captured wall-clock time of each digit | beep 0.6×0.55, voice 1.0 |
| GO | `Audio/sfx/beep.m4a` + `Audio/voice/<lang>/go.m4a` | first racing frame | beep 0.6×0.8, voice 1.0 |
| Balloon pops (×3) | `Audio/sfx/pop.m4a` | captured pop events | 0.6×0.9 |
| Boost | `Audio/sfx/boost.m4a` | captured boost event | 0.6×0.85 |
| Finish | `Audio/sfx/star.m4a`, `Audio/sfx/trophy.m4a`, `Audio/voice/<lang>/trophy.m4a` | finish event | 0.6×0.9, 0.6×0.9, voice 1.0 |

The scenario records the wall-clock time of each countdown digit (and catches
the countdown up to the wall clock if the first race frames stall), so the
beeps and voice lines land on the frames that display the matching digit.
`compose-previews.py` limits the summed mix at 0.95 and refuses a take whose
length, dimensions, codec, frame rate or audio layout break the deliverable
specs.

## Regenerate

```sh
cd ios
./scripts/capture-previews.sh              # build Debug, record EN and IT
# ./scripts/capture-previews.sh --lang en  # or one language / --no-build
python3 scripts/compose-previews.py        # trim, captions, audio, encode, validate
./scripts/validate-metadata.py
```

Raw recordings and manifests land in `ios/build/previews/` (ignored, never
committed). `compose-previews.py` writes the masters, the 886×1920 store
variants, `*.timeline.json` and the caption plates into this folder.

`simctl io recordVideo` writes variable-frame-rate footage, pauses while the
garage is static, and stalls when the host is heavily loaded; a stalled segment
becomes a run of frozen frames in the 30 fps output. The composer resamples the
whole raw take to 30 fps first (so the static garage hold becomes a proper hold
frame), then trims to the scenario window, and measures raw frame timestamps
from the first countdown digit to the end. It refuses a take with a gap over
0.5 s in that span, and the capture script runs the same check before it
reports success; retake when the host is quiet. The capture script also rejects
a timeline with missing events or an offset/duration outside the expected
range.

## App Store Connect

Upload `iphone-store-886x1920-en.mp4` for English (U.S.) and
`iphone-store-886x1920-it.mp4` for Italian in the App Preview slot of the
iPhone version page. The 886×1920 variants exist because App Store Connect's
2026 media manager rejected native 1320×2868 previews for SWISH 1.0 with
`File dimensions are invalid`; the 1320×2868 files here remain the design
masters and are not upload candidates unless the portal asks for them.

On 2026-12-23 version 1.0.0 was **Waiting for Review** and the media manager
was read-only (drop zones disabled, no App Preview upload control), so the
upload is pending the review outcome: add the two files once the version page
allows media edits again.
