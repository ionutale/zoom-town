import Foundation
import Observation

/// The outcome of one finished race.
///
/// `trophy` is true only when this race was the one that showed the trophy: it
/// needs three stars, the Full unlock and a profile that has not seen it yet.
/// `recorded` is false when the requested profile slot is empty or invalid, so
/// the caller can distinguish "written" from "nothing to write".
struct RaceResult: Equatable, Sendable {
    let stars: Int
    let balloons: Int
    let trophy: Bool
    let recorded: Bool
}

/// Owns one race: car physics, rivals, balloons, phases, laps and the result.
///
/// The session is the only writer of its simulation types. The renderer reads
/// `carState`, `rivals`, `visibleBalloons` and `hud`; the UI drives `input` and
/// the phase commands. Nothing here imports a renderer, service or audio type.
@MainActor
@Observable
final class RaceSession {
    /// The current lifecycle phase. Set by `start`, `step`, `pause`, `resume`
    /// and the three-lap finish; a view should only read it.
    var phase: RacePhase = .attract

    /// The latest HUD snapshot, refreshed at about 20 Hz and forced on the
    /// finish frame. Views only read it, so no view needs the simulation types.
    var hud = HUDState()

    /// The countdown digit to show, 3, 2, 1 then 0 for GO.
    private(set) var countdown = 0

    /// Player intent for the next step. Task 8 writes this from the controls.
    var input = CarInput.neutral

    /// The live car pose. The session mutates the physics; every reader gets
    /// the derived `CarState`.
    var carState: CarState { physics.state }

    /// The three rivals' current poses, for the renderer.
    private(set) var rivals: [RivalState] = []

    /// The circuit this race is running on, once `start` has been called.
    private(set) var track: TrackDef?

    /// The car chosen for this race.
    private(set) var carID: CarID = .bear

    /// Cumulative metres around the circuit, clamped to three laps. Lap
    /// counting is derived from this so a wrapped `progress` cannot be counted
    /// twice.
    private(set) var raceDistance: Float = 0

    /// The current HUD lap, 1...3.
    var lap: Int {
        guard let track, track.length > 0 else { return 1 }
        let completed = Int(raceDistance / track.length)
        return min(StarRules.laps, max(1, completed + 1))
    }

    /// Balloons still on the current lap, for the renderer.
    var visibleBalloons: [Balloon] { balloons.visible() }

    /// The race balloon total so far.
    var collectedBalloons: Int { balloons.collected }

    /// Monotonic counters for the audio and haptic layer. A view observes them
    /// and plays one sound per change, so the simulation still knows nothing
    /// about AVFoundation. Rail counts only new contacts, not every frame
    /// pinned to the guardrail.
    private(set) var railContactCount = 0
    private(set) var bumpCount = 0

    private var physics = CarPhysics()
    private var rivalAI = RivalAI()
    private var balloons: BalloonField

    private var countdownRemaining: Double = 0
    private var lastProgress: Float = 0
    private var hasProgress = false
    private var rivalLaps: [Float] = []
    private var rivalLastProgress: [Float] = []
    private var hudTimer: Double = 0

    private var finishedResult: RaceResult?
    private var recordedSave: SaveData?

    /// The balloon field is injectable so a test can inspect the result path
    /// with a known pickup total. Normal races use the default field.
    init(balloons: BalloonField = BalloonField()) {
        self.balloons = balloons
    }

    // MARK: - Phase machine

    /// Resets the car, rivals and balloons and starts the 3-2-1 countdown.
    func start(track: TrackDef, car: CarID) {
        self.track = track
        carID = car
        physics = CarPhysics()
        physics.spawn(on: track)
        rivalAI = RivalAI()
        let grid = rivalAI.grid(on: track)
        rivals = grid
        rivalLaps = Array(repeating: 0, count: grid.count)
        rivalLastProgress = grid.map(\.progress)
        balloons.reset()

        phase = .countdown
        countdownRemaining = 3
        countdown = 3
        input = .neutral
        hudTimer = 0
        railContactCount = 0
        bumpCount = 0

        raceDistance = 0
        lastProgress = 0
        // The car spawns on the line at progress 0, so the first forward
        // movement is a real gain rather than a baseline sample.
        hasProgress = true

        finishedResult = nil
        recordedSave = nil

        updateHud()
    }

    /// Advances the countdown, or one racing frame. Delta is in seconds; a
    /// non-finite or non-positive value is ignored. The physics clamps its own
    /// step to 50 ms, so a backgrounded app cannot teleport the car.
    func step(delta: Double) {
        guard delta.isFinite, delta > 0 else { return }

        switch phase {
        case .countdown:
            countdownRemaining = max(0, countdownRemaining - delta)
            countdown = Int(countdownRemaining.rounded(.up))
            // Three seconds of 1/60 s frames leave a ~1e-15 remainder. Treat
            // that as GO instead of holding the child on the line one frame.
            if countdownRemaining <= 0.000_001 {
                countdownRemaining = 0
                countdown = 0
                phase = .racing
            }

        case .racing:
            guard let track else { return }
            raceStep(delta: delta, track: track)

        case .attract, .paused, .finished:
            return
        }
    }

    /// Freezes the countdown or the race. The pose, timers and balloon state
    /// are left untouched, so a resume continues exactly where it stopped.
    func pause() {
        guard phase == .racing || phase == .countdown else { return }
        phase = .paused
        input = .neutral
    }

    /// Returns to racing. A pause during the countdown skips its remainder so
    /// the child is never stranded on a frozen number.
    func resume() {
        guard phase == .paused else { return }
        countdownRemaining = 0
        countdown = 0
        phase = .racing
    }

    // MARK: - Racing

    private func raceStep(delta: Double, track: TrackDef) {
        let wasOnRail = physics.state.onRail
        let carStep = physics.step(delta: delta, input: input, track: track)
        advanceRaceProgress(carStep, track: track)
        if carStep.railContact, !wasOnRail {
            railContactCount += 1
        }

        // The rivals see the post-physics pose, matching the web loop.
        let states = rivalAI.step(delta: delta, player: physics.state, track: track)
        updateRivalProgress(states)
        rivals = states

        if let bump = rivalAI.lastBump {
            applyBump(bump)
            bumpCount += 1
        }

        // Balloon laps are 0-based; the race lap is 1-based. Collect after a
        // bump so the child still gets a balloon they were pushed into.
        balloons.setLap(lap - 1)
        if balloons.collect(player: physics.state, track: track) != nil {
            physics.addCharge()
        }

        let finished = raceDistance >= track.length * Float(StarRules.laps)
        if finished {
            finishRace()
        }
        publishHud(delta: delta, force: finished)
    }

    /// Adds the signed progress change to a cumulative race distance. The
    /// shortest signed difference turns a `0.99 -> 0.01` wrap into one small
    /// forward step instead of a full lap. Auto-recovery teleports the car
    /// back, so that frame rebaselines without counting the jump.
    private func advanceRaceProgress(_ result: CarStepResult, track: TrackDef) {
        let progress = TrackSpline.wrap(result.state.progress)
        guard hasProgress else {
            lastProgress = progress
            hasProgress = true
            return
        }
        if result.recovered {
            lastProgress = progress
            return
        }

        var delta = progress - lastProgress
        if delta < -0.5 { delta += 1 }
        if delta > 0.5 { delta -= 1 }
        lastProgress = progress

        let next = raceDistance + delta * track.length
        raceDistance = min(
            track.length * Float(StarRules.laps),
            max(0, next)
        )
    }

    /// Turns the rivals' wrapped progress into a whole-race distance. Their
    /// starting gaps are the baseline so every dot begins at the line.
    private func updateRivalProgress(_ states: [RivalState]) {
        if rivalLaps.count != states.count {
            rivalLaps = Array(repeating: 0, count: states.count)
            rivalLastProgress = states.map(\.progress)
            return
        }

        for index in states.indices {
            var delta = states[index].progress - rivalLastProgress[index]
            if delta < -0.5 { delta += 1 }
            if delta > 0.5 { delta -= 1 }
            rivalLaps[index] = min(
                Float(StarRules.laps),
                max(0, rivalLaps[index] + delta)
            )
            rivalLastProgress[index] = states[index].progress
        }
    }

    /// Applies one soft rival bump. The guardrail still wins because the push
    /// goes through `CarPhysics.nudge`.
    func applyBump(_ bump: RivalBump) {
        physics.nudge(bump.push)
    }

    private func finishRace() {
        guard phase == .racing else { return }
        phase = .finished
        input = .neutral
        // The flag stops the car at once; the web sets the speed to zero too.
        physics.stop()
    }

    #if DEBUG
    /// Completes the current race deterministically for the screenshot and
    /// UI-test demo path. The result still flows through `finish(save:slot:
    /// entitlement:)`, so stars, the trophy and the persisted save use the
    /// same rules as a three-lap race. DEBUG only.
    func finishForDemo(balloons count: Int) {
        guard phase != .attract else { return }
        balloons.setCollectedForDemo(count)
        if let track {
            raceDistance = track.length * Float(StarRules.laps)
        }
        phase = .finished
        input = .neutral
        physics.stop()
        updateHud()
    }

    /// Grants boost charges for deterministic UI tests and screenshots. DEBUG
    /// only; a normal race earns charges by collecting balloons.
    func grantBoostForDemo(_ count: Int) {
        guard phase != .attract else { return }
        for _ in 0..<min(max(count, 0), CarTuning.maxCharges) {
            physics.addCharge()
        }
        updateHud()
    }
    #endif

    // MARK: - Result

    /// Records the finished race into one profile slot.
    ///
    /// Stars come from the collected balloons and never decrease the profile's
    /// best. The first recorded result is cached so a second call cannot
    /// re-award the trophy or move `updatedAt` again. An empty or invalid slot
    /// returns `recorded == false` and leaves the save untouched; because
    /// nothing was written, a later call with a valid slot can still record.
    func finish(
        save: SaveData,
        slot: Int,
        entitlement: Entitlement
    ) -> (result: RaceResult, save: SaveData) {
        if let finishedResult, let recordedSave {
            return (finishedResult, recordedSave)
        }

        let collected = balloons.collected
        let stars = StarRules.stars(forBalloons: collected)
        let recording = save.recordingResult(
            stars: stars,
            car: carID,
            at: Date(),
            entitlement: entitlement,
            slot: slot
        )
        let result = RaceResult(
            stars: stars,
            balloons: collected,
            trophy: recording.trophy,
            recorded: recording.recorded
        )

        if recording.recorded {
            finishedResult = result
            recordedSave = recording.save
        }
        return (result, recording.save)
    }

    // MARK: - HUD

    /// Publishes at about 20 Hz, like the web HUD. `force` is used on the
    /// finish frame so the final balloons and lap are never a frame late.
    private func publishHud(delta: Double, force: Bool = false) {
        if !force {
            hudTimer += delta
            guard hudTimer >= 0.05 else { return }
            hudTimer = 0
        }
        updateHud()
    }

    private func updateHud() {
        hud = HUDState(
            balloons: balloons.collected,
            lap: lap,
            boostCharges: physics.state.boostCharges,
            speedKPH: Int((physics.state.speed * 3.6).rounded()),
            autopilot: physics.state.autopilot,
            rivals: rivalDots,
            playerProgress: playerProgress
        )
    }

    private var rivalDots: [RivalDot] {
        rivalLaps.map { laps in
            RivalDot(progress: min(1, max(0, laps / Float(StarRules.laps))))
        }
    }

    private var playerProgress: Float {
        guard let track, track.length > 0 else { return 0 }
        let total = track.length * Float(StarRules.laps)
        return min(1, max(0, raceDistance / total))
    }
}
