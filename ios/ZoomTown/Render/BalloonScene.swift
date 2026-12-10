import RealityKit
import simd

/// The balloon silhouette from `src/lib/game/balloons.ts`: a stretched sphere,
/// a pale band, one highlight, a knot and a short string. Every balloon in a
/// race shares the same generated shape; only the body colour changes.
@MainActor
enum BalloonScene {
    /// The web order: red, yellow, blue, pink, teal, one per slot on every lap.
    static let colors: [SIMD4<Float>] = [
        RenderPalette.red,
        RenderPalette.yellow,
        RenderPalette.blue,
        RenderPalette.pink,
        RenderPalette.teal
    ]

    static func makeBalloon(color: SIMD4<Float>) -> Entity {
        let parts: [MeshPart] = [
            MeshPart.sphere(
                radius: 0.42,
                segments: 12,
                rings: 10,
                color: color
            )
            .scaled(by: [1, 1.16, 1]),
            MeshPart.cylinder(
                radius: 0.43,
                height: 0.05,
                segments: 18,
                color: RenderPalette.cream
            )
            .translated(by: [0, 0.05, 0]),
            MeshPart.sphere(
                radius: 0.1,
                segments: 8,
                rings: 6,
                color: RenderPalette.white
            )
            .scaled(by: [1, 1.3, 0.6])
            .translated(by: [-0.14, 0.18, 0.3]),
            MeshPart.frustum(
                bottomRadius: 0.09,
                topRadius: 0,
                height: 0.16,
                segments: 6,
                color: RenderPalette.cream
            )
            .translated(by: [0, -0.48, 0]),
            MeshPart.cylinder(
                radius: 0.018,
                height: 0.55,
                segments: 5,
                color: RenderPalette.cream
            )
            .translated(by: [0, -0.78, 0])
        ]
        return MeshBuilder.makeEntity(
            name: "Balloon",
            parts: parts,
            palette: .toyTown
        )
    }

    /// One entity per `BalloonField.all` entry, named `Balloon0...14` in the
    /// same lap-major order. The race driver hides the collected ones.
    static func makeBalloons(_ track: TrackDef) -> Entity {
        let container = Entity()
        container.name = "Balloons"

        for (index, balloon) in BalloonField.all.enumerated() {
            let entity = makeBalloon(color: colors[index % colors.count])
            entity.name = "Balloon\(index)"
            let frame = track.spline.sample(at: balloon.progress)
            entity.position = frame.position
                + frame.normal * balloon.lateral
                + SIMD3<Float>(0, 1.35, 0)
            container.addChild(entity)
        }

        return container
    }
}
