import RealityKit
import UIKit
import simd

/// Builds the whole race scene: Sunny Town, the player's car, the rival grid,
/// the balloons, the sky, two directional lights and a chase camera. The
/// returned entity is what `RaceView` adds to its `RealityView`; the race
/// driver then moves the car, rivals and balloons from `RaceSession` every
/// frame.
@MainActor
func makeRaceScene(track: TrackDef, car: CarID) -> Entity {
    let root = Entity()
    root.name = "RaceScene"

    root.addChild(TrackScene.makeTrack(track))
    root.addChild(SkyScene.makeSky())

    let start = track.spline.sample(at: 0)
    let carEntity = CarScene.makeCar(car)
    carEntity.position = start.position
    carEntity.orientation = simd_quatf(
        angle: Float(atan2(start.tangent.x, start.tangent.z)),
        axis: [0, 1, 0]
    )
    root.addChild(carEntity)

    root.addChild(makeRivals(track))
    root.addChild(makeBalloons(track))

    root.addChild(makeLights())
    root.addChild(makeCamera(start: start))

    return root
}

// MARK: - Rivals and balloons

/// The three rival cars on their starting grid. Names are `Rival0...2`, in
/// `RivalAI` lane order, so the race driver can update them by index.
@MainActor
private func makeRivals(_ track: TrackDef) -> Entity {
    let container = Entity()
    container.name = "Rivals"

    let pilots: [CarID] = [.bunny, .fox, .cat]
    for (index, pilot) in pilots.enumerated() {
        let entity = CarScene.makeCar(pilot)
        entity.name = "Rival\(index)"

        let progress = TrackSpline.wrap(
            RivalTuning.startGaps[index] / track.length
        )
        let frame = track.spline.sample(at: progress)
        entity.position = frame.position
            + frame.normal * RivalTuning.lanes[index]
        entity.orientation = simd_quatf(
            angle: Float(atan2(frame.tangent.x, frame.tangent.z)),
            axis: [0, 1, 0]
        )
        container.addChild(entity)
    }

    return container
}

/// One balloon entity per race balloon, named `Balloon0...14` in the same
/// lap-major order as `BalloonField.all`. The driver hides collected ones.
@MainActor
private func makeBalloons(_ track: TrackDef) -> Entity {
    let container = Entity()
    container.name = "Balloons"

    let colors: [SIMD4<Float>] = [
        RenderPalette.red,
        RenderPalette.blue,
        RenderPalette.yellow
    ]

    for (index, balloon) in BalloonField.all.enumerated() {
        let color = colors[balloon.lap % colors.count]
        let parts: [MeshPart] = [
            MeshPart.sphere(
                radius: 0.42,
                segments: 10,
                rings: 6,
                color: color
            )
            .translated(by: [0, 1.65, 0]),
            MeshPart.sphere(
                radius: 0.14,
                segments: 8,
                rings: 5,
                color: RenderPalette.cream
            )
            .translated(by: [0, 1.15, 0]),
            MeshPart.box(
                size: [0.035, 0.62, 0.035],
                color: RenderPalette.inkSoft
            )
            .translated(by: [0, 0.82, 0])
        ]
        let entity = MeshBuilder.makeEntity(
            name: "Balloon\(index)",
            parts: parts,
            palette: .toyTown
        )
        let frame = track.spline.sample(at: balloon.progress)
        entity.position = frame.position + frame.normal * balloon.lateral
        container.addChild(entity)
    }

    return container
}

// MARK: - Camera and lights

@MainActor
private func makeCamera(start: TrackSample) -> PerspectiveCamera {
    let carPosition = start.position
    let eye = carPosition - start.tangent * 8.5 + SIMD3<Float>(0, 4.8, 0)
    let target = carPosition + start.tangent * 10 + SIMD3<Float>(0, 1.25, 0)

    let camera = PerspectiveCamera()
    camera.name = "RaceCamera"
    camera.camera = PerspectiveCameraComponent(
        near: 0.1,
        far: 600,
        fieldOfViewInDegrees: 68,
        fieldOfViewOrientation: .vertical
    )
    camera.look(at: target, from: eye, relativeTo: nil)
    return camera
}

@MainActor
private func makeLights() -> Entity {
    let lights = Entity()
    lights.name = "Lights"

    let key = DirectionalLight()
    key.name = "KeyLight"
    key.light = DirectionalLightComponent(
        color: UIColor(red: 1, green: 0.98, blue: 0.92, alpha: 1),
        intensity: 2400
    )
    key.shadow = nil
    key.look(at: [0, 0, 0], from: [42, 64, 34], relativeTo: nil)
    lights.addChild(key)

    let fill = DirectionalLight()
    fill.name = "FillLight"
    fill.light = DirectionalLightComponent(
        color: RenderPalette.sky.uiColor,
        intensity: 900
    )
    fill.shadow = nil
    fill.look(at: [0, 0, 0], from: [-56, 38, -44], relativeTo: nil)
    lights.addChild(fill)

    return lights
}

// MARK: - Diagnostics

/// A cheap draw-call proxy for the render report: RealityKit renders roughly
/// one draw per mesh part, and one mesh part is generated per material slot.
struct RenderStats: Equatable, Sendable {
    var entities = 0
    var modelEntities = 0
    var meshParts = 0
    var materials = 0
    var triangles = 0

    var summary: String {
        "entities=\(entities) models=\(modelEntities) parts=\(meshParts) "
            + "materials=\(materials) triangles=\(triangles)"
    }

    @MainActor
    static func measure(_ root: Entity) -> RenderStats {
        var stats = RenderStats()
        var pending = [root]
        while let entity = pending.popLast() {
            stats.entities += 1
            pending.append(contentsOf: entity.children)
            guard let model = entity.components[ModelComponent.self] else { continue }
            stats.modelEntities += 1
            stats.materials += model.materials.count
            for meshModel in model.mesh.contents.models {
                stats.meshParts += meshModel.parts.count
                for part in meshModel.parts {
                    stats.triangles += (part.triangleIndices?.count ?? 0) / 3
                }
            }
        }
        return stats
    }
}
