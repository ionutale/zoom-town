import RealityKit
import Testing
import simd
@testable import ZoomTown

/// The five web circuits each get their own scenery set, signature landmark and
/// palette. These tests protect the registry contract, the per-track draw
/// budget, the balloon silhouette and the pooled pop/confetti effects.
@MainActor
@Suite struct TrackContentTests {
    private let webTracks: [TrackID] = [
        .sunnyTown, .parkLoop, .harborDash, .dinoValley, .candyHills
    ]

    @Test func everyWebTrackBuildsANonEmptyScene() {
        for id in webTracks {
            #expect(TrackContentRegistry.scene(for: id).children.count > 0)
        }
    }

    @Test func everyWebTrackHasItsOwnNamedContentAndSignatureLandmark() {
        let signatures: [(TrackID, [String])] = [
            (.sunnyTown, ["Fountain", "ToyShop"]),
            (.parkLoop, ["Pond", "Bandstand"]),
            (.harborDash, ["Lighthouse", "Boats"]),
            (.dinoValley, ["Volcano", "Bones"]),
            (.candyHills, ["Lollipops", "Gumdrop"])
        ]

        var sceneNames: Set<String> = []
        for (id, landmarks) in signatures {
            let scene = TrackContentRegistry.scene(for: id)
            sceneNames.insert(scene.name)
            for landmark in landmarks {
                #expect(
                    scene.findEntity(named: landmark) != nil,
                    "\(id.rawValue) is missing \(landmark)"
                )
            }
        }

        #expect(sceneNames.count == signatures.count)
    }

    @Test func everyWebTrackSceneStaysWithinTheRenderBudget() {
        for id in webTracks {
            let scene = makeRaceScene(track: TrackCatalog.def(for: id), car: .bear)
            let stats = RenderStats.measure(scene)
            #expect(stats.entities > 0, "\(id.rawValue) built no entities")
            #expect(stats.meshParts > 0, "\(id.rawValue) built no mesh parts")
            #expect(
                stats.meshParts <= 170,
                "\(id.rawValue) has \(stats.meshParts) mesh parts"
            )
        }
    }

    @Test func balloonHasBodyBandHighlightAndString() throws {
        let balloon = BalloonScene.makeBalloon(color: RenderPalette.red)
        let model = try #require(balloon.components[ModelComponent.self])
        #expect(model.materials.count == 3)
        #expect(model.mesh.contents.models.first?.parts.count == 3)
        let bounds = balloon.visualBounds(relativeTo: nil)
        #expect(bounds.extents.y > 1.4)
    }

    @Test func popAndConfettiUsePoolsAndExpire() {
        let effects = EffectsScene()
        #expect(effects.activeParticles == 0)
        #expect(effects.activeRings == 0)

        effects.pop(position: [0, 1.2, 0], color: RenderPalette.red)
        #expect(effects.activeParticles == 7)
        #expect(effects.activeRings == 1)

        effects.confettiBurst(position: [2, 1, 3])
        #expect(effects.activeParticles == 25)

        effects.update(delta: 2)
        #expect(effects.activeParticles == 0)
        #expect(effects.activeRings == 0)

        // The pool never grows: a second burst reuses the same slots.
        let childCount = effects.root.children.count
        effects.confettiBurst(position: .zero)
        #expect(effects.root.children.count == childCount)
    }
}
