import RealityKit
import simd

/// A single coloured chunk of geometry. `MeshBuilder` concatenates the parts
/// that share a colour into one material slot, so a whole track or car costs
/// one entity and a handful of draw parts instead of one entity per prop.
struct MeshPart: Sendable {
    let positions: [SIMD3<Float>]
    let normals: [SIMD3<Float>]
    let indices: [UInt32]
    let color: SIMD4<Float>

    init(
        positions: [SIMD3<Float>],
        normals: [SIMD3<Float>],
        indices: [UInt32],
        color: SIMD4<Float>
    ) {
        #if DEBUG
        precondition(positions.count == normals.count, "Every vertex needs a normal")
        precondition(indices.allSatisfy { $0 < positions.count }, "Index out of range")
        #endif
        self.positions = positions
        self.normals = normals
        self.indices = indices
        self.color = color
    }
}

// MARK: - Primitives

extension MeshPart {
    /// A centred box with one quad per face and flat outward normals.
    static func box(size: SIMD3<Float>, color: SIMD4<Float>) -> MeshPart {
        let half = size / 2
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        func addFace(
            center: SIMD3<Float>,
            _ u: SIMD3<Float>,
            _ v: SIMD3<Float>
        ) {
            let normal = simd_normalize(simd_cross(u, v))
            let base = UInt32(positions.count)
            positions.append(contentsOf: [
                center - u - v,
                center + u - v,
                center + u + v,
                center - u + v
            ])
            normals.append(contentsOf: [normal, normal, normal, normal])
            indices.append(contentsOf: [
                base, base + 1, base + 2,
                base, base + 2, base + 3
            ])
        }

        addFace(center: [half.x, 0, 0], [0, half.y, 0], [0, 0, half.z])
        addFace(center: [-half.x, 0, 0], [0, 0, half.z], [0, half.y, 0])
        addFace(center: [0, half.y, 0], [0, 0, half.z], [half.x, 0, 0])
        addFace(center: [0, -half.y, 0], [half.x, 0, 0], [0, 0, half.z])
        addFace(center: [0, 0, half.z], [half.x, 0, 0], [0, half.y, 0])
        addFace(center: [0, 0, -half.z], [0, half.y, 0], [half.x, 0, 0])

        return MeshPart(
            positions: positions,
            normals: normals,
            indices: indices,
            color: color
        )
    }

    /// A flat horizontal quad facing +Y.
    static func plane(width: Float, depth: Float, color: SIMD4<Float>) -> MeshPart {
        let halfWidth = width / 2
        let halfDepth = depth / 2
        return quad(
            a: [-halfWidth, 0, -halfDepth],
            b: [-halfWidth, 0, halfDepth],
            c: [halfWidth, 0, halfDepth],
            d: [halfWidth, 0, -halfDepth],
            color: color
        )
    }

    /// A quad from four corners in counter-clockwise order when seen from the
    /// side the normal should face. The normal is derived from the first three
    /// corners, which keeps generated strips consistent.
    static func quad(
        a: SIMD3<Float>,
        b: SIMD3<Float>,
        c: SIMD3<Float>,
        d: SIMD3<Float>,
        color: SIMD4<Float>
    ) -> MeshPart {
        let normal = simd_normalize(simd_cross(b - a, c - a))
        return MeshPart(
            positions: [a, b, c, d],
            normals: [normal, normal, normal, normal],
            indices: [0, 1, 2, 0, 2, 3],
            color: color
        )
    }

    /// A capped cylinder centred on the origin and aligned to +Y.
    static func cylinder(
        radius: Float,
        height: Float,
        segments: Int,
        color: SIMD4<Float>
    ) -> MeshPart {
        frustum(
            bottomRadius: radius,
            topRadius: radius,
            height: height,
            segments: segments,
            color: color
        )
    }

    /// A capped cone/frustum centred on the origin and aligned to +Y.
    static func frustum(
        bottomRadius: Float,
        topRadius: Float,
        height: Float,
        segments: Int,
        color: SIMD4<Float>
    ) -> MeshPart {
        let count = max(3, segments)
        let half = height / 2
        let slope = (bottomRadius - topRadius) / max(height, 0.0001)
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for index in 0..<count {
            let start = Float(index) / Float(count) * 2 * .pi
            let end = Float(index + 1) / Float(count) * 2 * .pi
            let startNormal = simd_normalize(
                SIMD3<Float>(cos(start), slope, sin(start))
            )
            let endNormal = simd_normalize(
                SIMD3<Float>(cos(end), slope, sin(end))
            )
            let base = UInt32(positions.count)
            positions.append(contentsOf: [
                SIMD3<Float>(cos(start) * bottomRadius, -half, sin(start) * bottomRadius),
                SIMD3<Float>(cos(start) * topRadius, half, sin(start) * topRadius),
                SIMD3<Float>(cos(end) * topRadius, half, sin(end) * topRadius),
                SIMD3<Float>(cos(end) * bottomRadius, -half, sin(end) * bottomRadius)
            ])
            normals.append(contentsOf: [
                startNormal, startNormal, endNormal, endNormal
            ])
            indices.append(contentsOf: [
                base, base + 1, base + 2,
                base, base + 2, base + 3
            ])
        }

        addCap(
            radius: bottomRadius,
            y: -half,
            normal: [0, -1, 0],
            segments: count,
            up: false,
            positions: &positions,
            normals: &normals,
            indices: &indices
        )
        if topRadius > 0 {
            addCap(
                radius: topRadius,
                y: half,
                normal: [0, 1, 0],
                segments: count,
                up: true,
                positions: &positions,
                normals: &normals,
                indices: &indices
            )
        }

        return MeshPart(
            positions: positions,
            normals: normals,
            indices: indices,
            color: color
        )
    }

    /// A low-poly UV sphere. `inward` reverses the winding and normals for sky
    /// domes viewed from the inside.
    static func sphere(
        radius: Float,
        segments: Int,
        rings: Int,
        color: SIMD4<Float>,
        inward: Bool = false
    ) -> MeshPart {
        let columnCount = max(3, segments)
        let rowCount = max(2, rings)
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for row in 0...rowCount {
            let phi = Float(row) / Float(rowCount) * .pi
            let y = cos(phi)
            let ringRadius = sin(phi)
            for column in 0..<columnCount {
                let theta = Float(column) / Float(columnCount) * 2 * .pi
                let unit = SIMD3<Float>(
                    ringRadius * cos(theta),
                    y,
                    ringRadius * sin(theta)
                )
                positions.append(unit * radius)
                normals.append(inward ? -unit : unit)
            }
        }

        for row in 0..<rowCount {
            for column in 0..<columnCount {
                let nextColumn = (column + 1) % columnCount
                let a = UInt32(row * columnCount + column)
                let b = UInt32((row + 1) * columnCount + column)
                let c = UInt32((row + 1) * columnCount + nextColumn)
                let d = UInt32(row * columnCount + nextColumn)
                if inward {
                    indices.append(contentsOf: [a, c, d, a, b, c])
                } else {
                    indices.append(contentsOf: [a, d, c, a, c, b])
                }
            }
        }

        return MeshPart(
            positions: positions,
            normals: normals,
            indices: indices,
            color: color
        )
    }

    private static func addCap(
        radius: Float,
        y: Float,
        normal: SIMD3<Float>,
        segments: Int,
        up: Bool,
        positions: inout [SIMD3<Float>],
        normals: inout [SIMD3<Float>],
        indices: inout [UInt32]
    ) {
        let center = UInt32(positions.count)
        positions.append([0, y, 0])
        normals.append(normal)
        let rimStart = positions.count
        for index in 0..<segments {
            let angle = Float(index) / Float(segments) * 2 * .pi
            positions.append([
                cos(angle) * radius,
                y,
                sin(angle) * radius
            ])
            normals.append(normal)
        }
        for index in 0..<segments {
            let current = UInt32(rimStart + index)
            let next = UInt32(rimStart + (index + 1) % segments)
            if up {
                indices.append(contentsOf: [center, current, next])
            } else {
                indices.append(contentsOf: [center, next, current])
            }
        }
    }
}

// MARK: - Transforms

extension MeshPart {
    func translated(by offset: SIMD3<Float>) -> MeshPart {
        MeshPart(
            positions: positions.map { $0 + offset },
            normals: normals,
            indices: indices,
            color: color
        )
    }

    func rotated(by quaternion: simd_quatf) -> MeshPart {
        transformed(by: simd_float4x4(quaternion))
    }

    func scaled(by scale: SIMD3<Float>) -> MeshPart {
        transformed(by: simd_float4x4(diagonal: SIMD4<Float>(scale, 1)))
    }

    func transformed(by matrix: simd_float4x4) -> MeshPart {
        let linear = simd_float3x3(
            columns: (
                SIMD3<Float>(matrix.columns.0.x, matrix.columns.0.y, matrix.columns.0.z),
                SIMD3<Float>(matrix.columns.1.x, matrix.columns.1.y, matrix.columns.1.z),
                SIMD3<Float>(matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z)
            )
        )
        let normalMatrix = linear.inverse.transpose
        return MeshPart(
            positions: positions.map { position in
                let transformed = matrix * SIMD4<Float>(position, 1)
                return SIMD3<Float>(transformed.x, transformed.y, transformed.z)
            },
            normals: normals.map { simd_normalize(normalMatrix * $0) },
            indices: indices,
            color: color
        )
    }
}

// MARK: - Merging

enum MeshBuilder {
    /// Concatenates every part with the same colour into one mesh, with one
    /// material slot per colour and a per-face material index. The result is a
    /// single `ModelEntity`.
    @MainActor
    static func makeEntity(
        name: String,
        parts: [MeshPart],
        palette: MaterialPalette
    ) -> Entity {
        guard parts.isEmpty == false else {
            let entity = Entity()
            entity.name = name
            return entity
        }

        var colors: [SIMD4<Float>] = []
        var grouped: [SIMD4<Float>: [MeshPart]] = [:]
        for part in parts {
            if grouped[part.color] == nil {
                colors.append(part.color)
                grouped[part.color] = []
            }
            grouped[part.color]?.append(part)
        }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        var faceMaterials: [UInt32] = []

        for (materialIndex, color) in colors.enumerated() {
            for part in grouped[color] ?? [] {
                let base = UInt32(positions.count)
                positions.append(contentsOf: part.positions)
                normals.append(contentsOf: part.normals)
                indices.append(contentsOf: part.indices.map { $0 + base })
                faceMaterials.append(
                    contentsOf: Array(
                        repeating: UInt32(materialIndex),
                        count: part.indices.count / 3
                    )
                )
            }
        }

        var descriptor = MeshDescriptor(name: name)
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.primitives = .triangles(indices)
        descriptor.materials = .perFace(faceMaterials)

        let mesh: MeshResource
        do {
            mesh = try MeshResource.generate(from: [descriptor])
        } catch {
            assertionFailure("Could not build mesh \(name): \(error)")
            let entity = Entity()
            entity.name = name
            return entity
        }

        let entity = ModelEntity(
            mesh: mesh,
            materials: colors.map { palette.material(for: $0) }
        )
        entity.name = name
        return entity
    }
}
