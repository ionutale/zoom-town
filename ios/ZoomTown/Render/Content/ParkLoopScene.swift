import RealityKit
import simd

/// Park Loop: duck pond, bandstand, picnic tables and the same wooden bridge
/// over the stream. Ported from `track.ts` and `decorations.ts`.
struct ParkLoopScene: TrackContentBuilding {
    func makeScene() -> Entity {
        let track = TrackCatalog.def(for: .parkLoop)
        let scene = Entity()
        scene.name = "ParkLoopContent"

        var random = ContentRandom(seed: track.seed)
        for group in TrackContentKit.scenery(track, random: &random) {
            scene.addChild(group)
        }
        scene.addChild(pond(track))
        scene.addChild(bandstand(track))
        scene.addChild(picnicTables(track))
        scene.addChild(TrackContentKit.bridge(track, startT: 0.54, endT: 0.61))
        return scene
    }

    // MARK: - Landmarks

    private func pond(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let centre = TrackContentKit.point(track, t: 0.3, lateral: 18)
        var parts: [MeshPart] = [
            TrackContentKit.disc(radius: 8, y: 0.02, color: palette.water)
                .translated(by: [centre.x, 0, centre.z])
        ]

        let benchSpot = TrackContentKit.placement(track, t: 0.035, lateral: 12)
        let benchParts: [MeshPart] = [
            MeshPart.box(size: [3.2, 0.24, 0.8], color: palette.accent)
                .translated(by: [0, 0.55, 0]),
            MeshPart.box(size: [3.2, 1, 0.18], color: RenderPalette.cream)
                .translated(by: [0, 1.05, -0.36])
        ]
        parts.append(contentsOf: TrackContentKit.placed(benchParts, at: benchSpot))

        for (offset, scale) in [
            (SIMD3<Float>(2, 0, 1), Float(1)),
            (SIMD3<Float>(-3, 0, -2), Float(0.8)),
            (SIMD3<Float>(4, 0, -3), Float(0.65))
        ] {
            parts.append(
                MeshPart.sphere(
                    radius: 0.45,
                    segments: 10,
                    rings: 8,
                    color: RenderPalette.yellow
                )
                .scaled(by: [1.2, 0.8, 1])
                .scaled(by: [scale, scale, scale])
                .translated(by: [centre.x + offset.x, 0.35, centre.z + offset.z])
            )
            parts.append(
                MeshPart.sphere(
                    radius: 0.24,
                    segments: 10,
                    rings: 8,
                    color: RenderPalette.yellow
                )
                .scaled(by: [scale, scale, scale])
                .translated(by: [centre.x + offset.x + 0.32 * scale, 0.7 * scale, centre.z + offset.z])
            )
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 0.1,
                    topRadius: 0,
                    height: 0.25,
                    segments: 6,
                    color: RenderPalette.orange
                )
                .rotated(by: simd_quatf(angle: -.pi / 2, axis: [0, 0, 1]))
                .translated(by: [centre.x + offset.x + 0.55 * scale, 0.67 * scale, centre.z + offset.z])
            )
        }

        return TrackContentKit.merged("Pond", parts)
    }

    private func bandstand(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let centre = TrackContentKit.point(track, t: 0.62, lateral: -16)
        var parts: [MeshPart] = [
            MeshPart.frustum(
                bottomRadius: 4.4,
                topRadius: 4.2,
                height: 0.5,
                segments: 12,
                color: palette.accent
            )
            .translated(by: [centre.x, 0.25, centre.z])
        ]

        for index in 0..<8 {
            let angle = Float(index) / 8 * 2 * .pi
            parts.append(
                MeshPart.cylinder(
                    radius: 0.09,
                    height: 2.8,
                    segments: 5,
                    color: RenderPalette.cream
                )
                .translated(by: [
                    centre.x + cos(angle) * 3.7,
                    1.8,
                    centre.z + sin(angle) * 3.7
                ])
            )
        }

        parts.append(
            MeshPart.frustum(
                bottomRadius: 4.8,
                topRadius: 0,
                height: 2.2,
                segments: 8,
                color: palette.roofs[0]
            )
            .translated(by: [centre.x, 4, centre.z])
        )
        return TrackContentKit.merged("Bandstand", parts)
    }

    private func picnicTables(_ track: TrackDef) -> Entity {
        let spots: [(t: Float, lateral: Float)] = [
            (0.24, 10),
            (0.58, -11),
            (0.83, 9)
        ]
        var parts: [MeshPart] = []
        for spot in spots {
            let placement = TrackContentKit.placement(
                track,
                t: spot.t,
                lateral: spot.lateral
            )
            let local: [MeshPart] = [
                MeshPart.box(size: [2.4, 0.16, 1.1], color: RenderPalette.cream2)
                    .translated(by: [0, 0.78, 0]),
                MeshPart.box(size: [2.4, 0.14, 0.42], color: RenderPalette.wood)
                    .translated(by: [0, 0.46, 0.95]),
                MeshPart.box(size: [2.4, 0.14, 0.42], color: RenderPalette.wood)
                    .translated(by: [0, 0.46, -0.95]),
                MeshPart.box(size: [0.16, 0.78, 0.9], color: RenderPalette.cream2)
                    .translated(by: [-0.95, 0.39, 0]),
                MeshPart.box(size: [0.16, 0.78, 0.9], color: RenderPalette.cream2)
                    .translated(by: [0.95, 0.39, 0])
            ]
            parts.append(contentsOf: TrackContentKit.placed(local, at: placement))
        }
        return TrackContentKit.merged("PicnicTables", parts)
    }
}
