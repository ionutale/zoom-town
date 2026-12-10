/// Shared track tuning. The circuit width and the car width live together so a
/// future difficulty pass can adjust them in one place.
enum TrackTuning {
    static let width: Float = 8
    static let carWidth: Float = 1.4

    /// The furthest a car's centre can sit from the centreline. The web keeps
    /// 0.9 m for the car body, so the car centre stops inside the spline's
    /// geometric half-width. `TrackSpline.clamp` stays the generic helper.
    static let maxLateral: Float = width / 2 - 0.9
}

/// Theme id copied from the web's `ThemeId`. Render tasks map it to a palette.
enum TrackTheme: String, Sendable, CaseIterable {
    case sunny
    case park
    case harbor
    case dino
    case candy
}

struct TrackDef: Sendable {
    let id: TrackID
    let length: Float
    let width: Float
    let spline: TrackSpline
    let theme: TrackTheme
    /// The web circuit seed, used to place loose scenery deterministically.
    let seed: UInt32

    init(
        id: TrackID,
        theme: TrackTheme,
        controlPoints: [TrackControlPoint],
        seed: UInt32 = 0
    ) {
        let spline = TrackSpline(controlPoints: controlPoints)
        self.id = id
        self.length = spline.length
        self.width = spline.width
        self.spline = spline
        self.theme = theme
        self.seed = seed
    }
}

/// The five web circuits, copied verbatim from `src/lib/game/track.ts`.
/// Snow Town is added by Task 12; until then `def(for: .snowTown)` falls back
/// to the default Sunny Town circuit.
enum TrackCatalog {
    static let all: [TrackDef] = [
        TrackDef(
            id: .sunnyTown,
            theme: .sunny,
            controlPoints: [
                TrackControlPoint(x: -76, z: 58),
                TrackControlPoint(x: -48, z: 60),
                TrackControlPoint(x: -24, z: 54),
                TrackControlPoint(x: -2, z: 60),
                TrackControlPoint(x: 18, z: 54),
                TrackControlPoint(x: 44, z: 48),
                TrackControlPoint(x: 64, z: 38),
                TrackControlPoint(x: 78, z: 24),
                TrackControlPoint(x: 82, z: 6),
                TrackControlPoint(x: 76, z: -12),
                TrackControlPoint(x: 62, z: -26),
                TrackControlPoint(x: 44, z: -34),
                TrackControlPoint(x: 24, z: -32),
                TrackControlPoint(x: 8, z: -38),
                TrackControlPoint(x: -6, z: -50),
                TrackControlPoint(x: -24, z: -54),
                TrackControlPoint(x: -40, z: -46),
                TrackControlPoint(x: -50, z: -30),
                TrackControlPoint(x: -54, z: -10),
                TrackControlPoint(x: -66, z: 2),
                TrackControlPoint(x: -78, z: 16)
            ],
            seed: 20261031
        ),
        TrackDef(
            id: .parkLoop,
            theme: .park,
            controlPoints: [
                TrackControlPoint(x: -70, z: 40),
                TrackControlPoint(x: -40, z: 52),
                TrackControlPoint(x: -5, z: 50),
                TrackControlPoint(x: 25, z: 40),
                TrackControlPoint(x: 48, z: 22),
                TrackControlPoint(x: 56, z: -2),
                TrackControlPoint(x: 46, z: -26),
                TrackControlPoint(x: 24, z: -40),
                TrackControlPoint(x: -4, z: -42),
                TrackControlPoint(x: -32, z: -34),
                TrackControlPoint(x: -52, z: -16),
                TrackControlPoint(x: -62, z: 8)
            ],
            seed: 7712
        ),
        TrackDef(
            id: .harborDash,
            theme: .harbor,
            controlPoints: [
                TrackControlPoint(x: -80, z: 40),
                TrackControlPoint(x: -40, z: 42),
                TrackControlPoint(x: 0, z: 40),
                TrackControlPoint(x: 40, z: 38),
                TrackControlPoint(x: 70, z: 28),
                TrackControlPoint(x: 82, z: 10),
                TrackControlPoint(x: 76, z: -10),
                TrackControlPoint(x: 58, z: -24),
                TrackControlPoint(x: 34, z: -30),
                TrackControlPoint(x: 10, z: -26),
                TrackControlPoint(x: -8, z: -34),
                TrackControlPoint(x: -30, z: -44),
                TrackControlPoint(x: -52, z: -42),
                TrackControlPoint(x: -70, z: -30),
                TrackControlPoint(x: -80, z: -10)
            ],
            seed: 1904
        ),
        TrackDef(
            id: .dinoValley,
            theme: .dino,
            controlPoints: [
                TrackControlPoint(x: -74, z: 46),
                TrackControlPoint(x: -44, z: 52),
                TrackControlPoint(x: -16, z: 44),
                TrackControlPoint(x: 8, z: 50),
                TrackControlPoint(x: 30, z: 44),
                TrackControlPoint(x: 52, z: 30),
                TrackControlPoint(x: 62, z: 10),
                TrackControlPoint(x: 56, z: -8),
                TrackControlPoint(x: 40, z: -18),
                TrackControlPoint(x: 20, z: -16),
                TrackControlPoint(x: 4, z: -24),
                TrackControlPoint(x: -12, z: -40),
                TrackControlPoint(x: -32, z: -46),
                TrackControlPoint(x: -52, z: -38),
                TrackControlPoint(x: -66, z: -22),
                TrackControlPoint(x: -72, z: -2)
            ],
            seed: 6606
        ),
        TrackDef(
            id: .candyHills,
            theme: .candy,
            controlPoints: [
                TrackControlPoint(x: -78, z: 34),
                TrackControlPoint(x: -52, z: 48),
                TrackControlPoint(x: -24, z: 44),
                TrackControlPoint(x: 2, z: 52),
                TrackControlPoint(x: 28, z: 46),
                TrackControlPoint(x: 50, z: 34),
                TrackControlPoint(x: 64, z: 16),
                TrackControlPoint(x: 58, z: -2),
                TrackControlPoint(x: 44, z: -12),
                TrackControlPoint(x: 24, z: -10),
                TrackControlPoint(x: 8, z: -20),
                TrackControlPoint(x: -10, z: -32),
                TrackControlPoint(x: -32, z: -36),
                TrackControlPoint(x: -52, z: -28),
                TrackControlPoint(x: -66, z: -12)
            ],
            seed: 3301
        )
    ]

    static func def(for id: TrackID) -> TrackDef {
        all.first { $0.id == id } ?? all[0]
    }
}
