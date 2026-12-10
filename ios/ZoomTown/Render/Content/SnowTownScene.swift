import RealityKit
import simd

/// Snow Town: the iOS-only winter circuit. The shared base draws the road,
/// curbs, guardrails and start line; this scene adds the cold scenery: a pine
/// forest, ploughed snow banks, the ice arch, a chalet, snowmen, a frozen pond
/// and the ice castle that marks the far side of the lap.
///
/// Every prop is built from `MeshPart` primitives and merged per colour, so the
/// circuit costs a handful of draw parts and no runtime assets.
struct SnowTownScene: TrackContentBuilding {
    func makeScene() -> Entity {
        let track = TrackCatalog.def(for: .snowTown)
        let scene = Entity()
        scene.name = "SnowTownContent"

        var random = ContentRandom(seed: track.seed)
        scene.addChild(TrackContentKit.hills(track))
        scene.addChild(pineForest(track, random: &random))
        scene.addChild(snowBanks(track, random: &random))
        scene.addChild(TrackContentKit.lampPosts(track))
        scene.addChild(TrackContentKit.flags(track))
        scene.addChild(TrackContentKit.rocks(track, random: &random))
        scene.addChild(TrackContentKit.clouds(track))
        scene.addChild(iceArch(track))
        scene.addChild(chalet(track))
        scene.addChild(snowmen(track))
        scene.addChild(frozenPond(track))
        scene.addChild(iceCastle(track))
        scene.addChild(TrackContentKit.gantry(track))
        return scene
    }

    // MARK: - Forest and banks

    /// A dense evergreen belt outside the rails, with a snow cap on every pine.
    /// Positions come from the shared seeded random so the forest is stable
    /// between launches without a stored asset.
    private func pineForest(
        _ track: TrackDef,
        random: inout ContentRandom
    ) -> Entity {
        let palette = track.theme.palette
        let keepClear = [
            TrackContentKit.point(track, t: 0.08, lateral: -21),
            TrackContentKit.point(track, t: 0.20, lateral: 13),
            TrackContentKit.point(track, t: 0.68, lateral: -25),
            TrackContentKit.point(track, t: 0.90, lateral: -24)
        ]

        var positions: [(x: Float, z: Float, scale: Float)] = []
        for _ in 0..<260 where positions.count < 92 {
            let x = (random.next() - 0.5) * 220
            let z = (random.next() - 0.5) * 200
            let point = SIMD3<Float>(x, 0, z)
            guard TrackContentKit.outside(track, point, clearance: 6),
                  !TrackContentKit.nearStart(track, point, radius: 18),
                  keepClear.allSatisfy({ simd_distance($0, point) > 11 })
            else { continue }
            positions.append((x, z, 0.75 + random.next() * 0.85))
        }

        var parts: [MeshPart] = []
        for pine in positions {
            let scale = pine.scale
            parts.append(
                MeshPart.cylinder(
                    radius: 0.16 * scale,
                    height: 1.2 * scale,
                    segments: 5,
                    color: RenderPalette.wood
                )
                .translated(by: [pine.x, 0.6 * scale, pine.z])
            )
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 1.35 * scale,
                    topRadius: 0.08 * scale,
                    height: 2.5 * scale,
                    segments: 7,
                    color: palette.tree
                )
                .translated(by: [pine.x, 1.9 * scale, pine.z])
            )
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 0.98 * scale,
                    topRadius: 0.05 * scale,
                    height: 1.9 * scale,
                    segments: 7,
                    color: palette.tree
                )
                .translated(by: [pine.x, 3.05 * scale, pine.z])
            )
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 0.6 * scale,
                    topRadius: 0,
                    height: 1.25 * scale,
                    segments: 7,
                    color: palette.tree2
                )
                .translated(by: [pine.x, 3.95 * scale, pine.z])
            )
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 0.4 * scale,
                    topRadius: 0,
                    height: 0.55 * scale,
                    segments: 7,
                    color: RenderPalette.cream
                )
                .translated(by: [pine.x, 4.45 * scale, pine.z])
            )
        }
        return TrackContentKit.merged("PineForest", parts)
    }

    /// Low ploughed snow along both rails, with a cooler shadow drift behind
    /// each mound so the white edge still reads against the snow ground.
    private func snowBanks(
        _ track: TrackDef,
        random: inout ContentRandom
    ) -> Entity {
        let palette = track.theme.palette
        let count = max(12, Int(track.length / 8))
        var parts: [MeshPart] = []

        for index in 0..<count {
            let t = (Float(index) + 0.5) / Float(count)
            let sample = track.spline.sample(at: t)
            for side: Float in [-1, 1] {
                let offset = track.width / 2 + 1.2 + random.next() * 0.7
                let position = sample.position + sample.normal * (offset * side)
                let length = 1.5 + random.next() * 1.1
                let height = 0.34 + random.next() * 0.16
                let shadow = sample.position + sample.normal * ((offset + 0.55) * side)
                parts.append(
                    MeshPart.sphere(
                        radius: 1,
                        segments: 8,
                        rings: 4,
                        color: RenderPalette.cream
                    )
                    .scaled(by: [length, height, 0.85 + random.next() * 0.4])
                    .translated(by: [position.x, height * 0.32, position.z])
                )
                parts.append(
                    MeshPart.sphere(
                        radius: 1,
                        segments: 7,
                        rings: 4,
                        color: palette.ground2
                    )
                    .scaled(by: [length * 0.9, height * 0.5, 0.7])
                    .translated(by: [shadow.x, 0.02, shadow.z])
                )
            }
        }
        return TrackContentKit.merged("SnowBanks", parts)
    }

    // MARK: - Landmarks

    /// A blocky ice portal across the east sweeper. The stepped lintel and
    /// hanging icicles make a silhouette the child can spot from the start.
    private func iceArch(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let placement = TrackContentKit.placement(track, t: 0.5, lateral: 0)
        var parts: [MeshPart] = []

        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.box(size: [1.2, 5.4, 1.4], color: palette.accent)
                    .translated(by: [side * 5.35, 2.7, 0])
            )
            parts.append(
                MeshPart.box(size: [1.5, 0.5, 1.7], color: palette.water)
                    .translated(by: [side * 5.35, 0.25, 0])
            )
        }
        parts.append(
            MeshPart.box(size: [12.4, 1, 1.6], color: palette.accent)
                .translated(by: [0, 5.9, 0])
        )
        parts.append(
            MeshPart.box(size: [9.4, 0.55, 1.5], color: palette.water)
                .translated(by: [0, 6.65, 0])
        )
        parts.append(
            MeshPart.box(size: [5.6, 0.5, 1.4], color: palette.accent)
                .translated(by: [0, 7.15, 0])
        )
        parts.append(
            MeshPart.box(size: [12.8, 0.28, 1.9], color: RenderPalette.cream)
                .translated(by: [0, 6.5, 0])
        )
        parts.append(
            MeshPart.box(size: [9.8, 0.24, 1.75], color: RenderPalette.cream)
                .translated(by: [0, 6.98, 0])
        )
        for x: Float in [-3.8, -2.3, -0.6, 1.2, 2.9, 4.1] {
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 0.17,
                    topRadius: 0,
                    height: 0.7,
                    segments: 6,
                    color: palette.water
                )
                .rotated(by: simd_quatf(angle: .pi, axis: [1, 0, 0]))
                .translated(by: [x, 5.2, 0])
            )
        }
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.sphere(
                    radius: 1,
                    segments: 8,
                    rings: 4,
                    color: RenderPalette.cream
                )
                .scaled(by: [1.9, 0.5, 1.4])
                .translated(by: [side * 5.35, 0.2, 0.8])
            )
        }
        return TrackContentKit.merged(
            "IceArch",
            TrackContentKit.placed(parts, at: placement)
        )
    }

    /// A wooden chalet with a snow-covered pyramid roof, shutters and a warm
    /// window glow. It sits inside the first bend, clear of the racing line.
    private func chalet(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let placement = TrackContentKit.placement(track, t: 0.08, lateral: -21)
        var parts: [MeshPart] = [
            MeshPart.box(size: [7.4, 0.5, 5.4], color: RenderPalette.inkSoft)
                .translated(by: [0, 0.25, 0]),
            MeshPart.box(size: [7.2, 3.2, 5.2], color: RenderPalette.cream2)
                .translated(by: [0, 1.6, 0]),
            MeshPart.box(size: [7.8, 0.22, 5.8], color: RenderPalette.wood)
                .translated(by: [0, 3.3, 0]),
            MeshPart.frustum(
                bottomRadius: 6,
                topRadius: 0,
                height: 2.6,
                segments: 4,
                color: RenderPalette.cream
            )
            .rotated(by: simd_quatf(angle: .pi / 4, axis: [0, 1, 0]))
            .translated(by: [0, 4.7, 0])
        ]

        for x: Float in [-3.4, 3.4] {
            for z: Float in [-2.4, 2.4] {
                parts.append(
                    MeshPart.box(size: [0.28, 3.2, 0.28], color: RenderPalette.wood)
                        .translated(by: [x, 1.6, z])
                )
            }
        }

        // Chimney, its snow cap and the front door.
        parts.append(
            MeshPart.box(size: [0.7, 1.9, 0.7], color: palette.roofs[1])
                .translated(by: [2.1, 5.3, -1.2])
        )
        parts.append(
            MeshPart.box(size: [0.92, 0.18, 0.92], color: RenderPalette.cream)
                .translated(by: [2.1, 6.3, -1.2])
        )
        parts.append(
            MeshPart.box(size: [1.3, 2, 0.16], color: RenderPalette.wood)
                .translated(by: [0, 1.2, 2.66])
        )

        // Two warm windows with red shutters.
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.box(size: [0.92, 0.92, 0.14], color: RenderPalette.gold)
                    .translated(by: [side * 2.1, 2, 2.64])
            )
            for shutter: Float in [-1, 1] {
                parts.append(
                    MeshPart.box(size: [0.28, 1.02, 0.12], color: RenderPalette.red)
                        .translated(by: [side * 2.1 + shutter * 0.66, 2, 2.64])
                )
            }
        }

        // A short balcony over the door.
        parts.append(
            MeshPart.box(size: [4.4, 0.14, 0.16], color: RenderPalette.wood)
                .translated(by: [0, 2.72, 2.9])
        )
        for x: Float in [-2, -1.2, -0.4, 0.4, 1.2, 2] {
            parts.append(
                MeshPart.box(size: [0.1, 0.7, 0.1], color: RenderPalette.wood)
                    .translated(by: [x, 2.38, 2.9])
            )
        }
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.sphere(
                    radius: 1,
                    segments: 8,
                    rings: 4,
                    color: RenderPalette.cream
                )
                .scaled(by: [1.3, 0.28, 1])
                .translated(by: [side * 3.4, 3.42, 2.78])
            )
        }
        return TrackContentKit.merged(
            "Chalet",
            TrackContentKit.placed(parts, at: placement)
        )
    }

    private func snowmen(_ track: TrackDef) -> Entity {
        let spots: [(t: Float, lateral: Float, scale: Float)] = [
            (0.20, 13, 1),
            (0.62, 13, 0.72),
            (0.84, -15, 0.62)
        ]
        var parts: [MeshPart] = []
        for spot in spots {
            let placement = TrackContentKit.placement(
                track,
                t: spot.t,
                lateral: spot.lateral
            )
            let local = snowmanParts().map {
                $0.scaled(by: [spot.scale, spot.scale, spot.scale])
            }
            parts.append(contentsOf: TrackContentKit.placed(local, at: placement))
        }
        return TrackContentKit.merged("Snowman", parts)
    }

    /// Three snow spheres, a carrot nose, coal buttons, twig arms, a red scarf
    /// and a top hat, all authored around the local origin.
    private func snowmanParts() -> [MeshPart] {
        let snow = RenderPalette.cream
        let coal = RenderPalette.ink
        var parts: [MeshPart] = [
            MeshPart.sphere(radius: 1, segments: 12, rings: 8, color: snow)
                .scaled(by: [1.1, 1, 1.1])
                .translated(by: [0, 1, 0]),
            MeshPart.sphere(radius: 0.72, segments: 12, rings: 8, color: snow)
                .translated(by: [0, 2.15, 0]),
            MeshPart.sphere(radius: 0.5, segments: 12, rings: 8, color: snow)
                .translated(by: [0, 3.05, 0])
        ]

        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.sphere(radius: 0.055, segments: 6, rings: 4, color: coal)
                    .translated(by: [side * 0.17, 3.18, 0.44])
            )
        }
        parts.append(
            MeshPart.frustum(
                bottomRadius: 0.09,
                topRadius: 0,
                height: 0.5,
                segments: 8,
                color: RenderPalette.orange
            )
            .rotated(by: simd_quatf(angle: .pi / 2, axis: [1, 0, 0]))
            .translated(by: [0, 3.05, 0.62])
        )

        let buttons: [(y: Float, z: Float)] = [
            (2.32, 0.68),
            (2.02, 0.62),
            (1.52, 1.03)
        ]
        for button in buttons {
            parts.append(
                MeshPart.sphere(radius: 0.075, segments: 6, rings: 4, color: coal)
                    .translated(by: [0, button.y, button.z])
            )
        }

        // Twig arms angled up and out.
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.cylinder(
                    radius: 0.055,
                    height: 1.9,
                    segments: 5,
                    color: RenderPalette.wood
                )
                .rotated(by: simd_quatf(angle: -side * 1.05, axis: [0, 0, 1]))
                .translated(by: [side * 0.95, 2.45, 0])
            )
        }

        // Scarf band and two trailing tails.
        parts.append(
            MeshPart.cylinder(
                radius: 0.56,
                height: 0.22,
                segments: 12,
                color: RenderPalette.red
            )
            .translated(by: [0, 2.67, 0])
        )
        parts.append(
            MeshPart.box(size: [0.24, 0.55, 0.12], color: RenderPalette.red)
                .rotated(by: simd_quatf(angle: 0.4, axis: [0, 1, 0]))
                .translated(by: [0.46, 2.4, 0.26])
        )
        parts.append(
            MeshPart.box(size: [0.2, 0.4, 0.1], color: RenderPalette.red)
                .rotated(by: simd_quatf(angle: 0.55, axis: [0, 1, 0]))
                .translated(by: [0.56, 2.13, 0.32])
        )

        // Top hat with a little snow on the crown.
        parts.append(
            MeshPart.cylinder(radius: 0.4, height: 0.1, segments: 12, color: coal)
                .translated(by: [0, 3.53, 0])
        )
        parts.append(
            MeshPart.cylinder(radius: 0.28, height: 0.46, segments: 12, color: coal)
                .translated(by: [0, 3.8, 0])
        )
        parts.append(
            MeshPart.cylinder(radius: 0.3, height: 0.08, segments: 12, color: snow)
                .translated(by: [0, 4.04, 0])
        )
        return parts
    }

    /// A frozen pond inside the loop: a snow rim, a flat ice disc, dark cracks
    /// and a few ice blocks the car can never reach.
    private func frozenPond(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let centre = TrackContentKit.point(track, t: 0.68, lateral: -25)

        var parts: [MeshPart] = [
            TrackContentKit.disc(radius: 9.8, y: 0.01, color: RenderPalette.cream)
                .translated(by: [centre.x, 0, centre.z]),
            TrackContentKit.disc(radius: 9.1, y: 0.05, color: palette.water)
                .translated(by: [centre.x, 0, centre.z])
        ]

        let cracks: [(offset: SIMD3<Float>, length: Float, yaw: Float)] = [
            ([-2.6, 0, 1.4], 4.6, 0.5),
            ([1.8, 0, 2.8], 3.4, -0.8),
            ([3.4, 0, -1.4], 4.2, 1.2),
            ([-1.2, 0, -3.2], 3.8, 0.15),
            ([-4, 0, -2], 3, -0.4),
            ([0.4, 0, 0.2], 2.6, 0.9)
        ]
        for crack in cracks {
            parts.append(
                MeshPart.box(size: [crack.length, 0.02, 0.09], color: RenderPalette.inkSoft)
                    .rotated(by: simd_quatf(angle: crack.yaw, axis: [0, 1, 0]))
                    .translated(by: centre + crack.offset + [0, 0.07, 0])
            )
        }

        let chunks: [(offset: SIMD3<Float>, size: SIMD3<Float>, yaw: Float)] = [
            ([-7.4, 0, 2.2], [1.6, 0.7, 1.1], 0.4),
            ([7.6, 0, -1.6], [1.2, 0.55, 0.9], -0.7),
            ([5.2, 0, 5.4], [1.9, 0.6, 1.2], 1.1)
        ]
        for chunk in chunks {
            parts.append(
                MeshPart.box(size: chunk.size, color: palette.accent)
                    .rotated(by: simd_quatf(angle: chunk.yaw, axis: [0, 1, 0]))
                    .translated(by: centre + chunk.offset + [0, chunk.size.y / 2, 0])
            )
        }

        for index in 0..<14 {
            let angle = Float(index) / 14 * 2 * .pi
            parts.append(
                MeshPart.sphere(
                    radius: 1,
                    segments: 7,
                    rings: 4,
                    color: RenderPalette.cream
                )
                .scaled(by: [1.1, 0.28, 0.75])
                .translated(by: [
                    centre.x + cos(angle) * 9.5,
                    0.1,
                    centre.z + sin(angle) * 9.5
                ])
            )
        }
        return TrackContentKit.merged("FrozenPond", parts)
    }

    /// The signature landmark: a stepped ice castle on the west side. Three
    /// towers, a snow-capped spire and two red pennants break the skyline.
    private func iceCastle(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let placement = TrackContentKit.placement(track, t: 0.9, lateral: -24)
        var parts: [MeshPart] = [
            MeshPart.cylinder(
                radius: 2.2,
                height: 9,
                segments: 12,
                color: palette.accent
            )
            .translated(by: [0, 4.5, 0]),
            MeshPart.frustum(
                bottomRadius: 2.9,
                topRadius: 0,
                height: 3.6,
                segments: 12,
                color: RenderPalette.cream
            )
            .translated(by: [0, 10.8, 0])
        ]

        // Four corner towers.
        for x: Float in [-3.2, 3.2] {
            for z: Float in [-2.7, 2.7] {
                parts.append(
                    MeshPart.cylinder(
                        radius: 1.15,
                        height: 6,
                        segments: 10,
                        color: palette.water
                    )
                    .translated(by: [x, 3, z])
                )
                parts.append(
                    MeshPart.frustum(
                        bottomRadius: 1.6,
                        topRadius: 0,
                        height: 2.2,
                        segments: 10,
                        color: RenderPalette.cream
                    )
                    .translated(by: [x, 7.1, z])
                )
            }
        }

        // Curtain walls and battlements.
        for z: Float in [-2.7, 2.7] {
            parts.append(
                MeshPart.box(size: [6.4, 3.4, 0.55], color: palette.water)
                    .translated(by: [0, 1.7, z])
            )
            for x: Float in stride(from: -2.7, through: 2.7, by: 1.1) {
                parts.append(
                    MeshPart.box(size: [0.55, 0.55, 0.7], color: palette.accent)
                        .translated(by: [x, 3.65, z])
                )
            }
        }
        for x: Float in [-3.2, 3.2] {
            parts.append(
                MeshPart.box(size: [0.55, 3.4, 5.4], color: palette.water)
                    .translated(by: [x, 1.7, 0])
            )
        }

        // Gate, lit windows and a snow drift at the door.
        parts.append(
            MeshPart.box(size: [1.9, 2.5, 0.24], color: RenderPalette.ink)
                .translated(by: [0, 1.25, 2.78])
        )
        for x: Float in [-1.9, 1.9] {
            parts.append(
                MeshPart.box(size: [0.5, 0.8, 0.16], color: RenderPalette.gold)
                    .translated(by: [x, 4.4, 2.0])
            )
        }
        parts.append(
            MeshPart.sphere(
                radius: 1,
                segments: 8,
                rings: 4,
                color: RenderPalette.cream
            )
            .scaled(by: [2.4, 0.45, 1.5])
            .translated(by: [0, 0.15, 3.0])
        )

        // Two pennants on the front towers.
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.cylinder(
                    radius: 0.05,
                    height: 1.7,
                    segments: 5,
                    color: RenderPalette.cream
                )
                .translated(by: [side * 3.2, 8.9, 2.7])
            )
            parts.append(
                MeshPart.box(size: [0.8, 0.36, 0.06], color: RenderPalette.red)
                    .rotated(by: simd_quatf(angle: 0.2, axis: [0, 1, 0]))
                    .translated(by: [side * 3.2 + side * 0.45, 9.5, 2.7])
            )
        }
        return TrackContentKit.merged(
            "IceCastle",
            TrackContentKit.placed(parts, at: placement)
        )
    }
}
