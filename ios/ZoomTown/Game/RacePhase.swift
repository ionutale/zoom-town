/// The race lifecycle, ported from the web's `GamePhase`.
///
/// A session begins in `attract`, runs a 3-2-1-GO `countdown`, races, can be
/// `paused`, and becomes `finished` exactly once. `attract`, `paused` and
/// `finished` are simulation-free; only `countdown` advances the clock and only
/// `racing` moves the world.
enum RacePhase: String, Equatable, Sendable {
    case attract
    case countdown
    case racing
    case paused
    case finished
}
