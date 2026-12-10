import RealityKit
import simd

/// Harbor Dash: lighthouse, water, dock, sailing boats and stacked crates.
/// Ported from `track.ts` and `decorations.ts`.
struct HarborDashScene: TrackContentBuilding {
    func makeScene() -> Entity {
        let track = TrackCatalog.def(for: .harborDash)
        let scene = Entity()
        scene.name = "HarborDashContent"

        var random = ContentRandom(seed: track.seed)
        for group in TrackContentKit.scenery(track, random: &random) {
            scene.addChild(group)
        }
        scene.addChild(lighthouse(track))
        scene.addChild(boats(track))
        scene.addChild(crates(track))
        return scene
    }

    // MARK: - Landmarks

    private func lighthouse(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let centre = TrackContentKit.point(track, t: 0.42, lateral: 28)
        var parts: [MeshPart] = [
            TrackContentKit.disc(radius: 28, y: -0.04, color: palette.water)
                .translated(by: [centre.x, 0, centre.z]),
            MeshPart.frustum(
                bottomRadius: 2.2,
                topRadius: 1.5,
                height: 10,
                segments: 12,
                color: RenderPalette.cream
            )
            .translated(by: [centre.x, 5, centre.z]),
            MeshPart.frustum(
                bottomRadius: 1.85,
                topRadius: 1.55,
                height: 2.2,
                segments: 12,
                color: RenderPalette.red
            )
            .translated(by: [centre.x, 5.5, centre.z]),
            MeshPart.sphere(
                radius: 0.75,
                segments: 10,
                rings: 8,
                color: RenderPalette.gold
            )
            .translated(by: [centre.x, 11, centre.z]),
            MeshPart.frustum(
                bottomRadius: 1.8,
                topRadius: 0,
                height: 1.4,
                segments: 8,
                color: RenderPalette.red
            )
            .translated(by: [centre.x, 12, centre.z])
        ]

        let dock = TrackContentKit.placement(track, t: 0.035, lateral: 14)
        var dockParts: [MeshPart] = [
            MeshPart.box(size: [5.5, 0.18, 2.2], color: RenderPalette.wood)
                .translated(by: [0, 0.12, 0])
        ]
        for side: Float in [-1, 1] {
            dockParts.append(
                MeshPart.cylinder(
                    radius: 0.12,
                    height: 1.4,
                    segments: 6,
                    color: RenderPalette.wood
                )
                .translated(by: [side * 2.4, 0.6, 0])
            )
        }
        parts.append(contentsOf: TrackContentKit.placed(dockParts, at: dock))

        return TrackContentKit.merged("Lighthouse", parts)
    }

    private func boats(_ track: TrackDef) -> Entity {
        let centre = TrackContentKit.point(track, t: 0.42, lateral: 28)
        let boats: [(offset: SIMD3<Float>, yaw: Float)] = [
            ([8, 0, 6], 0.4),
            ([-9, 0, 4], -0.5),
            ([2, 0, -10], 0.2)
        ]
        var parts: [MeshPart] = []
        for boat in boats {
            let placement = ContentPlacement(
                position: centre + boat.offset,
                yaw: boat.yaw
            )
            let local: [MeshPart] = [
                MeshPart.box(size: [2.6, 0.6, 1.2], color: RenderPalette.red)
                    .translated(by: [0, 0.3, 0]),
                MeshPart.frustum(
                    bottomRadius: 1,
                    topRadius: 0,
                    height: 2.2,
                    segments: 3,
                    color: RenderPalette.cream
                )
                .translated(by: [0, 1.7, 0])
            ]
            parts.append(contentsOf: TrackContentKit.placed(local, at: placement))
        }
        return TrackContentKit.merged("Boats", parts)
    }

    private func crates(_ track: TrackDef) -> Entity {
        let placement = TrackContentKit.placement(track, t: 0.07, lateral: 17)
        var local: [MeshPart] = [
            MeshPart.box(size: [1.4, 1.1, 1.4], color: RenderPalette.wood)
                .translated(by: [-1.2, 0.55, 0]),
            MeshPart.box(size: [1.1, 0.9, 1.1], color: RenderPalette.wood)
                .translated(by: [0.4, 0.45, 0.8]),
            MeshPart.box(size: [1.2, 1, 1.2], color: RenderPalette.cream2)
                .translated(by: [0.6, 0.5, -0.9]),
            MeshPart.box(size: [0.9, 0.8, 0.9], color: RenderPalette.wood)
                .translated(by: [1.9, 0.4, 0.3])
        ]
        for index in 0..<3 {
            local.append(
                MeshPart.cylinder(
                    radius: 0.42,
                    height: 1,
                    segments: 10,
                    color: RenderPalette.orange
                )
                .translated(by: [
                    -2.8 - Float(index) * 0.95,
                    0.5,
                    1.4 - Float(index) * 0.3
                ])
            )
        }
        return TrackContentKit.merged(
            "HarborCrates",
            TrackContentKit.placed(local, at: placement)
        )
    }
}
