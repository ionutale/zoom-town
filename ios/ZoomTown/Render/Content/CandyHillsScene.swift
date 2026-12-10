import RealityKit
import simd

/// Candy Hills: giant lollipops, a gumdrop and marshmallow piles. Ported from
/// `track.ts` and `decorations.ts`.
struct CandyHillsScene: TrackContentBuilding {
    func makeScene() -> Entity {
        let track = TrackCatalog.def(for: .candyHills)
        let scene = Entity()
        scene.name = "CandyHillsContent"

        var random = ContentRandom(seed: track.seed)
        for group in TrackContentKit.scenery(track, random: &random) {
            scene.addChild(group)
        }
        scene.addChild(lollipops(track))
        scene.addChild(gumdrop(track))
        scene.addChild(marshmallowPiles(track))
        return scene
    }

    // MARK: - Landmarks

    private func lollipops(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        var parts: [MeshPart] = []
        for index in 0..<7 {
            let centre = TrackContentKit.point(
                track,
                t: 0.02 + Float(index) * 0.13,
                lateral: index % 2 == 0 ? 12 : -13
            )
            parts.append(
                MeshPart.cylinder(
                    radius: 0.12,
                    height: 5.5,
                    segments: 6,
                    color: RenderPalette.cream
                )
                .translated(by: [centre.x, 2.75, centre.z])
            )
            parts.append(
                MeshPart.cylinder(
                    radius: 1.5,
                    height: 0.55,
                    segments: 16,
                    color: index % 2 == 0 ? palette.accent : palette.accent2
                )
                .rotated(by: simd_quatf(angle: .pi / 2, axis: [1, 0, 0]))
                .translated(by: [centre.x, 6.3, centre.z])
            )
            parts.append(
                MeshPart.cylinder(
                    radius: 0.85,
                    height: 0.12,
                    segments: 18,
                    color: RenderPalette.cream
                )
                .rotated(by: simd_quatf(angle: .pi / 2, axis: [1, 0, 0]))
                .translated(by: [centre.x, 6.3, centre.z + 0.32])
            )
        }
        return TrackContentKit.merged("Lollipops", parts)
    }

    private func gumdrop(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let centre = TrackContentKit.point(track, t: 0.55, lateral: 20)
        let parts: [MeshPart] = [
            MeshPart.sphere(
                radius: 5,
                segments: 12,
                rings: 10,
                color: palette.accent2
            )
            .scaled(by: [1.2, 0.8, 1.2])
            .translated(by: [centre.x, 0, centre.z])
        ]
        return TrackContentKit.merged("Gumdrop", parts)
    }

    private func marshmallowPiles(_ track: TrackDef) -> Entity {
        let spots: [(t: Float, lateral: Float)] = [
            (0.18, 13),
            (0.46, -12),
            (0.72, 10),
            (0.9, -14)
        ]
        let colors = [
            RenderPalette.cream,
            RenderPalette.pink,
            RenderPalette.cream2
        ]
        var parts: [MeshPart] = []
        for spot in spots {
            let placement = TrackContentKit.placement(
                track,
                t: spot.t,
                lateral: spot.lateral
            )
            var local: [MeshPart] = []
            for index in 0..<3 {
                local.append(
                    MeshPart.sphere(
                        radius: 0.42 - Float(index) * 0.05,
                        segments: 8,
                        rings: 6,
                        color: colors[index]
                    )
                    .translated(by: [
                        Float(index - 1) * 0.5,
                        0.36,
                        Float(index % 2) * 0.24
                    ])
                )
            }
            parts.append(contentsOf: TrackContentKit.placed(local, at: placement))
        }
        return TrackContentKit.merged("MarshmallowPiles", parts)
    }
}
