import Foundation

/// One sound the game can play. Voices carry their own language so a view can
/// request the same callout in the language the child picked, even if the
/// settings change while a screen is open.
enum AudioEvent: Equatable, Sendable {
    case click
    case beep
    case rail
    case bump
    case pop
    case boost
    case star
    case unlock
    case trophy
    case countdown
    case engineLoop
    case musicLoop
    case voice(voiceID: String, lang: Lang)
}

/// Where every bundled sound lives inside `Resources/Audio`.
///
/// The folder is a reference resource, so the web tree is preserved in the app
/// bundle: `Audio/sfx/pop.m4a`, `Audio/voice/it/go.m4a`, and so on. Keeping
/// this mapping in one place is what lets the tests prove every event resolves
/// to a committed file on disk.
enum SampleBank {
    /// The 13 voice lines, in the web engine's order.
    static let voiceIDs = [
        "tutorial_steer",
        "tutorial_boost",
        "tutorial_balloons",
        "count_3",
        "count_2",
        "count_1",
        "go",
        "great",
        "three_stars",
        "new_car",
        "trophy",
        "turn",
        "pick_driver"
    ]

    /// The 10 one-shot and loop effects, matching the web's `SFX_KEYS`.
    static let sfxIDs = [
        "click",
        "beep",
        "rail",
        "bump",
        "pop",
        "boost",
        "star",
        "unlock",
        "trophy",
        "engine"
    ]

    /// Relative paths for the full 37-file set: 10 SFX, one music loop and 13
    /// voices in each of the two languages.
    static var allPaths: [String] {
        sfxIDs.map { "sfx/\($0).m4a" }
            + ["music/town-loop.m4a"]
            + [Lang.it, .en].flatMap { lang in
                voiceIDs.map { "voice/\(lang.rawValue)/\($0).m4a" }
            }
    }

    static func url(
        for event: AudioEvent,
        lang: Lang,
        bundle: Bundle = .main
    ) -> URL? {
        guard let path = path(for: event) else { return nil }
        return url(forPath: path, bundle: bundle)
    }

    /// Every bundled sample as a real file URL. A missing file is omitted so a
    /// damaged bundle only loses that one sound instead of stopping preload.
    static func allURLs(bundle: Bundle = .main) -> [URL] {
        allPaths.compactMap { url(forPath: $0, bundle: bundle) }
    }

    static func path(for event: AudioEvent) -> String? {
        switch event {
        case .click: return "sfx/click.m4a"
        case .beep, .countdown: return "sfx/beep.m4a"
        case .rail: return "sfx/rail.m4a"
        case .bump: return "sfx/bump.m4a"
        case .pop: return "sfx/pop.m4a"
        case .boost: return "sfx/boost.m4a"
        case .star: return "sfx/star.m4a"
        case .unlock: return "sfx/unlock.m4a"
        case .trophy: return "sfx/trophy.m4a"
        case .engineLoop: return "sfx/engine.m4a"
        case .musicLoop: return "music/town-loop.m4a"
        case let .voice(voiceID, voiceLang):
            guard voiceIDs.contains(voiceID) else { return nil }
            return "voice/\(voiceLang.rawValue)/\(voiceID).m4a"
        }
    }

    private static func url(forPath path: String, bundle: Bundle) -> URL? {
        let fullPath = "Audio/\(path)" as NSString
        let directory = fullPath.deletingLastPathComponent
        let file = fullPath.lastPathComponent as NSString
        return bundle.url(
            forResource: file.deletingPathExtension,
            withExtension: file.pathExtension,
            subdirectory: directory
        )
    }
}
