import Foundation

struct Settings: Codable, Equatable, Sendable {
    var sound: Bool
    var lang: Lang
    var reducedMotion: Bool
    var advancedDriving: Bool
    var musicVolume: Double
    var effectsVolume: Double

    static let `default` = Settings(
        sound: true,
        lang: .it,
        reducedMotion: false,
        advancedDriving: false,
        musicVolume: 1,
        effectsVolume: 1
    )

    private enum CodingKeys: String, CodingKey {
        case sound
        case lang
        case reducedMotion
        case advancedDriving
        case musicVolume
        case effectsVolume
    }
}

extension Settings {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Device settings come from the same untrusted save. Missing sound and
        // language mean the toddler-safe defaults: sound on, Italian.
        sound = (try? container.decode(Bool.self, forKey: .sound)) ?? true
        lang = (try? container.decode(Lang.self, forKey: .lang)) ?? .it
        reducedMotion = (try? container.decode(Bool.self, forKey: .reducedMotion)) ?? false
        advancedDriving = (try? container.decode(Bool.self, forKey: .advancedDriving)) ?? false
        musicVolume = Self.volume(for: .musicVolume, in: container)
        effectsVolume = Self.volume(for: .effectsVolume, in: container)
    }

    private static func volume(
        for key: CodingKeys,
        in container: KeyedDecodingContainer<CodingKeys>
    ) -> Double {
        guard let volume = try? container.decodeIfPresent(Double.self, forKey: key),
              volume.isFinite
        else { return 1 }
        return min(1, max(0, volume))
    }
}
