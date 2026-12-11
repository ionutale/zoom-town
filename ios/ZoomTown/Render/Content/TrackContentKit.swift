import RealityKit
import simd

/// A world-space pose on the circuit: a position and the yaw that points local
/// +Z along the track tangent. Local parts are authored around the origin and
/// then baked into the merged mesh, exactly like the web's `worldParts` helper.
struct ContentPlacement: Sendable {
    let position: SIMD3<Float>
    let yaw: Float
}

/// Shared scenery kit used by all five web tracks. Only the palette, signature
/// landmarks and theme decorations differ; the dense props match
/// `src/lib/game/track.ts` and `decorations.ts`.
@MainActor
enum TrackContentKit {
    // MARK: - Placement

    static func placement(
        _ track: TrackDef,
        t: Float,
        lateral: Float
    ) -> ContentPlacement {
        let sample = track.spline.sample(at: t)
        return ContentPlacement(
            position: sample.position + sample.normal * lateral,
            yaw: atan2(sample.tangent.x, sample.tangent.z)
        )
    }

    static func point(
        _ track: TrackDef,
        t: Float,
        lateral: Float
    ) -> SIMD3<Float> {
        placement(track, t: t, lateral: lateral).position
    }

    static func outside(
        _ track: TrackDef,
        _ position: SIMD3<Float>,
        clearance: Float
    ) -> Bool {
        let projection = track.spline.project(position)
        let centre = track.spline.sample(at: projection.progress).position
        let dx = position.x - centre.x
        let dz = position.z - centre.z
        return (dx * dx + dz * dz).squareRoot() > track.width / 2 + clearance
    }

    static func nearStart(
        _ track: TrackDef,
        _ position: SIMD3<Float>,
        radius: Float
    ) -> Bool {
        let start = track.spline.sample(at: 0).position
        let dx = position.x - start.x
        let dz = position.z - start.z
        return dx * dx + dz * dz < radius * radius
    }

    static func placed(
        _ parts: [MeshPart],
        at placement: ContentPlacement
    ) -> [MeshPart] {
        let rotation = simd_quatf(angle: placement.yaw, axis: [0, 1, 0])
        return parts.map {
            $0.rotated(by: rotation).translated(by: placement.position)
        }
    }

    static func merged(_ name: String, _ parts: [MeshPart]) -> Entity {
        MeshBuilder.makeEntity(name: name, parts: parts, palette: .toyTown)
    }

    /// Sky props are flat and bright: a lit white sphere turns grey on its
    /// shaded side, which reads as a smoke cloud in the App Store capture.
    static func mergedUnlit(_ name: String, _ parts: [MeshPart]) -> Entity {
        MeshBuilder.makeEntity(name: name, parts: parts, palette: .unlit)
    }

    /// A flat water or ground disc, used by the fountains, ponds and harbor.
    static func disc(
        radius: Float,
        y: Float,
        color: SIMD4<Float>
    ) -> MeshPart {
        MeshPart.cylinder(
            radius: radius,
            height: 0.03,
            segments: 24,
            color: color
        )
        .translated(by: [0, y, 0])
    }

    // MARK: - Universal scenery

    /// Hills, trees, houses, lamps, flags, rocks, clouds, flowers, bushes,
    /// benches, birds and the start gantry. Ordered like the web builder so the
    /// seeded scatter sees the same sequence.
    static func scenery(
        _ track: TrackDef,
        random: inout ContentRandom
    ) -> [Entity] {
        [
            hills(track),
            trees(track, random: &random),
            houses(track, random: &random),
            lampPosts(track),
            flags(track),
            rocks(track, random: &random),
            clouds(track),
            flowers(track, random: &random),
            bushes(track, random: &random),
            benches(track),
            birds(track),
            gantry(track)
        ]
    }

    static func hills(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let hills: [(position: SIMD3<Float>, radius: Float, height: Float)] = [
            ([-165, 0, -110], 52, 26),
            ([170, 0, -95], 64, 32),
            ([-150, 0, 140], 58, 22),
            ([155, 0, 150], 70, 30),
            ([0, 0, -150], 60, 28)
        ]
        let parts = hills.map { hill in
            MeshPart.frustum(
                bottomRadius: hill.radius,
                topRadius: 4,
                height: hill.height,
                segments: 8,
                color: palette.ground2
            )
            .translated(by: [hill.position.x, hill.height / 2 - 0.5, hill.position.z])
        }
        return merged("Hills", parts)
    }

    static func trees(_ track: TrackDef, random: inout ContentRandom) -> Entity {
        let palette = track.theme.palette
        var positions: [(x: Float, z: Float, scale: Float)] = []
        for _ in 0..<72 {
            for _ in 0..<20 {
                let x = (random.next() - 0.5) * 160
                let z = (random.next() - 0.5) * 160
                let point = SIMD3<Float>(x, 0, z)
                guard outside(track, point, clearance: 12),
                      !nearStart(track, point, radius: 20) else { continue }
                positions.append((x, z, 0.8 + random.next() * 0.8))
                break
            }
        }

        var parts: [MeshPart] = []
        for tree in positions {
            let scale = tree.scale
            parts.append(
                MeshPart.cylinder(
                    radius: 0.22 * scale,
                    height: 1.5 * scale,
                    segments: 6,
                    color: RenderPalette.wood
                )
                .translated(by: [tree.x, 0.7 * scale, tree.z])
            )
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 1.5 * scale,
                    topRadius: 0,
                    height: 2.6 * scale,
                    segments: 7,
                    color: palette.tree
                )
                .translated(by: [tree.x, 2.1 * scale, tree.z])
            )
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 1.05 * scale,
                    topRadius: 0,
                    height: 2.0 * scale,
                    segments: 7,
                    color: palette.tree2
                )
                .translated(by: [tree.x, 3.4 * scale, tree.z])
            )
        }
        return merged("Trees", parts)
    }

    static func houses(_ track: TrackDef, random: inout ContentRandom) -> Entity {
        let palette = track.theme.palette
        var parts: [MeshPart] = []
        var count = 0
        for _ in 0..<60 where count < 9 {
            let x = (random.next() - 0.5) * 140
            let z = (random.next() - 0.5) * 140
            let point = SIMD3<Float>(x, 0, z)
            guard outside(track, point, clearance: 13),
                  !nearStart(track, point, radius: 24) else { continue }

            parts.append(
                MeshPart.box(size: [4.2, 3, 4.2], color: RenderPalette.cream)
                    .translated(by: [x, 1.5, z])
            )
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 3.4,
                    topRadius: 0,
                    height: 1.9,
                    segments: 4,
                    color: palette.roofs[count % palette.roofs.count]
                )
                .rotated(by: simd_quatf(angle: .pi / 4, axis: [0, 1, 0]))
                .translated(by: [x, 3.85, z])
            )
            parts.append(
                MeshPart.box(size: [1, 1.5, 0.12], color: RenderPalette.wood)
                    .translated(by: [x, 0.75, z + 2.12])
            )
            for side: Float in [-1, 1] {
                parts.append(
                    MeshPart.box(size: [0.75, 0.75, 0.12], color: palette.sky)
                        .translated(by: [x + side * 1.2, 1.95, z + 2.12])
                )
            }
            count += 1
        }
        return merged("Houses", parts)
    }

    static func lampPosts(_ track: TrackDef) -> Entity {
        let count = max(1, Int(track.length / 42))
        var parts: [MeshPart] = []
        for index in 0..<count {
            let t = (Float(index) * 42 + 16) / track.length
            let sample = track.spline.sample(at: t)
            let side: Float = index % 2 == 0 ? 1 : -1
            let position = sample.position
                + sample.normal * (track.width / 2 + 2.2) * side
            parts.append(
                MeshPart.cylinder(
                    radius: 0.1,
                    height: 2.8,
                    segments: 6,
                    color: RenderPalette.inkSoft
                )
                .translated(by: [position.x, 1.4, position.z])
            )
            parts.append(
                MeshPart.sphere(
                    radius: 0.19,
                    segments: 8,
                    rings: 6,
                    color: RenderPalette.gold
                )
                .translated(by: [position.x, 2.9, position.z])
            )
        }
        return merged("Lamps", parts)
    }

    static func flags(_ track: TrackDef) -> Entity {
        let palette = track.theme.palette
        let colors = [
            palette.accent,
            palette.accent2,
            RenderPalette.yellow,
            RenderPalette.cream
        ]
        let count = max(1, Int(track.length / 26))
        var parts: [MeshPart] = []
        for index in 0..<count {
            let t = (Float(index) * 26 + 9) / track.length
            let sample = track.spline.sample(at: t)
            let side: Float = index % 2 == 0 ? -1 : 1
            let position = sample.position
                + sample.normal * (track.width / 2 + 1.2) * side
            let yaw = atan2(sample.tangent.x, sample.tangent.z)
            parts.append(
                MeshPart.cylinder(
                    radius: 0.035,
                    height: 1.8,
                    segments: 5,
                    color: RenderPalette.cream
                )
                .translated(by: [position.x, 0.9, position.z])
            )
            parts.append(
                MeshPart.box(size: [0.72, 0.42, 0.04], color: colors[index % colors.count])
                    .rotated(by: simd_quatf(angle: yaw, axis: [0, 1, 0]))
                    .translated(by: [position.x, 1.55, position.z])
            )
        }
        return merged("Flags", parts)
    }

    static func rocks(_ track: TrackDef, random: inout ContentRandom) -> Entity {
        let palette = track.theme.palette
        var parts: [MeshPart] = []
        var count = 0
        for _ in 0..<50 where count < 22 {
            let x = (random.next() - 0.5) * 150
            let z = (random.next() - 0.5) * 150
            guard outside(track, SIMD3<Float>(x, 0, z), clearance: 2) else { continue }
            parts.append(
                MeshPart.sphere(
                    radius: 0.6,
                    segments: 6,
                    rings: 4,
                    color: palette.ground2
                )
                .scaled(by: [1, 0.7, 1])
                .translated(by: [x, 0.35, z])
            )
            count += 1
        }
        return merged("Rocks", parts)
    }

    static func clouds(_ track: TrackDef) -> Entity {
        let centre = track.spline.sample(at: 0).position
        let clusters: [(offset: SIMD3<Float>, scale: Float)] = [
            ([-38, 20, -32], 1.3),
            ([6, 24, -48], 1.6),
            ([40, 19, 14], 1.1),
            ([-55, 22, 36], 1.2),
            ([58, 18, -8], 1.0)
        ]
        let puffs: [(offset: SIMD3<Float>, radius: Float)] = [
            ([0, 0, 0], 2.2),
            ([2.2, 0.3, 0.4], 1.6),
            ([-2.1, 0.1, -0.3], 1.5),
            ([0.8, 0.9, -0.2], 1.2)
        ]
        var parts: [MeshPart] = []
        for cluster in clusters {
            for puff in puffs {
                parts.append(
                    MeshPart.sphere(
                        radius: puff.radius,
                        segments: 10,
                        rings: 8,
                        color: RenderPalette.white
                    )
                    .scaled(by: [cluster.scale, cluster.scale, cluster.scale])
                    .translated(by: centre + cluster.offset + puff.offset * cluster.scale)
                )
            }
        }
        return mergedUnlit("Clouds", parts)
    }

    static func flowers(_ track: TrackDef, random: inout ContentRandom) -> Entity {
        let palette = track.theme.palette
        let colors = [
            RenderPalette.yellow,
            RenderPalette.pink,
            palette.accent2,
            RenderPalette.cream
        ]
        var positions: [SIMD3<Float>] = []
        for _ in 0..<140 where positions.count < 90 {
            let x = (random.next() - 0.5) * 130
            let z = (random.next() - 0.5) * 130
            guard outside(track, SIMD3<Float>(x, 0, z), clearance: 1.2) else { continue }
            positions.append([x, 0, z])
        }

        var parts: [MeshPart] = []
        for (index, position) in positions.enumerated() {
            parts.append(
                MeshPart.sphere(
                    radius: 0.16,
                    segments: 6,
                    rings: 5,
                    color: colors[index % colors.count]
                )
                .translated(by: [position.x, 0.18, position.z])
            )
        }
        return merged("Flowers", parts)
    }

    static func bushes(_ track: TrackDef, random: inout ContentRandom) -> Entity {
        let palette = track.theme.palette
        var positions: [(position: SIMD3<Float>, scale: Float)] = []
        for _ in 0..<90 where positions.count < 46 {
            let x = (random.next() - 0.5) * 150
            let z = (random.next() - 0.5) * 150
            let point = SIMD3<Float>(x, 0, z)
            guard outside(track, point, clearance: 2.6),
                  !nearStart(track, point, radius: 17) else { continue }
            positions.append((point, 0.7 + random.next() * 0.8))
        }

        let parts = positions.map { bush in
            MeshPart.sphere(
                radius: 0.8,
                segments: 6,
                rings: 4,
                color: palette.tree2
            )
            .scaled(by: [bush.scale * 1.2, bush.scale * 0.66, bush.scale])
            .translated(by: [bush.position.x, 0.45 * bush.scale, bush.position.z])
        }
        return merged("Bushes", parts)
    }

    static func benches(_ track: TrackDef) -> Entity {
        let count = 7
        var parts: [MeshPart] = []
        for index in 0..<count {
            let t = 0.1 + (Float(index) / Float(count)) * 0.82
            let side: Float = index % 2 == 0 ? 1 : -1
            let sample = track.spline.sample(at: t)
            let position = sample.position
                + sample.normal * (track.width / 2 + 2.9) * side
            let facing = sample.normal * -side
            let placement = ContentPlacement(
                position: position,
                yaw: atan2(facing.x, facing.z)
            )
            let local: [MeshPart] = [
                MeshPart.box(size: [2.3, 0.14, 0.72], color: RenderPalette.wood)
                    .translated(by: [0, 0.92, 0]),
                MeshPart.box(size: [2.3, 0.52, 0.12], color: RenderPalette.wood)
                    .translated(by: [0, 1.26, -0.36]),
                MeshPart.box(size: [0.16, 0.86, 0.64], color: RenderPalette.wood)
                    .translated(by: [-0.98, 0.43, 0]),
                MeshPart.box(size: [0.16, 0.86, 0.64], color: RenderPalette.wood)
                    .translated(by: [0.98, 0.43, 0])
            ]
            parts.append(contentsOf: placed(local, at: placement))
        }
        return merged("Benches", parts)
    }

    static func birds(_ track: TrackDef) -> Entity {
        let anchors: [(t: Float, lateral: Float, height: Float)] = [
            (0.1, -6, 10),
            (0.45, 7, 11.6),
            (0.75, -6, 13.2)
        ]
        let offsets: [(Float, Float)] = [
            (0, 0),
            (2.6, -1.8),
            (-2.6, -1.8),
            (5.2, -3.6)
        ]
        let wing = MeshPart.box(
            size: [1.35, 0.07, 0.3],
            color: RenderPalette.ink
        )
        let left = wing
            .rotated(by: simd_quatf(angle: 0.28, axis: [0, 0, 1]))
            .translated(by: [-0.72, 0, 0])
        let right = wing
            .rotated(by: simd_quatf(angle: -0.28, axis: [0, 0, 1]))
            .translated(by: [0.72, 0, 0])
        let yaw = simd_quatf(angle: 0.6, axis: [0, 1, 0])

        var parts: [MeshPart] = []
        for anchor in anchors {
            let base = point(track, t: anchor.t, lateral: anchor.lateral)
            for offset in offsets {
                let position = SIMD3<Float>(
                    base.x + offset.0,
                    anchor.height + abs(offset.0) * 0.25,
                    base.z + offset.1
                )
                parts.append(left.rotated(by: yaw).translated(by: position))
                parts.append(right.rotated(by: yaw).translated(by: position))
            }
        }
        return merged("Birds", parts)
    }

    static func gantry(_ track: TrackDef) -> Entity {
        let placement = placement(track, t: 0.04, lateral: 0)
        let halfWidth = track.width / 2
        var parts: [MeshPart] = []
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.box(size: [0.38, 5.8, 0.38], color: RenderPalette.cream)
                    .translated(by: [side * (halfWidth + 0.6), 2.9, 0])
            )
            parts.append(
                MeshPart.box(size: [0.4, 0.9, 0.4], color: RenderPalette.red)
                    .translated(by: [side * (halfWidth + 0.6), 3.5, 0])
            )
        }
        parts.append(
            MeshPart.box(size: [track.width + 2.6, 0.72, 0.7], color: RenderPalette.cream)
                .translated(by: [0, 5.55, 0])
        )
        parts.append(
            MeshPart.box(size: [track.width + 2.6, 0.22, 0.74], color: RenderPalette.red)
                .translated(by: [0, 5.55, 0])
        )
        for x: Float in [-3, 0, 3] {
            parts.append(
                MeshPart.sphere(
                    radius: 0.34,
                    segments: 12,
                    rings: 10,
                    color: RenderPalette.gold
                )
                .translated(by: [x, 5.9, 0.1])
            )
        }
        return merged("Gantry", placed(parts, at: placement))
    }

    // MARK: - Shared landmarks

    /// The wooden bridge and stream used by Sunny Town and Park Loop.
    static func bridge(
        _ track: TrackDef,
        startT: Float,
        endT: Float
    ) -> Entity {
        let count = 22
        var parts: [MeshPart] = []
        for index in 0...count {
            let t = startT + (endT - startT) * Float(index) / Float(count)
            let sample = track.spline.sample(at: t)
            let yaw = atan2(sample.tangent.x, sample.tangent.z)
            for side: Float in [-1, 1] {
                let position = sample.position
                    + sample.normal * (track.width / 2 - 0.15) * side
                parts.append(
                    MeshPart.box(
                        size: [0.18, 1.1, 0.18],
                        color: RenderPalette.wood
                    )
                    .translated(by: [position.x, 0.55, position.z])
                )
                if index % 2 == 0 {
                    parts.append(
                        MeshPart.box(
                            size: [0.12, 0.12, 1.4],
                            color: RenderPalette.wood
                        )
                        .rotated(by: simd_quatf(angle: yaw, axis: [0, 1, 0]))
                        .translated(by: [position.x, 1, position.z])
                    )
                }
            }
        }

        let middle = track.spline.sample(at: (startT + endT) / 2)
        let stream = middle.position + middle.normal * 4
        parts.append(
            MeshPart.plane(
                width: 30,
                depth: 18,
                color: RenderPalette.water
            )
            .translated(by: [stream.x, -0.02, stream.z])
        )
        return merged("Bridge", parts)
    }

    // MARK: - Shared decoration kit

    /// A market or picnic-like table with four posts and a striped awning.
    static func stall(
        _ track: TrackDef,
        t: Float,
        lateral: Float
    ) -> [MeshPart] {
        let placement = placement(track, t: t, lateral: lateral)
        var parts: [MeshPart] = [
            MeshPart.box(size: [4.2, 1, 1.6], color: RenderPalette.cream2)
                .translated(by: [0, 0.5, 0])
        ]
        for x: Float in [-1.9, 1.9] {
            for z: Float in [-0.6, 0.6] {
                parts.append(
                    MeshPart.box(size: [0.14, 2.6, 0.14], color: RenderPalette.wood)
                        .translated(by: [x, 1.3, z])
                )
            }
        }
        for index in 0..<4 {
            parts.append(
                MeshPart.box(
                    size: [1.1, 0.12, 2.1],
                    color: index % 2 == 0 ? RenderPalette.red : RenderPalette.cream
                )
                .translated(by: [-1.65 + Float(index) * 1.1, 2.68, 0.05])
            )
        }
        parts.append(
            MeshPart.box(size: [0.8, 0.5, 0.7], color: RenderPalette.orange)
                .translated(by: [-1.1, 1.25, 0.1])
        )
        parts.append(
            MeshPart.box(size: [0.7, 0.4, 0.6], color: RenderPalette.yellow)
                .translated(by: [0.1, 1.2, 0.15])
        )
        parts.append(
            MeshPart.box(size: [0.9, 0.35, 0.5], color: RenderPalette.teal)
                .translated(by: [1.2, 1.17, 0.1])
        )
        return placed(parts, at: placement)
    }
}
