import RealityKit
import SwiftUI
import UIKit
import simd

/// Builds the whole spike scene: Sunny Town, the player's car, the sky, two
/// directional lights and a chase camera. The returned entity is what the
/// debug host adds to its `RealityView`.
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

    root.addChild(makeLights())
    root.addChild(makeCamera(start: start))

    return root
}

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
        fieldOfViewInDegrees: 68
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

/// A cheap draw-call proxy for the spike report: RealityKit renders roughly one
/// draw per mesh part, and one mesh part is generated per material slot.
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

// MARK: - Debug host

/// Minimal SwiftUI host for the render spike. It is the only new UI: no race
/// HUD, menus or overlays. `RealityView` is the only render host; the scene's
/// `PerspectiveCamera` supplies the chase pose and 68° FOV on every device.
struct RealitySceneView: View {
    let track: TrackDef
    let car: CarID

    var body: some View {
        RealityView { content in
            let root = makeRaceScene(track: track, car: car)
            content.add(root)
            #if DEBUG
            print("[Render] \(RenderStats.measure(root).summary)")
            if measuresFrames {
                let meter = FrameMeter()
                _ = content.subscribe(to: SceneEvents.Update.self) { _ in
                    if let report = meter.tick() {
                        print("[Render] \(report)")
                    }
                }
            }
            #endif
        }
        .ignoresSafeArea()
        .accessibilityIdentifier("ZoomTown.DebugScene")
    }

    private var measuresFrames: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-measure-render")
        #else
        return false
        #endif
    }
}

#if DEBUG
/// Measures the render loop rather than the display refresh: `SceneEvents.Update`
/// fires once per rendered frame in a continuously-rendering `RealityView`.
private final class FrameMeter: @unchecked Sendable {
    private let lock = NSLock()
    private var last: CFTimeInterval = 0
    private var intervals: [Double] = []
    private var warmup = 30
    private var reported = false
    private let sampleCount = 600

    /// Returns a one-line report once, after `sampleCount` steady-state frames.
    func tick() -> String? {
        lock.lock()
        defer { lock.unlock() }

        let now = CACurrentMediaTime()
        defer { last = now }
        guard last > 0 else { return nil }
        guard reported == false else { return nil }
        guard warmup == 0 else {
            warmup -= 1
            return nil
        }
        intervals.append(now - last)
        guard intervals.count >= sampleCount else { return nil }
        reported = true

        let sorted = intervals.sorted()
        let mean = sorted.reduce(0, +) / Double(sorted.count)
        let p95 = sorted[Int(Double(sorted.count) * 0.95)]
        let maximum = sorted.last ?? 0
        return String(
            format: "frames=%d avgFPS=%.1f meanMs=%.2f p95Ms=%.2f maxMs=%.2f",
            sorted.count,
            1 / mean,
            mean * 1000,
            p95 * 1000,
            maximum * 1000
        )
    }
}
#endif
