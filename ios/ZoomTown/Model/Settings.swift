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
}
