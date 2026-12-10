import RealityKit
import simd

/// Sunny Town: duck fountain, striped toy shop, wooden bridge and the market
/// stall. Ported from `track.ts` and `decorations.ts`.
struct SunnyTownScene: TrackContentBuilding {
    func makeScene() -> Entity {
        let track = TrackCatalog.def(for: .sunnyTown)
        let scene = Entity()
        scene.name = "SunnyTownContent"

        var random = ContentRandom(seed: track.seed)
        for group in TrackContentKit.scenery(track, random: &random) {
            scene.addChild(group)
        }
        scene.addChild(fountain(track))
        scene.addChild(toyShop(track))
        scene.addChild(TrackContentKit.bridge(track, startT: 0.54, endT: 0.61))
        scene.addChild(
            TrackContentKit.merged(
                "MarketStall",
                TrackContentKit.stall(track, t: 0.19, lateral: -16)
            )
        )
        return scene
    }

    // MARK: - Landmarks

    private func fountain(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        var parts: [MeshPart] = [
            MeshPart.frustum(
                bottomRadius: 3.6,
                topRadius: 3.4,
                height: 0.7,
                segments: 20,
                color: RenderPalette.cream
            )
            .translated(by: [0, 0.35, 0]),
            TrackContentKit.disc(radius: 3, y: 0.72, color: palette.water),
            MeshPart.frustum(
                bottomRadius: 0.6,
                topRadius: 0.42,
                height: 2.1,
                segments: 10,
                color: RenderPalette.cream
            )
            .translated(by: [0, 1.7, 0]),
            MeshPart.frustum(
                bottomRadius: 0.9,
                topRadius: 1.2,
                height: 0.4,
                segments: 14,
                color: RenderPalette.cream
            )
            .translated(by: [0, 2.8, 0])
        ]

        parts.append(
            MeshPart.sphere(
                radius: 0.5,
                segments: 12,
                rings: 10,
                color: RenderPalette.yellow
            )
            .scaled(by: [1.2, 0.9, 1])
            .translated(by: [0, 3.2, 0])
        )
        parts.append(
            MeshPart.sphere(
                radius: 0.28,
                segments: 12,
                rings: 10,
                color: RenderPalette.yellow
            )
            .translated(by: [0.35, 3.65, 0])
        )
        parts.append(
            MeshPart.frustum(
                bottomRadius: 0.12,
                topRadius: 0,
                height: 0.3,
                segments: 8,
                color: RenderPalette.orange
            )
            .rotated(by: simd_quatf(angle: -.pi / 2, axis: [0, 0, 1]))
            .translated(by: [0.65, 3.62, 0])
        )

        let placement = TrackContentKit.placement(track, t: 0.28, lateral: 15)
        return TrackContentKit.merged(
            "Fountain",
            TrackContentKit.placed(parts, at: placement)
        )
    }

    private func toyShop(_ track: TrackDef) -> Entity {
        var parts: [MeshPart] = [
            MeshPart.box(size: [7, 4.2, 5], color: RenderPalette.cream)
                .translated(by: [0, 2.1, 0]),
            MeshPart.frustum(
                bottomRadius: 5.4,
                topRadius: 0,
                height: 2.2,
                segments: 4,
                color: RenderPalette.red
            )
            .rotated(by: simd_quatf(angle: .pi / 4, axis: [0, 1, 0]))
            .translated(by: [0, 5.3, 0])
        ]

        for index in 0..<6 {
            parts.append(
                MeshPart.box(
                    size: [1.15, 0.12, 1.4],
                    color: index % 2 == 0 ? RenderPalette.red : RenderPalette.cream
                )
                .rotated(by: simd_quatf(angle: 0.28, axis: [1, 0, 0]))
                .translated(by: [-2.9 + Float(index) * 1.16, 3, 2.9])
            )
        }

        let pencilRotation = simd_quatf(angle: 0.25, axis: [0, 0, 1])
        parts.append(
            MeshPart.cylinder(
                radius: 0.18,
                height: 3.2,
                segments: 8,
                color: RenderPalette.yellow
            )
            .translated(by: [0, 1.6, 0])
            .rotated(by: pencilRotation)
            .translated(by: [3.3, 3.9, 2.7])
        )
        parts.append(
            MeshPart.frustum(
                bottomRadius: 0.18,
                topRadius: 0,
                height: 0.55,
                segments: 8,
                color: RenderPalette.ink
            )
            .translated(by: [0, 3.47, 0])
            .rotated(by: pencilRotation)
            .translated(by: [3.3, 3.9, 2.7])
        )

        let placement = TrackContentKit.placement(track, t: 0.08, lateral: -22)
        return TrackContentKit.merged(
            "ToyShop",
            TrackContentKit.placed(parts, at: placement)
        )
    }
}
