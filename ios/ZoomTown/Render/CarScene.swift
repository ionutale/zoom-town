import RealityKit
import simd

/// The toy cars for the race: chassis, cabin, oversized wheels and a driver
/// whose ears, muzzle and tail match the web car. The player's Bear uses the
/// blue palette; every other driver is one palette swap away. The polar bear
/// adds a cosmetic snowplow blade, a scarf and a roof beacon without touching
/// the shared speed, steering or boost tuning.
@MainActor
enum CarScene {
    /// The non-colour half of a driver's identity. The web gives every car a
    /// distinct ear and tail silhouette; this descriptor carries that shape
    /// into both the 3D car and the garage mark, so a child can tell the
    /// drivers apart without relying on colour (SPEC 5.4).
    struct DriverShape: Hashable, Sendable {
        enum Ears: String, CaseIterable, Sendable {
            case round
            case long
            case pointed
            case triangle
        }

        enum Tail: String, CaseIterable, Sendable {
            case puff
            case round
            case brush
            case curl
        }

        enum Muzzle: String, Sendable {
            case short
            case tiny
            case pointed
            case wide
        }

        let ears: Ears
        let tail: Tail
        let muzzle: Muzzle
    }

    struct CarColors {
        let body: SIMD4<Float>
        let dark: SIMD4<Float>
        let fur: SIMD4<Float>
        let furDark: SIMD4<Float>
        /// Only the polar bear wears one.
        let scarf: SIMD4<Float>?
        /// The ear, tail and muzzle silhouette shared by the 3D car and the
        /// garage mark.
        let shape: DriverShape
    }

    /// The plan's named factory for one driver's car. `makeCar` stays the
    /// renderer's name.
    static func makeEntity(for id: CarID) -> Entity {
        makeCar(id)
    }

    static func makeCar(_ id: CarID) -> Entity {
        MeshBuilder.makeEntity(name: "Car", parts: parts(for: id), palette: .toyTown)
    }

    /// The geometry a car renders. Exposed to the unit tests so the five
    /// drivers can be proven distinct without a window server.
    static func parts(for id: CarID) -> [MeshPart] {
        let colors = colors(for: id)
        var parts: [MeshPart] = []

        parts.append(contentsOf: body(colors))
        parts.append(contentsOf: wheels())

        if id == .polarBear {
            parts.append(contentsOf: snowplow())
            parts.append(contentsOf: beacon())
        } else {
            parts.append(contentsOf: spoiler(colors))
        }
        parts.append(contentsOf: driver(colors))
        return parts
    }

    /// The driver geometry for one car, used by the silhouette tests.
    static func driverParts(for id: CarID) -> [MeshPart] {
        driver(colors(for: id))
    }

    /// The web's per-driver silhouette in the iOS descriptors.
    static func driverShape(for id: CarID) -> DriverShape {
        switch id {
        case .bear:
            return DriverShape(ears: .round, tail: .round, muzzle: .short)
        case .bunny:
            return DriverShape(ears: .long, tail: .puff, muzzle: .tiny)
        case .fox:
            return DriverShape(ears: .pointed, tail: .brush, muzzle: .pointed)
        case .cat:
            return DriverShape(ears: .triangle, tail: .curl, muzzle: .wide)
        case .polarBear:
            // The scarf and white fur carry the species cue; the wide muzzle
            // keeps it distinct from the brown Bear even in a grey icon.
            return DriverShape(ears: .round, tail: .round, muzzle: .wide)
        }
    }

    // MARK: - Shared car

    private static func body(_ colors: CarColors) -> [MeshPart] {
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
        return parts
    }

    private static func wheels() -> [MeshPart] {
        var parts: [MeshPart] = []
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
        return parts
    }

    private static func spoiler(_ colors: CarColors) -> [MeshPart] {
        [
            MeshPart.box(size: [1.28, 0.08, 0.30], color: colors.dark)
                .translated(by: [0, 1.06, -1.0]),
            MeshPart.box(size: [0.08, 0.20, 0.22], color: colors.dark)
                .translated(by: [0, 0.92, -1.0])
        ]
    }

    /// The driver. The ears, tail and muzzle come from `DriverShape`, so Bear,
    /// Bunny, Fox, Cat and the polar bear are distinguishable by silhouette
    /// even when the app is shown without colour.
    private static func driver(_ colors: CarColors) -> [MeshPart] {
        let shape = colors.shape
        var parts: [MeshPart] = [
            MeshPart.sphere(
                radius: 0.27,
                segments: 10,
                rings: 6,
                color: colors.fur
            )
            .translated(by: [0, 1.28, -0.06])
        ]

        parts.append(contentsOf: ears(shape.ears, color: colors.fur))
        parts.append(contentsOf: muzzle(shape.muzzle, color: colors.furDark))

        for side: Float in [-1, 1] {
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

        parts.append(contentsOf: tail(shape.tail, color: colors.furDark))

        guard let scarf = colors.scarf else { return parts }

        parts.append(
            MeshPart.cylinder(
                radius: 0.28,
                height: 0.14,
                segments: 10,
                color: scarf
            )
            .translated(by: [0, 1.36, -0.06])
        )
        parts.append(
            MeshPart.box(size: [0.17, 0.56, 0.1], color: scarf)
                .rotated(by: simd_quatf(angle: 0.3, axis: [0, 0, 1]))
                .translated(by: [0.27, 1.14, -0.28])
        )
        parts.append(
            MeshPart.box(size: [0.13, 0.34, 0.09], color: scarf)
                .rotated(by: simd_quatf(angle: -0.45, axis: [0, 0, 1]))
                .translated(by: [0.34, 1.27, -0.32])
        )
        return parts
    }

    private static func ears(
        _ shape: DriverShape.Ears,
        color: SIMD4<Float>
    ) -> [MeshPart] {
        var parts: [MeshPart] = []
        for side: Float in [-1, 1] {
            switch shape {
            case .round:
                parts.append(
                    MeshPart.sphere(
                        radius: 0.12,
                        segments: 8,
                        rings: 5,
                        color: color
                    )
                    .translated(by: [side * 0.20, 1.50, -0.08])
                )
            case .long:
                parts.append(
                    MeshPart.sphere(
                        radius: 0.085,
                        segments: 8,
                        rings: 5,
                        color: color
                    )
                    .scaled(by: [0.85, 2.5, 0.75])
                    .rotated(by: simd_quatf(angle: side * 0.12, axis: [0, 0, 1]))
                    .translated(by: [side * 0.14, 1.62, -0.08])
                )
            case .pointed:
                parts.append(
                    MeshPart.frustum(
                        bottomRadius: 0.10,
                        topRadius: 0,
                        height: 0.26,
                        segments: 4,
                        color: color
                    )
                    .rotated(by: simd_quatf(angle: side * 0.18, axis: [0, 0, 1]))
                    .translated(by: [side * 0.17, 1.53, -0.08])
                )
            case .triangle:
                parts.append(
                    MeshPart.frustum(
                        bottomRadius: 0.12,
                        topRadius: 0,
                        height: 0.24,
                        segments: 3,
                        color: color
                    )
                    .rotated(by: simd_quatf(angle: .pi / 6, axis: [0, 1, 0]))
                    .translated(by: [side * 0.20, 1.53, -0.08])
                )
            }
        }
        return parts
    }

    private static func muzzle(
        _ shape: DriverShape.Muzzle,
        color: SIMD4<Float>
    ) -> [MeshPart] {
        switch shape {
        case .short:
            return [
                MeshPart.sphere(
                    radius: 0.12,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .translated(by: [0, 1.22, 0.18]),
                nose(at: [0, 1.23, 0.29])
            ]
        case .tiny:
            return [
                MeshPart.sphere(
                    radius: 0.09,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .translated(by: [0, 1.21, 0.16]),
                nose(at: [0, 1.22, 0.25])
            ]
        case .pointed:
            return [
                MeshPart.sphere(
                    radius: 0.10,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .scaled(by: [0.8, 0.75, 1.6])
                .translated(by: [0, 1.22, 0.20]),
                nose(at: [0, 1.22, 0.34])
            ]
        case .wide:
            return [
                MeshPart.sphere(
                    radius: 0.12,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .scaled(by: [1.5, 0.9, 0.8])
                .translated(by: [0, 1.20, 0.18]),
                nose(at: [0, 1.21, 0.28])
            ]
        }
    }

    private static func nose(at position: SIMD3<Float>) -> MeshPart {
        MeshPart.sphere(
            radius: 0.03,
            segments: 6,
            rings: 4,
            color: RenderPalette.ink
        )
        .translated(by: position)
    }

    private static func tail(
        _ shape: DriverShape.Tail,
        color: SIMD4<Float>
    ) -> [MeshPart] {
        switch shape {
        case .puff:
            return [
                MeshPart.sphere(
                    radius: 0.13,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .translated(by: [0, 1.22, -0.38])
            ]
        case .round:
            return [
                MeshPart.sphere(
                    radius: 0.10,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .translated(by: [0, 1.20, -0.38])
            ]
        case .brush:
            return [
                MeshPart.sphere(
                    radius: 0.12,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .scaled(by: [0.75, 1.9, 0.75])
                .rotated(by: simd_quatf(angle: -0.45, axis: [1, 0, 0]))
                .translated(by: [0, 1.30, -0.42])
            ]
        case .curl:
            return [
                MeshPart.sphere(
                    radius: 0.08,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .translated(by: [0, 1.16, -0.34]),
                MeshPart.sphere(
                    radius: 0.07,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .translated(by: [0.10, 1.24, -0.40]),
                MeshPart.sphere(
                    radius: 0.06,
                    segments: 8,
                    rings: 5,
                    color: color
                )
                .translated(by: [0.14, 1.33, -0.44])
            ]
        }
    }

    // MARK: - Polar bear snowplow

    /// The cosmetic plow: a wide cream blade tilted like a real snowplow, a
    /// dark cutting edge, a red stripe, arms back to the chassis and a little
    /// snow piled on the top edge. Nothing here changes the shared physics; the
    /// blade only adds a front silhouette.
    private static func snowplow() -> [MeshPart] {
        let tilt = simd_quatf(angle: -0.35, axis: [1, 0, 0])
        var parts: [MeshPart] = [
            MeshPart.box(size: [2.15, 0.8, 0.16], color: RenderPalette.cream)
                .rotated(by: tilt)
                .translated(by: [0, 0.55, 1.28]),
            MeshPart.box(size: [2.2, 0.14, 0.2], color: RenderPalette.inkSoft)
                .rotated(by: tilt)
                .translated(by: [0, 0.2, 1.44]),
            MeshPart.box(size: [2.16, 0.12, 0.2], color: RenderPalette.red)
                .rotated(by: tilt)
                .translated(by: [0, 0.84, 1.17]),
            MeshPart.box(size: [1.5, 0.16, 0.26], color: RenderPalette.inkSoft)
                .translated(by: [0, 0.36, 0.72])
        ]
        for side: Float in [-1, 1] {
            parts.append(
                MeshPart.box(size: [0.12, 0.12, 0.8], color: RenderPalette.inkSoft)
                    .translated(by: [side * 0.55, 0.42, 0.98])
            )
            parts.append(
                MeshPart.box(size: [0.12, 0.42, 0.12], color: RenderPalette.inkSoft)
                    .translated(by: [side * 0.55, 0.24, 1.32])
            )
        }
        parts.append(
            MeshPart.sphere(
                radius: 0.16,
                segments: 8,
                rings: 5,
                color: RenderPalette.cream
            )
            .scaled(by: [3.2, 0.45, 0.7])
            .translated(by: [0, 0.98, 1.12])
        )
        return parts
    }

    /// A roof beacon so the snowplow still reads as a toy from the chase camera.
    /// It sits on the rear half of the cabin roof, clear of the driver's head
    /// and ears.
    private static func beacon() -> [MeshPart] {
        [
            MeshPart.cylinder(
                radius: 0.15,
                height: 0.08,
                segments: 10,
                color: RenderPalette.inkSoft
            )
            .translated(by: [0, 1.25, -0.50]),
            MeshPart.cylinder(
                radius: 0.11,
                height: 0.18,
                segments: 10,
                color: RenderPalette.gold
            )
            .translated(by: [0, 1.38, -0.50])
        ]
    }

    static func colors(for id: CarID) -> CarColors {
        let shape = driverShape(for: id)
        switch id {
        case .bear:
            return CarColors(
                body: RenderPalette.blue,
                dark: RenderPalette.blueDark,
                fur: RenderPalette.fur,
                furDark: RenderPalette.furDark,
                scarf: nil,
                shape: shape
            )
        case .bunny:
            return CarColors(
                body: RenderPalette.pink,
                dark: RenderPalette.pinkDark,
                fur: RenderPalette.cream,
                furDark: RenderPalette.cream2,
                scarf: nil,
                shape: shape
            )
        case .fox:
            return CarColors(
                body: RenderPalette.orange,
                dark: RenderPalette.orangeDark,
                fur: RenderPalette.orange,
                furDark: RenderPalette.orangeDark,
                scarf: nil,
                shape: shape
            )
        case .cat:
            // The cat's brown fur matches the web spec; it is darker than the
            // Bear so the two round-eared drivers still separate by tone.
            return CarColors(
                body: RenderPalette.teal,
                dark: RenderPalette.tealDark,
                fur: RenderPalette.color(0x8B6B4A),
                furDark: RenderPalette.color(0x654B32),
                scarf: nil,
                shape: shape
            )
        case .polarBear:
            return CarColors(
                body: RenderPalette.water,
                dark: RenderPalette.tealDark,
                fur: RenderPalette.white,
                furDark: RenderPalette.cream2,
                scarf: RenderPalette.red,
                shape: shape
            )
        }
    }
}
