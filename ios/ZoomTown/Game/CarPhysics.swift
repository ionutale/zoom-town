import Foundation
import simd

/// A pickup reported by the car. Task 5 fills in the balloon payload; until
/// then the physics only needs the type to stay in the result contract.
struct PickupEvent: Equatable, Sendable {}

/// The car tuning, ported from `src/lib/game/car.ts`.
///
/// Speeds are metres per second, rates are radians per second and timers are
/// seconds. Keeping every value here gives a future Fast mode one place to
/// change and keeps the physics free of magic numbers. `acceleration` and the
/// steering rates are deliberately snappier than the web so the assisted
/// buttons respond immediately.
enum CarTuning {
    /// Assisted cruise, about 41 km/h.
    static let cruise: Float = 11.5

    /// Advanced cruise, 50 km/h, drifting to 52 km/h on long straights.
    static let advancedCruise: Float = 50 / 3.6
    static let advancedTop: Float = 52 / 3.6
    static let advancedRampSeconds: Double = 2.5

    /// Snappier launch than the web's 6: 0 to cruise in about 1.4 s.
    static let acceleration: Float = 8
    static let brakeMultiplier: Float = 2.2
    /// Used by the race session when the car is frozen or has finished.
    static let coastBrakeMultiplier: Float = 2

    /// Steering eases from 3.1 rad/s when slow to 2.8 rad/s at cruise
    /// (a 4.1 m turning radius at cruise).
    static let steerLow: Float = 3.1
    static let steerHigh: Float = 2.8

    static let boostMultiplier: Float = 1.4
    static let advancedBoostMultiplier: Float = 1.15
    static let boostDuration: Double = 2
    static let maxCharges = 3

    /// A guardrail touch asks for 10% less in Assisted and 35% less in
    /// Advanced, so Advanced has to earn its speed back after a wall.
    static let railTargetFactor: Float = 0.9
    static let advancedRailTargetFactor: Float = 0.65

    /// The web's drag steering dead zone is 6 px out of 64 px to full lock.
    static let steerDeadZone: Double = 6.0 / 64.0
    static let steerInputThreshold: Float = 0.05
    static let straightSteer: Float = 0.2

    /// The car only leans toward the road tangent a little on its own.
    static let tangentFollow: Float = 0.08
    /// A rail touch slides the car along the tangent instead of pinning it.
    static let railSlideAlign: Float = 0.9

    static let autopilotIdleSeconds: Double = 5
    static let autopilotAlignRate: Float = 4.2
    static let autopilotPullRate: Float = 2.6

    static let wrongWayDot: Float = -0.2
    static let wrongWaySeconds: Double = 1.5
    static let stuckSpeed: Float = 0.4
    static let stuckSeconds: Double = 2
    static let safeSampleSeconds: Double = 1
    static let safeMargin: Float = 0.6
    static let safeForwardDot: Float = 0.5

    /// A backgrounded app must not teleport the car through the world.
    static let maxStep: Double = 0.05

    /// The speed the car is trying to hold this frame.
    static func targetSpeed(
        advanced: Bool,
        straightTime: Double,
        boosting: Bool,
        railContact: Bool
    ) -> Float {
        let ramp = Float(min(1, max(0, straightTime / advancedRampSeconds)))
        let base = advanced
            ? advancedCruise + (advancedTop - advancedCruise) * ramp
            : cruise
        let boost: Float = boosting
            ? (advanced ? advancedBoostMultiplier : boostMultiplier)
            : 1
        let rail: Float = railContact
            ? (advanced ? advancedRailTargetFactor : railTargetFactor)
            : 1
        return base * boost * rail
    }

    static func steeringRate(speed: Float) -> Float {
        let factor = min(max(speed / cruise, 0), 1)
        return steerLow + (steerHigh - steerLow) * factor
    }
}

/// The observable car pose. `progress` and `lateral` are derived from the
/// car's world position with `TrackSpline.project`, so the renderer never
/// needs the raw world point. `heading` is the world heading.
struct CarState: Equatable, Sendable {
    var progress: Float
    var lateral: Float
    var speed: Float
    var heading: Float
    var boostCharges: Int
    var boostRemaining: Double
    var onRail: Bool
    var autopilot: Bool

    static let neutral = CarState(
        progress: 0,
        lateral: 0,
        speed: 0,
        heading: 0,
        boostCharges: 0,
        boostRemaining: 0,
        onRail: false,
        autopilot: false
    )
}

/// The outcome of one physics step.
struct CarStepResult: Equatable, Sendable {
    let state: CarState
    let pickupEvents: [PickupEvent]
    let railContact: Bool
    let recovered: Bool
}

/// The car simulation: speed, steering, guardrails, boost, autopilot and
/// auto-recovery. A pure value type with no renderer dependencies, so the
/// tests can run the whole race loop without a scene.
///
/// The car integrates a world-space position and heading like the web car.
/// `progress` and `lateral` are only the projected view of that position. An
/// unsteered car therefore drives straight until a curve, the guardrail or the
/// autopilot changes its heading.
struct CarPhysics {
    var state: CarState

    private var position = SIMD3<Float>.zero
    private var safePosition = SIMD3<Float>.zero
    private var safeHeading: Float = 0
    private var started = false

    /// The circuit from the most recent step. `nudge` needs it to project the
    /// shoved position back onto the road, and its signature cannot take a
    /// track of its own.
    private var lastTrack: TrackDef?

    private var idleTime: Double = 0
    private var straightTime: Double = 0
    private var stuckTime: Double = 0
    private var wrongWayTime: Double = 0
    private var safeTimer: Double = 0
    private var boostWasHeld = false

    init() {
        state = .neutral
    }

    /// Places the car on `track` at its current progress and lateral and faces
    /// it along the road. `step` normally does this lazily on its first call;
    /// the race session calls it at start so the countdown shows the real pose
    /// and heading instead of the neutral +Z orientation.
    mutating func spawn(on track: TrackDef) {
        lastTrack = track
        // Re-run the placement even if this value already stepped somewhere.
        started = false
        startIfNeeded(track: track)
    }

    /// Adds one boost charge, capped at three. Balloon pickups call this.
    mutating func addCharge() {
        state.boostCharges = min(
            max(state.boostCharges, 0) + 1,
            CarTuning.maxCharges
        )
    }

    /// Applies a rival's soft shove in world XZ, then lets the guardrail win.
    ///
    /// The car is moved by `push`, but a push that would put the car centre
    /// past `TrackTuning.maxLateral` is slid back inside, exactly like the
    /// guardrail in `step(delta:input:track:)`. Speed and boost are untouched,
    /// so a bump can never cost the child a charge or slow the car. A no-op
    /// until the first step has supplied the circuit.
    mutating func nudge(_ push: SIMD2<Float>) {
        guard push.x.isFinite, push.y.isFinite, let track = lastTrack else {
            return
        }

        position.x += push.x
        position.z += push.y

        let near = track.spline.project(position)
        state.onRail = false
        if abs(near.lateral) > TrackTuning.maxLateral {
            let sign: Float = near.lateral < 0 ? -1 : 1
            let frame = track.spline.sample(at: near.progress)
            position = frame.position
                + frame.normal * (sign * TrackTuning.maxLateral)
            state.onRail = true
            let tangentHeading = Self.heading(of: frame.tangent)
            state.heading += Self.shortestAngle(tangentHeading - state.heading)
                * CarTuning.railSlideAlign
        }

        let final = track.spline.project(position)
        state.progress = final.progress
        state.lateral = Self.clampedLateral(final.lateral)
        state.heading = Self.shortestAngle(state.heading)

        if abs(final.lateral) > TrackTuning.maxLateral {
            let frame = track.spline.sample(at: final.progress)
            position = frame.position + frame.normal * state.lateral
        }
    }

    /// Brings the car to rest at the finish. The pose stays where it crossed
    /// the line; only the speed is authoritative enough to clear.
    mutating func stop() {
        state.speed = 0
    }

    /// Advances the car by `delta` seconds. A non-finite or non-positive delta
    /// is a no-op; anything over 50 ms is clamped so a backgrounded app cannot
    /// teleport the car.
    mutating func step(delta: Double, input: CarInput, track: TrackDef) -> CarStepResult {
        guard delta.isFinite, delta > 0 else {
            return CarStepResult(
                state: state,
                pickupEvents: [],
                railContact: state.onRail,
                recovered: false
            )
        }

        let dt = Float(min(delta, CarTuning.maxStep))
        lastTrack = track
        startIfNeeded(track: track)

        state.boostCharges = min(max(state.boostCharges, 0), CarTuning.maxCharges)
        state.boostRemaining = max(0, state.boostRemaining)

        let advanced = input.advancedDrag != nil
        let steer = Self.deadZoned(input.advancedDrag ?? input.steer)
        let isSteering = abs(steer) > CarTuning.steerInputThreshold

        // A boost is a request, not a held state: holding the button must not
        // buy extra boosts after the first one expires.
        let boostPressed = input.boost && !boostWasHeld
        boostWasHeld = input.boost
        if boostPressed && state.boostCharges > 0 && state.boostRemaining <= 0 {
            state.boostCharges -= 1
            state.boostRemaining = CarTuning.boostDuration
        }

        updateInput(dt: dt, isSteering: isSteering, advanced: advanced)

        let before = track.spline.project(position)
        let beforeFrame = track.spline.sample(at: before.progress)
        let tangentHeading = Self.heading(of: beforeFrame.tangent)

        updateSpeed(dt: dt, advanced: advanced, steer: steer)

        state.heading -= steer * CarTuning.steeringRate(speed: state.speed) * dt
        // No permanent auto-follow: the car only follows the tangent a tiny
        // amount. The real auto-steer assist is earned by hitting a rail.
        state.heading += Self.shortestAngle(tangentHeading - state.heading)
            * CarTuning.tangentFollow
            * dt

        position.x += Self.sine(state.heading) * state.speed * dt
        position.z += Self.cosine(state.heading) * state.speed * dt

        let near = track.spline.project(position)
        state.onRail = false
        if abs(near.lateral) > TrackTuning.maxLateral {
            let sign: Float = near.lateral < 0 ? -1 : 1
            let nearFrame = track.spline.sample(at: near.progress)
            // Keep the along-track component; only remove the sideways
            // overshoot so the car slides along the rail instead of pinning.
            position = nearFrame.position
                + nearFrame.normal * (sign * TrackTuning.maxLateral)
            state.onRail = true
            state.heading += Self.shortestAngle(tangentHeading - state.heading)
                * CarTuning.railSlideAlign
        }

        let after = track.spline.project(position)
        let afterFrame = track.spline.sample(at: after.progress)

        if state.autopilot {
            state.heading += Self.shortestAngle(tangentHeading - state.heading)
                * min(1, dt * CarTuning.autopilotAlignRate)
            let pull = min(1, dt * CarTuning.autopilotPullRate)
            position += afterFrame.normal * (-after.lateral * pull)
        }

        let recovered = updateRecovery(
            dt: dt,
            after: after,
            afterFrame: afterFrame
        )

        if state.boostRemaining > 0 {
            state.boostRemaining = max(0, state.boostRemaining - Double(dt))
        }

        // Publish the projected view of the authoritative world position.
        let final = track.spline.project(position)
        state.progress = final.progress
        state.lateral = Self.clampedLateral(final.lateral)
        state.heading = Self.shortestAngle(state.heading)

        if abs(final.lateral) > TrackTuning.maxLateral {
            let frame = track.spline.sample(at: final.progress)
            position = frame.position + frame.normal * state.lateral
        }

        return CarStepResult(
            state: state,
            pickupEvents: [],
            railContact: state.onRail,
            recovered: recovered
        )
    }

    // MARK: - Assistance

    /// Tracks whether the child is driving. Steering hands control back at
    /// once; five quiet seconds hand it to the autopilot. Advanced driving
    /// never gets the autopilot.
    private mutating func updateInput(dt: Float, isSteering: Bool, advanced: Bool) {
        if isSteering {
            idleTime = 0
            state.autopilot = false
            return
        }

        idleTime += Double(dt)

        if advanced {
            state.autopilot = false
            return
        }

        if !state.autopilot && idleTime >= CarTuning.autopilotIdleSeconds {
            state.autopilot = true
        }
    }

    // MARK: - Speed

    private mutating func updateSpeed(dt: Float, advanced: Bool, steer: Float) {
        if advanced && !state.onRail && abs(steer) < CarTuning.straightSteer {
            // Long, clean straights let the advanced car creep past 50 km/h.
            straightTime = min(
                CarTuning.advancedRampSeconds,
                straightTime + Double(dt)
            )
        } else {
            straightTime = 0
        }

        let target = CarTuning.targetSpeed(
            advanced: advanced,
            straightTime: straightTime,
            boosting: state.boostRemaining > 0,
            railContact: state.onRail
        )
        let acceleration = CarTuning.acceleration * dt
        if state.speed < target {
            state.speed = min(target, state.speed + acceleration)
        } else {
            state.speed = max(
                target,
                state.speed - acceleration * CarTuning.brakeMultiplier
            )
        }
    }

    // MARK: - Recovery

    /// Tracks wrong-way and stuck time plus the last safe spot. Returns true
    /// when the car was recovered this step.
    private mutating func updateRecovery(
        dt: Float,
        after: TrackProjection,
        afterFrame: TrackSample
    ) -> Bool {
        let forwardDot = Self.sine(state.heading) * afterFrame.tangent.x
            + Self.cosine(state.heading) * afterFrame.tangent.z

        if forwardDot < CarTuning.wrongWayDot {
            wrongWayTime += Double(dt)
        } else {
            wrongWayTime = 0
        }

        if state.speed < CarTuning.stuckSpeed {
            stuckTime += Double(dt)
        } else {
            stuckTime = 0
        }

        safeTimer += Double(dt)
        if safeTimer > CarTuning.safeSampleSeconds,
           abs(after.lateral) < TrackTuning.maxLateral - CarTuning.safeMargin,
           forwardDot > CarTuning.safeForwardDot {
            safePosition = position
            safeHeading = state.heading
            safeTimer = 0
        }

        guard wrongWayTime > CarTuning.wrongWaySeconds
            || stuckTime > CarTuning.stuckSeconds else {
            return false
        }

        // Recover to the last safe pose, keeping the earned boost.
        position = safePosition
        state.heading = safeHeading
        state.speed = 0
        state.onRail = false
        stuckTime = 0
        wrongWayTime = 0
        safeTimer = 0
        return true
    }

    // MARK: - Setup and maths

    private mutating func startIfNeeded(track: TrackDef) {
        guard !started else { return }
        let frame = track.spline.sample(at: state.progress)
        position = frame.position
            + frame.normal * Self.clampedLateral(state.lateral)
        state.heading = Self.heading(of: frame.tangent)
        safePosition = position
        safeHeading = state.heading
        started = true
    }

    /// The car centre stops at the web's `maxLateral`, not the spline's
    /// geometric half-width.
    private static func clampedLateral(_ lateral: Float) -> Float {
        min(max(lateral, -TrackTuning.maxLateral), TrackTuning.maxLateral)
    }

    /// The 6 px dead zone, normalized: inside it the car goes straight, and
    /// the remaining travel reaches full lock at 1.0.
    private static func deadZoned(_ raw: Double) -> Float {
        let value = raw.isFinite ? min(max(raw, -1), 1) : 0
        let magnitude = abs(value)
        guard magnitude > CarTuning.steerDeadZone else { return 0 }
        let scaled = (magnitude - CarTuning.steerDeadZone)
            / (1 - CarTuning.steerDeadZone)
        return Float(value < 0 ? -min(scaled, 1) : min(scaled, 1))
    }

    private static func heading(of tangent: SIMD3<Float>) -> Float {
        Float(atan2(Double(tangent.x), Double(tangent.z)))
    }

    private static func shortestAngle(_ angle: Float) -> Float {
        Float(atan2(sin(Double(angle)), cos(Double(angle))))
    }

    private static func sine(_ angle: Float) -> Float {
        Float(sin(Double(angle)))
    }

    private static func cosine(_ angle: Float) -> Float {
        Float(cos(Double(angle)))
    }
}
