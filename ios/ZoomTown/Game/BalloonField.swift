/// One race balloon. `lap` is 0-based and matches the race session's lap
/// count; each lap has its own five balloons.
struct Balloon: Equatable, Sendable {
    let progress: Float
    let lateral: Float
    let lap: Int
}

/// Balloon tuning copied verbatim from `src/lib/game/balloons.ts`. The pickup
/// radius is the web's horizontal distance, in metres.
enum BalloonTuning {
    static let progress: [Float] = [0.06, 0.24, 0.42, 0.60, 0.78]
    static let lanes: [Float] = [-1.4, 0, 1.4, 0, -1.4]
    static let pickupRadius: Float = 1.95
}

/// The fifteen race balloons, five per lap.
///
/// Only the current lap's set can be popped, and a balloon pops once. The
/// field is a pure value type: the renderer asks for `visible()` and the race
/// session feeds the car pose to `collect(player:track:)`.
struct BalloonField {
    /// Every balloon in the race, lap-major: five per lap, three laps.
    static let all: [Balloon] = (0..<StarRules.laps).flatMap { lap in
        zip(BalloonTuning.progress, BalloonTuning.lanes).map { progress, lateral in
            Balloon(progress: progress, lateral: lateral, lap: lap)
        }
    }

    static let perLap = BalloonTuning.progress.count

    /// The race total so far; `StarRules.stars(forBalloons:)` reads it.
    private(set) var collected = 0

    /// The lap the player is on, 0-based.
    private(set) var currentLap = 0

    private var taken: [Bool]

    init() {
        taken = Array(repeating: false, count: StarRules.totalBalloons)
    }

    /// Clears the field and returns to the first lap for a new race.
    mutating func reset() {
        collected = 0
        currentLap = 0
        taken = Array(repeating: false, count: StarRules.totalBalloons)
    }

    /// Moves the field to `lap` without losing the race total.
    mutating func setLap(_ lap: Int) {
        currentLap = min(max(lap, 0), StarRules.laps - 1)
    }

    /// The balloons still on the track for `lap`, in flyover order.
    func visible(on lap: Int) -> [Balloon] {
        guard lap >= 0, lap < StarRules.laps else { return [] }
        return (0..<Self.perLap).compactMap { slot in
            let index = lap * Self.perLap + slot
            return taken[index] ? nil : Self.all[index]
        }
    }

    /// The balloons still on the track this lap.
    func visible() -> [Balloon] {
        visible(on: currentLap)
    }

    /// Pops the uncollected balloon on the current lap nearest to the player
    /// when it is inside the web's 1.95 m pickup radius. Returns the balloon
    /// so the race session can play the pop, or `nil` when nothing is close.
    /// Balloons on other laps are never considered.
    mutating func collect(player: CarState, track: TrackDef) -> Balloon? {
        guard currentLap >= 0, currentLap < StarRules.laps else { return nil }

        var bestIndex: Int?
        var bestDistance = Float.infinity
        for slot in 0..<Self.perLap {
            let index = currentLap * Self.perLap + slot
            guard !taken[index] else { continue }
            let balloon = Self.all[index]
            let along = Self.circularDistance(balloon.progress - player.progress)
                * track.length
            let across = balloon.lateral - player.lateral
            let distance = (along * along + across * across).squareRoot()
            if distance < BalloonTuning.pickupRadius, distance < bestDistance {
                bestIndex = index
                bestDistance = distance
            }
        }

        guard let bestIndex else { return nil }
        taken[bestIndex] = true
        collected += 1
        return Self.all[bestIndex]
    }

    #if DEBUG
    /// Marks `count` balloons as collected for the deterministic screenshot
    /// finish. DEBUG only; a normal race always collects through `collect`.
    mutating func setCollectedForDemo(_ count: Int) {
        collected = min(StarRules.totalBalloons, max(0, count))
        taken = (0..<StarRules.totalBalloons)
            .map { $0 < collected }
        currentLap = min(StarRules.laps - 1, collected / Self.perLap)
    }
    #endif

    /// Distance in lap progress, measured the short way across the finish
    /// line so a balloon just past the line is still reachable from just
    /// before it.
    private static func circularDistance(_ delta: Float) -> Float {
        abs(delta - delta.rounded())
    }
}
