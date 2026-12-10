import simd

/// The observable pose of one rival on the circuit.
struct RivalState: Equatable, Sendable {
    /// Signed lateral offset from the centreline, in metres.
    let lane: Float
    /// Lap progress in `0..<1`, wrapped at the finish line.
    let progress: Float
    /// Effective speed along the track, in metres per second.
    let speed: Float
}

/// A soft bump between the player and a rival.
struct RivalBump: Equatable, Sendable {
    /// Index of the rival in lane order: 0 is the inside line, 2 the outside.
    let rivalIndex: Int
    /// World XZ push to apply to the player, `RivalTuning.bumpPush` long.
    let push: SIMD2<Float>
}

/// Rival tuning copied verbatim from `src/lib/game/rivals.ts`. Speeds are
/// metres per second and timers are seconds.
enum RivalTuning {
    static let lanes: [Float] = [-2.25, 0, 2.25]
    static let speedMultipliers: [Float] = [0.94, 1, 1.06]
    static let startGaps: [Float] = [5, 10, 15]

    /// Rubber band: how far ahead or behind the player the field starts
    /// changing its speed.
    static let rubberDistance: Float = 25
    static let rubberUp: Float = 1.08
    static let rubberDown: Float = 0.92

    /// Side-step away from the player before contact.
    static let avoidRadius: Float = 2.6
    static let avoidPush: Float = 4.5
    static let avoidLimit: Float = 1.1
    static let laneLimit: Float = 2.55
    static let laneEase: Float = 3

    /// Soft bump: push apart, no speed loss, then wait before pushing again.
    static let bumpRadius: Float = 1.95
    static let bumpPush: Float = 0.16
    static let bumpCooldown: Double = 0.6
}

/// The three rivals, ported from the web `Rival` class.
///
/// Rivals drive fixed lanes at slightly different speeds, sidestep the player
/// before contact and can give a soft bump. They never take balloons and never
/// block the road. A pure value type, so a race can be simulated without a
/// renderer.
struct RivalAI {
    /// The last bump reported by `step`, or `nil` when this step had no
    /// contact. Task 6 plays the soft double-beep and haptic from it.
    private(set) var lastBump: RivalBump?

    private var rivals: [Rival] = []
    private var started = false
    private var hasPlayerProgress = false
    private var playerLaps = 0
    private var lastPlayerProgress: Float = 0

    private struct Rival {
        let baseLane: Float
        let speedMultiplier: Float
        var distance: Float
        var lane: Float
        var avoid: Float = 0
        var cooldown: Double = 0
        var speed: Float = 0
    }

    /// Returns the field to its starting grid. The next `step` rebuilds it.
    mutating func reset() {
        rivals = []
        started = false
        hasPlayerProgress = false
        playerLaps = 0
        lastPlayerProgress = 0
        lastBump = nil
    }

    /// Builds the starting field without advancing it and returns the three
    /// poses. The rivals keep the 5/10/15 m head start from `RivalTuning`, so
    /// the race session can show the grid during the countdown instead of an
    /// empty road that pops in at GO.
    mutating func grid(on track: TrackDef) -> [RivalState] {
        lastBump = nil
        startIfNeeded()
        return states(track: track)
    }

    /// Advances the field by `delta` seconds.
    ///
    /// The player's whole `CarState` is needed (rather than just progress) so
    /// a rival can measure the player's world position for avoidance and
    /// contact. A non-finite or non-positive delta is a no-op; anything over
    /// 50 ms is clamped like the car physics so a backgrounded app cannot
    /// teleport the field.
    mutating func step(
        delta: Double,
        player: CarState,
        track: TrackDef
    ) -> [RivalState] {
        lastBump = nil
        guard delta.isFinite, delta > 0 else { return states(track: track) }

        let dt = Float(min(delta, CarTuning.maxStep))
        startIfNeeded()
        trackPlayerLap(player.progress)

        let playerDistance = (Float(playerLaps) + player.progress) * track.length
        let playerPosition = Self.worldPosition(
            progress: player.progress,
            lateral: player.lateral,
            track: track
        )

        for index in rivals.indices {
            update(
                index: index,
                dt: dt,
                playerDistance: playerDistance,
                playerPosition: playerPosition,
                track: track
            )
        }

        checkBumps(playerPosition: playerPosition, track: track)
        return states(track: track)
    }

    // MARK: - Simulation

    private mutating func startIfNeeded() {
        guard !started else { return }
        rivals = (0..<RivalTuning.lanes.count).map { index in
            Rival(
                baseLane: RivalTuning.lanes[index],
                speedMultiplier: RivalTuning.speedMultipliers[index],
                distance: RivalTuning.startGaps[index],
                lane: RivalTuning.lanes[index]
            )
        }
        started = true
    }

    private mutating func update(
        index: Int,
        dt: Float,
        playerDistance: Float,
        playerPosition: SIMD3<Float>,
        track: TrackDef
    ) {
        let progress = TrackSpline.wrap(rivals[index].distance / track.length)
        let frame = track.spline.sample(at: progress)

        let dx = playerPosition.x - frame.position.x
        let dz = playerPosition.z - frame.position.z
        let nearPlayer = (dx * dx + dz * dz).squareRoot()
        let playerLane = dx * frame.normal.x + dz * frame.normal.z

        let gap = rivals[index].distance - playerDistance
        let rubber: Float
        if gap > RivalTuning.rubberDistance {
            rubber = RivalTuning.rubberUp
        } else if gap < -RivalTuning.rubberDistance {
            rubber = RivalTuning.rubberDown
        } else {
            rubber = 1
        }

        if nearPlayer < RivalTuning.avoidRadius {
            let away = direction(of: rivals[index].lane - playerLane)
            rivals[index].avoid += away * dt * RivalTuning.avoidPush
        }
        rivals[index].avoid = min(
            max(rivals[index].avoid, -RivalTuning.avoidLimit),
            RivalTuning.avoidLimit
        )

        let targetLane = min(
            max(rivals[index].baseLane + rivals[index].avoid, -RivalTuning.laneLimit),
            RivalTuning.laneLimit
        )
        rivals[index].lane += (targetLane - rivals[index].lane)
            * min(1, dt * RivalTuning.laneEase)

        rivals[index].speed = CarTuning.cruise
            * rivals[index].speedMultiplier
            * rubber
        rivals[index].distance += rivals[index].speed * dt
        rivals[index].cooldown = max(0, rivals[index].cooldown - Double(dt))
    }

    /// A rival is drawn at `position + normal * lane`, so contact is measured
    /// against that point. The push goes through the car; the car session
    /// applies it so the guardrail still wins and a bump can never shove the
    /// child off the road.
    private mutating func checkBumps(
        playerPosition: SIMD3<Float>,
        track: TrackDef
    ) {
        for index in rivals.indices {
            guard rivals[index].cooldown <= 0 else { continue }

            let progress = TrackSpline.wrap(rivals[index].distance / track.length)
            let frame = track.spline.sample(at: progress)
            let rivalPosition = frame.position + frame.normal * rivals[index].lane
            let dx = playerPosition.x - rivalPosition.x
            let dz = playerPosition.z - rivalPosition.z
            let distance = (dx * dx + dz * dz).squareRoot()
            guard distance <= RivalTuning.bumpRadius else { continue }

            let length = max(0.001, distance)
            lastBump = RivalBump(
                rivalIndex: index,
                push: SIMD2<Float>(dx / length, dz / length) * RivalTuning.bumpPush
            )

            // Nudge the rival away from its own lane, like the web, and pause
            // before it can push again.
            let sign = direction(of: rivals[index].baseLane - rivals[index].lane)
            rivals[index].lane += sign * 0.18
            rivals[index].avoid = min(
                max(rivals[index].avoid + 0.2, -RivalTuning.avoidLimit),
                RivalTuning.avoidLimit
            )
            rivals[index].cooldown = RivalTuning.bumpCooldown
        }
    }

    // MARK: - Player tracking

    /// Progress wraps every lap, so the AI keeps its own lap count to compare
    /// a rival's cumulative distance with the player's. Crossing forward adds
    /// a lap; auto-recovery can push the car back over the line, which takes
    /// the lap away again.
    private mutating func trackPlayerLap(_ progress: Float) {
        let wrapped = TrackSpline.wrap(progress)
        guard hasPlayerProgress else {
            lastPlayerProgress = wrapped
            hasPlayerProgress = true
            return
        }
        if lastPlayerProgress > 0.75, wrapped < 0.25 {
            playerLaps += 1
        } else if lastPlayerProgress < 0.25, wrapped > 0.75 {
            playerLaps -= 1
        }
        lastPlayerProgress = wrapped
    }

    // MARK: - Output

    private func states(track: TrackDef) -> [RivalState] {
        rivals.map { rival in
            RivalState(
                lane: rival.lane,
                progress: TrackSpline.wrap(rival.distance / track.length),
                speed: rival.speed
            )
        }
    }

    private static func worldPosition(
        progress: Float,
        lateral: Float,
        track: TrackDef
    ) -> SIMD3<Float> {
        let frame = track.spline.sample(at: progress)
        return frame.position + frame.normal * lateral
    }

    /// The web's `Math.sign(x) || 1`: zero counts as positive.
    private func direction(of value: Float) -> Float {
        value < 0 ? -1 : 1
    }
}
