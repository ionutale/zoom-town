import RealityKit
import simd

/// A flat unlit sky dome with three chunky clouds. No sun disc, no bloom and no
/// runtime assets: the whole background is generated geometry. The dome uses
/// the circuit's theme sky so Sunny Town, Dino Valley and Candy Hills each get
/// their own weather.
@MainActor
enum SkyScene {
    private static let domeRadius: Float = 380

    static func makeSky() -> Entity {
        makeSky(theme: .sunny)
    }

    static func makeSky(theme: TrackTheme) -> Entity {
        var parts: [MeshPart] = [
            MeshPart.sphere(
                radius: domeRadius,
                segments: 24,
                rings: 12,
                color: theme.palette.sky,
                inward: true
            )
        ]
        parts.append(contentsOf: clouds())
        return MeshBuilder.makeEntity(name: "Sky", parts: parts, palette: .unlit)
    }

    private static func clouds() -> [MeshPart] {
        let clusters: [(center: SIMD3<Float>, scale: Float)] = [
            ([-120, 58, -70], 1.0),
            ([95, 72, 110], 1.25),
            ([150, 54, -120], 0.9)
        ]
        var parts: [MeshPart] = []
        for cluster in clusters {
            let offsets: [(SIMD3<Float>, Float)] = [
                ([-1.2, 0, 0], 0.9),
                ([0, 0.28, 0], 1.15),
                ([1.3, -0.05, 0.2], 0.8),
                ([0.35, 0.55, 0.45], 0.7)
            ]
            for offset in offsets {
                let radius = 7.5 * cluster.scale * offset.1
                parts.append(
                    MeshPart.sphere(
                        radius: radius,
                        segments: 10,
                        rings: 6,
                        color: RenderPalette.white
                    )
                    .translated(by: cluster.center + offset.0 * (7 * cluster.scale))
                )
            }
        }
        return parts
    }
}
