import RealityKit
import simd

/// The toy car for the spike: chassis, cabin, oversized wheels and a round-eared
/// driver, all from code-built primitives. The player's Bear uses the blue
/// palette; the other drivers are one palette swap away for later tasks.
@MainActor
enum CarScene {
    private struct CarColors {
        let body: SIMD4<Float>
        let dark: SIMD4<Float>
        let fur: SIMD4<Float>
        let furDark: SIMD4<Float>
    }

    static func makeCar(_ id: CarID) -> Entity {
        let colors = colors(for: id)
        var parts: [MeshPart] = []

        // Chassis, body and the two-tone top.
        parts.append(
            MeshPart.box(size: [1.46, 0.26, 2.26], color: colors.dark)
                .translated(by: [0, 0.36, 0])
        )
        parts.append(
            MeshPart.box(size: [1.36, 0.40, 2.12], color: colors.body)
                .translated(by: [0, 0.58, 0])
        )
        parts.append(
            MeshPart.box(size: [1.18, 0.16, 0.72], color: colors.body)
                .translated(by: [0, 0.82, 0.68])
        )

        // Cream cabin with dark window strips.
        parts.append(
            MeshPart.box(size: [1.02, 0.46, 0.98], color: RenderPalette.cream)
                .translated(by: [0, 0.98, -0.12])
        )
        parts.append(
            MeshPart.box(size: [0.92, 0.24, 0.04], color: RenderPalette.ink)
                .translated(by: [0, 1.02, 0.38])
        )
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.box(size: [0.04, 0.24, 0.66], color: RenderPalette.ink)
                    .translated(by: [side * 0.52, 1.02, -0.14])
            )
        }

        // Rear spoiler and its stalk.
        parts.append(
            MeshPart.box(size: [1.28, 0.08, 0.30], color: colors.dark)
                .translated(by: [0, 1.06, -1.0])
        )
        parts.append(
            MeshPart.box(size: [0.08, 0.20, 0.22], color: colors.dark)
                .translated(by: [0, 0.92, -1.0])
        )

        // Headlights, tail lights and the single balloon mark.
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.sphere(
                    radius: 0.11,
                    segments: 8,
                    rings: 5,
                    color: RenderPalette.cream
                )
                .translated(by: [side * 0.44, 0.64, 1.07])
            )
            parts.append(
                MeshPart.box(size: [0.22, 0.12, 0.06], color: RenderPalette.red)
                    .translated(by: [side * 0.46, 0.64, -1.08])
            )
        }
        parts.append(
            MeshPart.sphere(
                radius: 0.11,
                segments: 8,
                rings: 5,
                color: RenderPalette.red
            )
            .translated(by: [0.55, 0.62, -0.72])
        )

        // Wheels: the same geometry at four positions, baked into the mesh.
        let wheelRotation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
        for x: Float in [-0.72, 0.72] {
            for z: Float in [-0.68, 0.68] {
                parts.append(
                    MeshPart.cylinder(
                        radius: 0.30,
                        height: 0.24,
                        segments: 12,
                        color: RenderPalette.ink
                    )
                    .rotated(by: wheelRotation)
                    .translated(by: [x, 0.30, z])
                )
                parts.append(
                    MeshPart.cylinder(
                        radius: 0.13,
                        height: 0.26,
                        segments: 10,
                        color: RenderPalette.cream
                    )
                    .rotated(by: wheelRotation)
                    .translated(by: [x, 0.30, z])
                )
            }
        }

        // The driver. Bear's round ears are the silhouette signature.
        parts.append(
            MeshPart.sphere(
                radius: 0.27,
                segments: 10,
                rings: 6,
                color: colors.fur
            )
            .translated(by: [0, 1.28, -0.06])
        )
        parts.append(
            MeshPart.sphere(
                radius: 0.12,
                segments: 8,
                rings: 5,
                color: colors.furDark
            )
            .translated(by: [0, 1.22, 0.18])
        )
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.sphere(
                    radius: 0.12,
                    segments: 8,
                    rings: 5,
                    color: colors.fur
                )
                .translated(by: [side * 0.20, 1.50, -0.08])
            )
            parts.append(
                MeshPart.sphere(
                    radius: 0.03,
                    segments: 6,
                    rings: 4,
                    color: RenderPalette.ink
                )
                .translated(by: [side * 0.09, 1.34, 0.18])
            )
        }

        return MeshBuilder.makeEntity(name: "Car", parts: parts, palette: .toyTown)
    }

    private static func colors(for id: CarID) -> CarColors {
        switch id {
        case .bear:
            return CarColors(
                body: RenderPalette.blue,
                dark: RenderPalette.blueDark,
                fur: RenderPalette.fur,
                furDark: RenderPalette.furDark
            )
        case .bunny:
            return CarColors(
                body: RenderPalette.pink,
                dark: RenderPalette.pinkDark,
                fur: RenderPalette.cream,
                furDark: RenderPalette.cream2
            )
        case .fox:
            return CarColors(
                body: RenderPalette.orange,
                dark: RenderPalette.orangeDark,
                fur: RenderPalette.orange,
                furDark: RenderPalette.orangeDark
            )
        case .cat:
            return CarColors(
                body: RenderPalette.teal,
                dark: RenderPalette.tealDark,
                fur: RenderPalette.fur,
                furDark: RenderPalette.furDark
            )
        case .polarBear:
            return CarColors(
                body: RenderPalette.cream,
                dark: RenderPalette.inkSoft,
                fur: RenderPalette.white,
                furDark: RenderPalette.cream2
            )
        }
    }
}
