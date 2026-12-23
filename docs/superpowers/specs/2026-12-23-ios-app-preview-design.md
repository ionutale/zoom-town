# Zoom Town iOS App Preview design (2026-12-23)

## Context

Zoom Town 1.0.0 (build 3) is Waiting for Review with no App Preview. The App
Store listing carries seven screenshots per language; a portrait App Preview
gives the store page a recording of the real gameplay (garage → GO →
countdown → racing/balloons/boost → three-star finish → trophy → results).
The pipeline mirrors SWISH 1.0: capture the Debug simulator app driven by a
DEBUG-only scenario, then compose captions and audio offline from the app's own
bundled assets.

## Deliverables

- `ios/ZoomTown/App/PreviewScenario.swift` (`#if DEBUG`): scripted garage,
  start, steering, boost, finish, trophy dismissal, timeline + caption cues.
- `ios/ZoomTown/App/DemoLaunch.swift`: `-demo-preview` seed (Snow Town + Polar
  Bear, 2 saved stars, trophy unseen, Full unlock, garage).
- `ios/ZoomTown/UI/RaceView.swift`: DEBUG-only `drive` hook before
  `controls.consumeBoost()`, and a DEBUG-only `dismissTrophy` observer.
- `ios/scripts/capture-previews.sh`: Debug build, iPhone 17 Pro Max / iOS 26.5
  simulator, clean 9:41 status bar, `simctl io recordVideo` capture, timeline
  offsets and duration validation into `ios/build/previews/`.
- `ios/scripts/compose-previews.py`: trim, caption plate render (Fredoka,
  Pillow), offline audio mix, H.264/AAC 30 fps encode, 1320×2868 masters and
  886×1920 upload variants, ffprobe verification, loudness report, raw frame
  continuity check, `*.timeline.json`.
- `ios/AppStore/previews/`: masters, store variants, caption plates, timelines,
  README.
- `ios/scripts/validate-metadata.py`: App Preview stream/dimension/duration
  checks plus caption/timeline consistency; manifest `previews` block.
- `ios/ZoomTownTests/PreviewScenarioTests.swift`: pure-pursuit steering collects
  three balloons on Snow Town with no rail touch and no idle autopilot.

## Scenario timing

0. Warm-up: show the race screen (`startRace()`, a few rendered frames) and
   return to the garage before the timeline starts; the first simulator build
   of the race scene takes a couple of seconds and would otherwise stall the
   transition inside the take. Warm-up is outside the trimmed window.
1. Seed garage, hold ≈2 s (opening caption).
2. `AppModel.startRace()` (same entry as GO); countdown 3-2-1-GO. Each digit's
   wall-clock time is recorded; if simulator stalls on the first race frames,
   `PreviewScenario` catches the countdown timer up to the wall clock so the
   pacing stays 3 s. (Physics step stays clamped at `CarTuning.maxStep`.)
3. Racing, 15.5 s: pure-pursuit steering toward the next balloon's lateral
   offset (6 m lookahead, `steer = 2·v·sin(error)/(Ld·rate)`, clamped ±1, kept
   ≥0.06 magnitude so the 5 s idle autopilot does not engage); boost requested
   0.5 s after the first pop via `RaceControls.requestBoost()`.
4. `session.finishForDemo(balloons: 15)` → real finish path: results card,
   three stars, trophy. Trophy shown at finish; dismissed after 2.4 s via the
   `dismissTrophy` flag; results hold 2.6 s; `preview-timeline.json` written to
   Documents. Delivered takes: 25.94 s EN, 25.83 s IT.

## Captions (EN primary, IT second)

1. TOY-TOWN KART RACING / KART NELLA CITTÀ GIOCATTOLO
2. BIG BUTTONS. NO READING. / PULSANTI GRANDI. SENZA LEGGERE.
3. COLLECT THE BALLOONS / RACCOGLI I PALLONCINI
4. TAP THE BOLT TO BOOST / TOCCA IL FULMINE: TURBO
5. SIX CIRCUITS. FIVE CARS. / SEI CIRCUITI. CINQUE AUTO.
6. NO TIMERS. NO LOSING. / NESSUN TIMER. NESSUNO PERDE.
7. THREE STARS EARN A TROPHY / TRE STELLE, UN TROFEO
8. NO ADS. NO ACCOUNTS. / NIENTE PUBBLICITÀ. NIENTE ACCOUNT.

Plates are flat cream capsules with ink outline, gold bar, ink Fredoka Bold
text (no text shadows), max 86% width, centred at 22% height (clear of the HUD
and bottom controls), 0.18 s fades. Cues are derived from the scenario events.

## Audio

Video-only simulator capture is scored offline from bundled assets at the
app's relative gains (`AudioLevels`, `RaceView`): town-loop music bed 0→end at
−7 dB, engine loop from first countdown digit to finish at −19 dB, countdown
beeps + localized voice at captured digit times, GO beep + voice, pop per
balloon, boost, finish star + trophy sfx + trophy voice. Output AAC stereo
48 kHz, limited at 0.95.

## Output and verification

- Masters: 1320×2868, H.264 High yuv420p, 30 fps CFR, AAC 192 kbps stereo
  48 kHz, 15–30 s, faststart.
- Store variants: 886×1920 (Lanczos scale + centre crop from masters), same
  codecs/duration.
- Composer resamples raw VFR to 30 fps, then trims; rejects wrong
  dimensions/fps/codec, out-of-range durations, overlapping/invalid captions,
  and raw recorder gaps over 0.5 s between the first countdown digit and the
  end (the static garage hold legitimately emits no frames). Capture script
  runs the same gap check.
- Delivered takes: 25.94 s EN / 25.83 s IT, max raw gap 0.17 / 0.18 s, −18.65 /
  −18.72 LUFS integrated, −0.90 / −0.77 dBTP.
- `validate-metadata.py` verifies both variants per language plus caption and
  timeline consistency.
- Visual pass: frames inspected across every caption, countdown, boost, pop,
  trophy and results; no AUTO badge, no text shadows, caption plates inside
  safe margins.

## Upload

App Store Connect's 2026 media manager rejected native 1320×2868 previews for
SWISH 1.0 (dimension-error); the iPhone medium-display slot accepts 886×1920.
Upload the 886×1920 EN file under the English (U.S.) localization first, then
the IT file under Italian, in the version's App Preview slot. Version 1.0.0 is
Waiting for Review, so App Preview editing may be locked until the review
finishes or the submission is managed; confirm the slot state once signed in.
