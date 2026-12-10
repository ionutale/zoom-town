import RealityKit
import simd

/// Sunny Town's generated geometry: one merged entity for the road, ground,
/// curbs, guardrails, start line, trees and distant hills. Every prop is baked
/// into the same part list, so the circuit renders from a handful of material
/// slots instead of one node per object.
@MainActor
enum TrackScene {
    private static let trees = 26

    static func makeTrack(_ track: TrackDef) -> Entity {
        let steps = max(48, Int((track.length / 2).rounded()))
        let frames = (0...steps).map { index in
            track.spline.sample(at: Float(index) / Float(steps))
        }
        let halfWidth = track.width / 2

        var parts: [MeshPart] = []
        parts.append(ground(frames: frames))
        parts.append(road(frames: frames, halfWidth: halfWidth))
        parts.append(contentsOf: curbs(frames: frames, halfWidth: halfWidth))
        parts.append(contentsOf: guardrails(frames: frames, halfWidth: halfWidth))
        parts.append(contentsOf: startLine(frames: frames, halfWidth: halfWidth))
        parts.append(contentsOf: treeLine(frames: frames, halfWidth: halfWidth))
        parts.append(contentsOf: hills())

        return MeshBuilder.makeEntity(name: "Track", parts: parts, palette: .toyTown)
    }

    // MARK: - Ground

    private static func ground(frames: [TrackSample]) -> MeshPart {
        var minimum = SIMD3<Float>(.greatestFiniteMagnitude, 0, .greatestFiniteMagnitude)
        var maximum = SIMD3<Float>(-.greatestFiniteMagnitude, 0, -.greatestFiniteMagnitude)
        for frame in frames {
            minimum = simd_min(minimum, frame.position)
            maximum = simd_max(maximum, frame.position)
        }
        let center = (minimum + maximum) / 2
        let span = max(maximum.x - minimum.x, maximum.z - minimum.z)
        // Wide enough to seat the distant hills and still sit inside the sky dome.
        let size = span + 340
        return MeshPart.plane(width: size, depth: size, color: RenderPalette.grass)
            .translated(by: [center.x, -0.06, center.z])
    }

    // MARK: - Road

    private static func road(frames: [TrackSample], halfWidth: Float) -> MeshPart {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for frame in frames {
            positions.append(frame.position + frame.normal * halfWidth)
            positions.append(frame.position - frame.normal * halfWidth)
            normals.append([0, 1, 0])
            normals.append([0, 1, 0])
        }

        for index in 0..<(frames.count - 1) {
            let a = UInt32(index * 2)
            let b = a + 1
            let c = a + 2
            let d = a + 3
            indices.append(contentsOf: [a, c, b, b, c, d])
        }

        return MeshPart(
            positions: positions,
            normals: normals,
            indices: indices,
            color: RenderPalette.road
        )
    }

    // MARK: - Curbs and rails

    private static func curbs(frames: [TrackSample], halfWidth: Float) -> [MeshPart] {
        var parts: [MeshPart] = []
        let inner = halfWidth
        let outer = halfWidth + 0.42

        for side: Float in [-1, 1] {
            for index in 0..<(frames.count - 1) {
                let start = frames[index]
                let end = frames[index + 1]
                let color = (index / 2) % 2 == 0
                    ? RenderPalette.red
                    : RenderPalette.cream
                parts.append(strip(
                    start: start.position + start.normal * (side * inner),
                    end: end.position + end.normal * (side * inner),
                    startOuter: start.position + start.normal * (side * outer),
                    endOuter: end.position + end.normal * (side * outer),
                    y: 0.012,
                    side: side,
                    color: color
                ))
            }
        }
        return parts
    }

    private static func guardrails(frames: [TrackSample], halfWidth: Float) -> [MeshPart] {
        var parts: [MeshPart] = []
        let offset = halfWidth + 0.58
        let height: Float = 0.34

        for side: Float in [-1, 1] {
            for index in 0..<(frames.count - 1) {
                let start = frames[index]
                let end = frames[index + 1]
                let startGround = start.position + start.normal * (side * offset)
                let endGround = end.position + end.normal * (side * offset)
                parts.append(wall(
                    bottomStart: startGround,
                    bottomEnd: endGround,
                    height: height,
                    side: side,
                    color: RenderPalette.cream
                ))
            }
        }

        for index in stride(from: 0, to: frames.count - 1, by: 8) {
            let frame = frames[index]
            for side: Float in [-1, 1] {
                let base = frame.position + frame.normal * (side * (offset + 0.06))
                parts.append(
                    MeshPart.box(
                        size: [0.16, height + 0.08, 0.16],
                        color: RenderPalette.red
                    )
                    .translated(by: [base.x, (height + 0.08) / 2, base.z])
                )
            }
        }
        return parts
    }

    /// A flat ribbon segment from `inner` to `outer`, facing +Y.
    private static func strip(
        start: SIMD3<Float>,
        end: SIMD3<Float>,
        startOuter: SIMD3<Float>,
        endOuter: SIMD3<Float>,
        y: Float,
        side: Float,
        color: SIMD4<Float>
    ) -> MeshPart {
        let a = SIMD3<Float>(start.x, y, start.z)
        let b = SIMD3<Float>(startOuter.x, y, startOuter.z)
        let c = SIMD3<Float>(endOuter.x, y, endOuter.z)
        let d = SIMD3<Float>(end.x, y, end.z)
        if side > 0 {
            return MeshPart.quad(a: a, b: b, c: c, d: d, color: color)
        }
        return MeshPart.quad(a: a, b: d, c: c, d: b, color: color)
    }

    /// A low guardrail wall. The winding is chosen so the visible side faces
    /// the road, matching the web's single-sided guardrail meshes.
    private static func wall(
        bottomStart: SIMD3<Float>,
        bottomEnd: SIMD3<Float>,
        height: Float,
        side: Float,
        color: SIMD4<Float>
    ) -> MeshPart {
        let topStart = bottomStart + SIMD3<Float>(0, height, 0)
        let topEnd = bottomEnd + SIMD3<Float>(0, height, 0)
        if side > 0 {
            return MeshPart.quad(a: bottomStart, b: topStart, c: topEnd, d: bottomEnd, color: color)
        }
        return MeshPart.quad(a: bottomStart, b: bottomEnd, c: topEnd, d: topStart, color: color)
    }

    // MARK: - Start line

    private static func startLine(frames: [TrackSample], halfWidth: Float) -> [MeshPart] {
        let frame = frames[0]
        let columns = 8
        let rows = 2
        let cellWidth = halfWidth * 2 / Float(columns)
        let cellDepth: Float = 0.62
        var parts: [MeshPart] = []

        for row in 0..<rows {
            for column in 0..<columns {
                let color = (row + column) % 2 == 0
                    ? RenderPalette.cream
                    : RenderPalette.ink
                let across = -halfWidth + Float(column) * cellWidth
                let along = Float(row) * cellDepth - cellDepth
                let corner = frame.position
                    + frame.tangent * along
                    + frame.normal * across
                    + SIMD3<Float>(0, 0.014, 0)
                let acrossVector = frame.normal * cellWidth
                let alongVector = frame.tangent * cellDepth
                parts.append(MeshPart.quad(
                    a: corner,
                    b: corner + acrossVector,
                    c: corner + acrossVector + alongVector,
                    d: corner + alongVector,
                    color: color
                ))
            }
        }
        return parts
    }

    // MARK: - Scenery

    private static func treeLine(frames: [TrackSample], halfWidth: Float) -> [MeshPart] {
        var parts: [MeshPart] = []
        for index in 0..<trees {
            let progress = (Float(index) + 0.37) / Float(trees)
            let frame = frames[min(frames.count - 1, Int(progress * Float(frames.count)))]
            let side: Float = index % 2 == 0 ? 1 : -1
            let offset = halfWidth + 5.5 + Float((index * 37) % 10)
            let position = frame.position + frame.normal * (side * offset)
            let scale = 0.8 + Float((index * 13) % 5) / 10

            parts.append(
                MeshPart.cylinder(
                    radius: 0.18 * scale,
                    height: 1.2 * scale,
                    segments: 6,
                    color: RenderPalette.wood
                )
                .translated(by: [position.x, 0.6 * scale, position.z])
            )
            let canopyColor = index % 3 == 0
                ? RenderPalette.grass
                : RenderPalette.grass2
            parts.append(
                MeshPart.frustum(
                    bottomRadius: 1.15 * scale,
                    topRadius: 0.04,
                    height: 2.3 * scale,
                    segments: 7,
                    color: canopyColor
                )
                .translated(by: [position.x, (1.2 + 1.15) * scale, position.z])
            )
        }
        return parts
    }

    private static func hills() -> [MeshPart] {
        let hills: [(position: SIMD3<Float>, radius: Float, height: Float)] = [
            ([-165, 0, -110], 52, 26),
            ([170, 0, -95], 64, 32),
            ([-150, 0, 140], 58, 22),
            ([155, 0, 150], 70, 30)
        ]
        return hills.map { hill in
            MeshPart.frustum(
                bottomRadius: hill.radius,
                topRadius: 4,
                height: hill.height,
                segments: 8,
                color: RenderPalette.grass2
            )
            .translated(by: [hill.position.x, hill.height / 2 - 0.5, hill.position.z])
        }
    }
}
