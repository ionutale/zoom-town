import RealityKit
import simd

/// Dino Valley: volcano, bone arch, giant ferns and dino nests. Ported from
/// `track.ts` and `decorations.ts`.
struct DinoValleyScene: TrackContentBuilding {
    func makeScene() -> Entity {
        let track = TrackCatalog.def(for: .dinoValley)
        let scene = Entity()
        scene.name = "DinoValleyContent"

        var random = ContentRandom(seed: track.seed)
        for group in TrackContentKit.scenery(track, random: &random) {
            scene.addChild(group)
        }
        scene.addChild(volcano(track))
        scene.addChild(bones(track))
        scene.addChild(ferns(track))
        scene.addChild(nests(track))
        return scene
    }

    // MARK: - Landmarks

    private func volcano(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let centre = TrackContentKit.point(track, t: 0.24, lateral: 30)
        let parts: [MeshPart] = [
            MeshPart.frustum(
                bottomRadius: 13,
                topRadius: 2.4,
                height: 18,
                segments: 8,
                color: palette.ground2
            )
            .translated(by: [centre.x, 9, centre.z]),
            MeshPart.frustum(
                bottomRadius: 4.2,
                topRadius: 3.2,
                height: 1.2,
                segments: 8,
                color: RenderPalette.red
            )
            .translated(by: [centre.x, 18.2, centre.z]),
            MeshPart.sphere(
                radius: 3.4,
                segments: 10,
                rings: 8,
                color: RenderPalette.color(0xFFF6E3, alpha: 0.55)
            )
            .scaled(by: [1.4, 0.7, 1.4])
            .translated(by: [centre.x, 22, centre.z])
        ]
        return TrackContentKit.merged("Volcano", parts)
    }

    private func bones(_ track: TrackDef) -> Entity {
        let centre = TrackContentKit.point(track, t: 0.035, lateral: -14)
        var parts: [MeshPart] = []
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.cylinder(
                    radius: 0.22,
                    height: 4.2,
                    segments: 6,
                    color: RenderPalette.cream
                )
                .translated(by: [centre.x + side * 1.8, 2.1, centre.z])
            )
            for end: Float in [-1, 1] {
                parts.append(
                    MeshPart.sphere(
                        radius: 0.34,
                        segments: 8,
                        rings: 6,
                        color: RenderPalette.cream
                    )
                    .translated(by: [centre.x + side * 1.8, 2.1 + end * 2.1, centre.z])
                )
            }
        }
        parts.append(
            MeshPart.cylinder(
                radius: 0.2,
                height: 4.2,
                segments: 6,
                color: RenderPalette.cream
            )
            .rotated(by: simd_quatf(angle: .pi / 2, axis: [0, 0, 1]))
            .translated(by: [centre.x, 4.1, centre.z])
        )
        return TrackContentKit.merged("Bones", parts)
    }

    private func ferns(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        var parts: [MeshPart] = []
        for index in 0..<6 {
            let base = TrackContentKit.point(
                track,
                t: 0.1 + Float(index) * 0.13,
                lateral: index % 2 == 0 ? 16 : -18
            )
            parts.append(contentsOf: Self.fernParts(at: base, color: palette.tree))
        }
        return TrackContentKit.merged("Ferns", parts)
    }

    /// One fern is six fronds that lean out from the crown and fan around the
    /// vertical axis. Rotating a single cone through a full turn about Z
    /// produced a flat vertical pinwheel; the fixed tilt plus Y spin gives a
    /// radial plant that reads from every chase angle.
    static func fernParts(
        at base: SIMD3<Float>,
        color: SIMD4<Float>,
        count: Int = 6
    ) -> [MeshPart] {
        let fronds = max(3, count)
        return (0..<fronds).map { index in
            MeshPart.frustum(
                bottomRadius: 0.35,
                topRadius: 0,
                height: 3.2,
                segments: 4,
                color: color
            )
            .rotated(by: simd_quatf(angle: .pi / 4, axis: [1, 0, 0]))
            .rotated(by: simd_quatf(
                angle: Float(index) / Float(fronds) * 2 * .pi,
                axis: [0, 1, 0]
            ))
            .translated(by: [base.x, 1.4, base.z])
        }
    }

    private func nests(_ track: TrackDef) -> Entity {
        let spots: [(t: Float, lateral: Float)] = [
            (0.22, 12),
            (0.55, -13),
            (0.79, 11)
        ]
        var parts: [MeshPart] = []
        for spot in spots {
            let placement = TrackContentKit.placement(
                track,
                t: spot.t,
                lateral: spot.lateral
            )
            var local: [MeshPart] = [
                MeshPart.frustum(
                    bottomRadius: 1.1,
                    topRadius: 1.25,
                    height: 0.3,
                    segments: 12,
                    color: RenderPalette.wood
                )
                .translated(by: [0, 0.15, 0])
            ]
            for index in 0..<3 {
                let angle = Float(index) / 3 * 2 * .pi
                local.append(
                    MeshPart.sphere(
                        radius: 0.3,
                        segments: 8,
                        rings: 6,
                        color: RenderPalette.cream
                    )
                    .scaled(by: [1, 1.35, 1])
                    .translated(by: [
                        cos(angle) * 0.42,
                        0.5,
                        sin(angle) * 0.42
                    ])
                )
            }
            parts.append(contentsOf: TrackContentKit.placed(local, at: placement))
        }
        return TrackContentKit.merged("DinoNests", parts)
    }
}
