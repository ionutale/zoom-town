import RealityKit
import Testing
import simd
@testable import ZoomTown

/// The render spike's geometry contract: a part list merges into one model
/// entity with one material slot per colour, and the whole race scene is built
/// from code with a chase camera and lights attached.
@MainActor
@Suite struct MeshBuilderTests {
    @Test func mergedEntityHasOnePartPerMaterialAndExpectedBounds() {
        let parts = [
            MeshPart.box(size: .init(1, 1, 1), color: .red),
            MeshPart.box(size: .init(2, 1, 1), color: .red),
            MeshPart.box(size: .init(1, 1, 1), color: .blue)
        ]
        let entity = MeshBuilder.makeEntity(name: "test", parts: parts, palette: .toyTown)
        let model = entity.components[ModelComponent.self]
        #expect(model?.mesh != nil)
        #expect(model?.materials.count == 2)
        let partCount = model?.mesh.contents.models.reduce(0) { $0 + $1.parts.count }
        #expect(partCount == 2)
        let bounds = entity.visualBounds(relativeTo: nil)
        #expect(bounds.extents.x > 0)
    }

    @Test func raceSceneContainsTrackCarSkyChaseCameraAndLight() throws {
        let scene = makeRaceScene(track: TrackCatalog.def(for: .sunnyTown), car: .bear)

        #expect(scene.findEntity(named: "Track") != nil)
        #expect(scene.findEntity(named: "Car") != nil)
        #expect(scene.findEntity(named: "Sky") != nil)
        #expect(
            scene.findEntity(named: "KeyLight")?
                .components[DirectionalLightComponent.self] != nil
        )

        let camera = try #require(scene.findEntity(named: "RaceCamera"))
        let lens = try #require(camera.components[PerspectiveCameraComponent.self])
        #expect(lens.fieldOfViewInDegrees == 68)
        let start = TrackCatalog.def(for: .sunnyTown).spline.sample(at: 0)
        #expect(abs(camera.position.y - 4.8) < 0.01)
        let behind = simd_dot(camera.position - start.position, start.tangent)
        #expect(abs(behind + 8.5) < 0.01)

        let bounds = scene.visualBounds(relativeTo: nil)
        #expect(bounds.extents.x > 0)
        #expect(bounds.extents.y > 0)
        #expect(bounds.extents.z > 0)
    }

    @Test func sunnyTownTrackMergesIntoASmallMaterialSet() throws {
        let track = TrackScene.makeTrack(TrackCatalog.def(for: .sunnyTown))
        let model = try #require(track.components[ModelComponent.self])
        #expect(model.materials.count <= 8)
        #expect(model.mesh.contents.models.isEmpty == false)

        let bounds = track.visualBounds(relativeTo: nil)
        #expect(bounds.extents.x > 100)
        #expect(bounds.extents.z > 100)
    }
}
