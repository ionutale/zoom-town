# Zoom Town iOS — snappy assisted controls

**Date:** 2026-12-21
**Status:** Proposed
**Scope:** iOS app only (`ios/`). The web app and its physics stay untouched.

## Why

Feedback on the TestFlight build `1.0.0 (2)`: the assisted steer buttons "react
late". Measured in the simulator (iOS 26.5 and iOS 27.2): touch-down reaches
`HoldSteerButton.press` and the next physics tick in under 1 ms, so the touch
path is not the problem. Three real causes of the felt delay:

1. The steer buttons are disabled during the 3-2-1 countdown. A press-and-hold
   started during the countdown produces no gesture event at all, so at GO the
   car does not steer until the child lifts and presses again.
2. Visible turn-in ramps up slowly: camera yaw eases with a 0.18 s time
   constant; the car turns at 1.6 rad/s at cruise (a 7.2 m turning radius) and
   accelerates at 6 m/s² (1.9 s to cruise).
3. Boost fires on touch-up (a SwiftUI `Button` action), not on touch-down.

## Approaches considered

- **A. Quick-response tuning (chosen):** sharper steering, near-instant camera
  yaw, quicker launch, boost on touch-down, countdown presses carry into GO.
  Keeps the same two buttons, binary full-lock steering and heading model.
- **B. A + auto-straighten on release:** crisper lane nudges, but it feels
  more "on rails" and changes the driving model. Rejected for now.
- **C. Direct lane-change steering:** largest rewrite and the farthest from the
  existing physics. Rejected.

## Design (A)

- **`CarTuning` (`ios/ZoomTown/Game/CarPhysics.swift`):**
  - `steerLow` 2.2 → **3.1 rad/s**, `steerHigh` 1.6 → **2.8 rad/s**. Turn
    radius at cruise drops from 7.2 m to 4.1 m; a 45° turn takes 0.28 s instead
    of 0.49 s.
  - `acceleration` 6 → **8 m/s²** (0 → cruise in 1.44 s instead of 1.9 s).
  - The steering rate is shared with Advanced drag steering, so Advanced also
    turns sharper; its dead zone and input mapping are unchanged. Cruise speed,
    boost, guardrails, autopilot and recovery are unchanged.
- **`CameraRig.yawEaseSeconds`:** 0.18 → **0.05 s** so the chase camera catches
  the car's new heading quickly. Offsets, FOV and calm mode are unchanged.
- **Controls (`ControlPad`, `RaceView`):**
  - Boost fires once on touch-down using a `DragGesture(minimumDistance: 0)`
    on the bolt view. It stays an accessible button (`hud.boost`, `.isButton`
    trait, an accessibility action for VoiceOver, the same label and value) and
    sends at most one request per press.
  - `ControlPad` takes `steerEnabled` and `boostEnabled`. Steering is active
    during `.countdown` as well as `.racing`: a steer press held during the
    countdown sets `controls.steer`, and the same `CarInput` applies on the
    first racing frame (the physics already ignores input during the
    countdown). Boost stays `.racing` only, because a race starts with zero
    boost charges so a countdown boost tap could never fire.
  - Steering is released when `steerEnabled` becomes false (pause, finish,
    exit); haptics are unchanged.
- **Docs:** update the camera and acceleration wording in `ios/SPEC.md`, and
  note in `CarPhysics.swift` that the assisted tuning is deliberately snappier
  than the web.

## Tests

- `CarPhysicsTests`: update the tuning assertions for acceleration and steering
  rates; add a test that a 0.25 s full-lock steer at cruise turns at least
  0.65 rad, and that launch reaches cruise within 1.5 s.
- `CameraRigTests`: yaw ease uses the 0.05 s time constant (`1 - exp(-1)` at
  delta 0.05); a zero step is still a no-op.
- `RaceSessionTests`: input held during the countdown (steer −1 and boost)
  leaves the pose frozen during the countdown and applies both on the first
  racing frame.
- `ZoomTownUITests`: a DEBUG-only accessibility probe (`hud.debugProbe`,
  compiled out of Release) exposes `steer` and `lateral`. A test holds
  `hud.steerLeft` from the countdown through GO and asserts the car has moved
  sideways past the rail threshold, proving the press carried into the race. A
  boost test waits for the first charge, taps `hud.boost`, and asserts the
  charge value drops by one. The existing HUD, flow and accessibility suites
  keep passing.
- The temporary `SteerLatencyProbeTests` and DEBUG NSLog lines used for the
  investigation are removed once verified.

## Out of scope

- Advanced drag steering feel/mapping (it only shares the new turn rate).
- The web app, physics parity with the web, game rules, countdown duration,
  autopilot timing.

## Left to the builder

- Confirm the new tuning feels right in the simulator; `steerHigh`/`steerLow`
  live in one place (`CarTuning`) if 2.8 rad/s needs a nudge.
