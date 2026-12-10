import Foundation

/// The music gain maths, ported from the web engine.
///
/// Music sits at 18% normally and drops to 5% while a voice line speaks. The
/// child's music bar scales both values, so raising the bar under a callout
/// still takes effect. Keeping the state in a value type makes the duck and
/// restore path testable without an audio graph.
struct MusicDucker: Sendable {
    private(set) var isDucked = false

    mutating func duckForVoice(_ ducked: Bool) {
        isDucked = ducked
    }

    func targetVolume(musicVolume: Float) -> Float {
        let gain = isDucked ? AudioLevels.musicDuckedGain : AudioLevels.musicGain
        return gain * AudioLevels.clamp01(musicVolume)
    }
}

/// The fixed gains from `src/lib/game/audio.ts` plus the event levels the web
/// passes at each call site.
enum AudioLevels {
    static let musicGain: Float = 0.18
    static let musicDuckedGain: Float = 0.05
    static let effectsGain: Float = 0.6
    static let voiceGain: Float = 1

    static let clickGain: Float = 0.7
    static let beepGain: Float = 0.55
    static let countdownGain: Float = 0.8
    static let railGain: Float = 0.55
    static let bumpGain: Float = 0.8
    static let popGain: Float = 0.9
    static let boostGain: Float = 0.85
    static let starGain: Float = 0.9
    static let unlockGain: Float = 0.9
    static let trophyGain: Float = 0.9

    static let engineBaseLevel: Float = 0.09
    static let engineSpeedLevel: Float = 0.05
    static let engineBoostLevel: Float = 0.03
    static let engineStartRate: Float = 0.8
    static let engineBaseRate: Float = 0.78
    static let engineSpeedRate: Float = 0.55
    static let engineBoostRate: Float = 0.18

    /// The final GO beep is shorter and brighter than the 3-2-1 beats.
    static let countdownRate: Float = 1.4

    static func clamp01(_ value: Float) -> Float {
        guard value.isFinite else { return 1 }
        return min(1, max(0, value))
    }

    static func oneShotGain(for event: AudioEvent) -> Float {
        switch event {
        case .click: return clickGain
        case .beep: return beepGain
        case .countdown: return countdownGain
        case .rail: return railGain
        case .bump: return bumpGain
        case .pop: return popGain
        case .boost: return boostGain
        case .star: return starGain
        case .unlock: return unlockGain
        case .trophy: return trophyGain
        case .engineLoop, .musicLoop, .voice: return 1
        }
    }

    static func oneShotRate(for event: AudioEvent) -> Float {
        event == .countdown ? countdownRate : 1
    }
}
