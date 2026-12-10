/// One rival's place on the race ribbon.
///
/// `progress` is the rival's whole-race distance from 0 at the line to 1 after
/// three laps, so the HUD dots and the player's dot share one scale.
struct RivalDot: Equatable, Sendable {
    var progress: Float
}

/// The HUD snapshot published by `RaceSession`.
///
/// `lap` is 1-based to match the UI and `StarRules`; balloons are the race
/// total. `speedKPH` is already rounded for display. The renderer and HUD only
/// read this value, so no view needs the simulation types.
struct HUDState: Equatable, Sendable {
    var balloons: Int = 0
    var lap: Int = 1
    var boostCharges: Int = 0
    var speedKPH: Int = 0
    var autopilot: Bool = false
    var rivals: [RivalDot] = []
    var playerProgress: Float = 0
}
