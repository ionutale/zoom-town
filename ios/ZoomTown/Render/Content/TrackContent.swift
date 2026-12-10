import RealityKit
import simd

/// One theme's scenery factory. Every web circuit gets its own implementation,
/// but they all build plain entities out of `MeshPart`s so the scene stays
/// code-generated and offline.
@MainActor
protocol TrackContentBuilding {
    func makeScene() -> Entity
}

/// Maps a circuit to its decoration content. The base road, grass, curbs and
/// guardrails are shared by `TrackScene`; this registry only adds the per-theme
/// scenery, palette and signature props.
@MainActor
enum TrackContentRegistry {
    static func builder(for id: TrackID) -> any TrackContentBuilding {
        switch id {
        case .sunnyTown:
            return SunnyTownScene()
        case .parkLoop:
            return ParkLoopScene()
        case .harborDash:
            return HarborDashScene()
        case .dinoValley:
            return DinoValleyScene()
        case .candyHills:
            return CandyHillsScene()
        case .snowTown:
            return SnowTownScene()
        }
    }

    /// A fresh content entity for `id`. Each call builds its own merged meshes,
    /// so a track rebuild never shares mutable entity state with a previous one.
    static func scene(for id: TrackID) -> Entity {
        builder(for: id).makeScene()
    }
}

/// The web `TrackTheme` palette from `src/lib/game/track.ts`, converted to the
/// renderer's sRGB floats. The colours stay in this render layer; the game
/// layer only carries the theme id.
struct TrackContentPalette: Sendable {
    let sky: SIMD4<Float>
    let ground: SIMD4<Float>
    let ground2: SIMD4<Float>
    let road: SIMD4<Float>
    let tree: SIMD4<Float>
    let tree2: SIMD4<Float>
    let roofs: [SIMD4<Float>]
    let accent: SIMD4<Float>
    let accent2: SIMD4<Float>
    let water: SIMD4<Float>
}

extension TrackTheme {
    var palette: TrackContentPalette {
        switch self {
        case .sunny:
            return TrackContentPalette(
                sky: RenderPalette.sky,
                ground: RenderPalette.grass,
                ground2: RenderPalette.grass2,
                road: RenderPalette.road,
                tree: RenderPalette.grass2,
                tree2: RenderPalette.grass,
                roofs: [
                    RenderPalette.red,
                    RenderPalette.blue,
                    RenderPalette.teal,
                    RenderPalette.orange
                ],
                accent: RenderPalette.yellow,
                accent2: RenderPalette.teal,
                water: RenderPalette.water
            )
        case .park:
            return TrackContentPalette(
                sky: RenderPalette.color(0x86D3EF),
                ground: RenderPalette.color(0x88C94C),
                ground2: RenderPalette.color(0x4F8C38),
                road: RenderPalette.road,
                tree: RenderPalette.color(0x3F8F3A),
                tree2: RenderPalette.color(0x6FBD4F),
                roofs: [
                    RenderPalette.teal,
                    RenderPalette.blue,
                    RenderPalette.orange,
                    RenderPalette.cream
                ],
                accent: RenderPalette.teal,
                accent2: RenderPalette.yellow,
                water: RenderPalette.water
            )
        case .harbor:
            return TrackContentPalette(
                sky: RenderPalette.color(0x71CBEA),
                ground: RenderPalette.color(0xD9C48A),
                ground2: RenderPalette.color(0x8ABD55),
                road: RenderPalette.color(0x686D74),
                tree: RenderPalette.grass2,
                tree2: RenderPalette.grass,
                roofs: [
                    RenderPalette.blue,
                    RenderPalette.cream,
                    RenderPalette.red,
                    RenderPalette.teal
                ],
                accent: RenderPalette.water,
                accent2: RenderPalette.yellow,
                water: RenderPalette.color(0x3FAED4)
            )
        case .dino:
            return TrackContentPalette(
                sky: RenderPalette.color(0xF0C58C),
                ground: RenderPalette.color(0x7FAE4A),
                ground2: RenderPalette.color(0x4F7E32),
                road: RenderPalette.color(0x6D6961),
                tree: RenderPalette.color(0x2F7A3A),
                tree2: RenderPalette.color(0x5C9B3F),
                roofs: [
                    RenderPalette.orange,
                    RenderPalette.red,
                    RenderPalette.wood,
                    RenderPalette.cream
                ],
                accent: RenderPalette.orange,
                accent2: RenderPalette.red,
                water: RenderPalette.water
            )
        case .candy:
            return TrackContentPalette(
                sky: RenderPalette.color(0xF3B6D2),
                ground: RenderPalette.color(0xA8D96B),
                ground2: RenderPalette.color(0x6AA848),
                road: RenderPalette.color(0x74707C),
                tree: RenderPalette.grass,
                tree2: RenderPalette.color(0xA8D96B),
                roofs: [
                    RenderPalette.pink,
                    RenderPalette.red,
                    RenderPalette.teal,
                    RenderPalette.yellow
                ],
                accent: RenderPalette.pink,
                accent2: RenderPalette.yellow,
                water: RenderPalette.color(0x7FD6E8)
            )
        case .snow:
            // Cold but still toy-bright: a white-blue sky, snow instead of
            // grass and an icy road that stays darker than every car.
            return TrackContentPalette(
                sky: RenderPalette.color(0xBFE3F5),
                ground: RenderPalette.color(0xF3F8FC),
                ground2: RenderPalette.color(0xC7DCEB),
                road: RenderPalette.color(0x7A8794),
                tree: RenderPalette.color(0x2F6B52),
                tree2: RenderPalette.color(0x4E8C68),
                roofs: [
                    RenderPalette.red,
                    RenderPalette.blue,
                    RenderPalette.wood,
                    RenderPalette.cream
                ],
                accent: RenderPalette.color(0x8FD8F0),
                accent2: RenderPalette.red,
                water: RenderPalette.color(0xBFEFF9)
            )
        }
    }
}

/// The web's `seeded` LCG. Keeping the same constants means the five circuits
/// scatter their trees and houses the same way the web version does.
struct ContentRandom {
    private var state: UInt32

    init(seed: UInt32) {
        state = seed == 0 ? 0x9E37_79B9 : seed
    }

    mutating func next() -> Float {
        state = UInt32(
            (UInt64(state) * 1_664_525 + 1_013_904_223) % 4_294_967_296
        )
        return Float(state) / 4_294_967_296
    }
}
