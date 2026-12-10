import RealityKit
import Testing
import simd
@testable import ZoomTown

/// Snow Town is the sixth circuit and the polar bear snowplow is the fifth car.
/// Both are iOS-only content: they stay locked in the Free tier and arrive with
/// the Full unlock. These tests protect the catalog entry, the closed 400 m
/// spline, the cold palette, the signature landmarks, the render budget and the
/// cosmetic-only snowplow.
@MainActor
@Suite struct SnowTownTests {
    private var snowTown: TrackDef { TrackCatalog.def(for: .snowTown) }

    @Test func snowTownIsSixthTrackAndPolarBearIsFifthCar() {
        #expect(TrackCatalog.all.count == 6)
        #expect(TrackCatalog.def(for: .snowTown).width == 8)
        #expect(CarID.allCases.count == 5)
    }

    @Test func snowTownIsLockedInFreeTier() {
        #expect(availableTracks(for: .free).contains(.snowTown) == false)
        #expect(availableTracks(for: .full).contains(.snowTown) == true)
        #expect(availableTracks(for: .free) == [.sunnyTown])
        #expect(availableTracks(for: .full) == TrackID.allCases)

        #expect(availableCars(for: .free).contains(.polarBear) == false)
        #expect(availableCars(for: .full).contains(.polarBear) == true)
        #expect(availableCars(for: .free) == [.bear])
        #expect(availableCars(for: .full) == CarID.allCases)
    }

    @Test func snowTownIsAClosedCircuitOfAboutFourHundredMetres() {
        #expect(abs(snowTown.length - 400) < 20, "Snow Town is \(snowTown.length) m")
        #expect(snowTown.width == TrackTuning.width)
        #expect(snowTown.spline.length == snowTown.length)
        #expect(StarRules.laps == 3)
        #expect(StarRules.balloonsPerLap == 5)

        let start = snowTown.spline.sample(at: 0).position
        let end = snowTown.spline.sample(at: 1).position
        #expect(simd_distance(start, end) < 0.001)
        #expect(abs(start.y) < 0.0001)
        // The start line and gantry sit on the first control point.
        #expect(simd_distance(start, SIMD3<Float>(-72, 0, 42)) < 0.001)
    }

    @Test func snowTownIsADifferentCircuitAndThemeFromSunnyTown() {
        let sunny = TrackCatalog.def(for: .sunnyTown)
        #expect(snowTown.id != sunny.id)
        #expect(snowTown.length != sunny.length)
        #expect(snowTown.theme != sunny.theme)
        #expect(snowTown.theme.rawValue == "snow")

        let probes: [Float] = [0.25, 0.5, 0.75]
        for t in probes {
            let snow = snowTown.spline.sample(at: t).position
            let warm = sunny.spline.sample(at: t).position
            #expect(
                simd_distance(snow, warm) > 5,
                "Snow Town mirrors Sunny Town at \(t)"
            )
        }
    }

    @Test func snowTownContentIsNonEmptyAndUsesTheSnowPalette() {
        let scene = TrackContentRegistry.scene(for: .snowTown)
        #expect(scene.children.count > 0)
        #expect(scene.name == "SnowTownContent")

        let builder = TrackContentRegistry.builder(for: .snowTown)
        #expect(
            String(describing: type(of: builder)) == "SnowTownScene",
            "Snow Town still falls back to \(type(of: builder))"
        )

        let snowPalette = snowTown.theme.palette
        let sunnyPalette = TrackCatalog.def(for: .sunnyTown).theme.palette
        #expect(snowPalette.sky != sunnyPalette.sky)
        #expect(snowPalette.ground != sunnyPalette.ground)
    }

    @Test func everyCircuitHasANonEmptyDistinctScene() {
        var names: Set<String> = []
        for id in TrackID.allCases {
            let scene = TrackContentRegistry.scene(for: id)
            #expect(scene.children.count > 0, "\(id.rawValue) built no scenery")
            #expect(scene.name.isEmpty == false, "\(id.rawValue) has no name")
            names.insert(scene.name)
        }
        #expect(TrackID.allCases.count == 6)
        #expect(names.count == TrackID.allCases.count)
    }

    @Test func snowTownHasItsSignatureLandmarks() {
        let scene = TrackContentRegistry.scene(for: .snowTown)
        let landmarks = [
            "IceArch",
            "Chalet",
            "Snowman",
            "FrozenPond",
            "PineForest",
            "SnowBanks",
            "IceCastle"
        ]
        for landmark in landmarks {
            #expect(
                scene.findEntity(named: landmark) != nil,
                "Snow Town is missing \(landmark)"
            )
        }
    }

    @Test func snowTownStaysWithinTheRenderBudget() {
        let scene = makeRaceScene(track: snowTown, car: .polarBear)
        let stats = RenderStats.measure(scene)
        print("Snow Town render: \(stats.summary)")
        #expect(stats.entities > 0)
        #expect(stats.meshParts > 0)
        #expect(stats.meshParts <= 170, "Snow Town has \(stats.meshParts) mesh parts")
    }

    @Test func polarBearSnowplowExistsAndIsCosmeticallyDistinct() throws {
        let plow = CarScene.makeEntity(for: .polarBear)
        let bear = CarScene.makeCar(.bear)

        let plowModel = try #require(plow.components[ModelComponent.self])
        let bearModel = try #require(bear.components[ModelComponent.self])

        let plowBounds = plow.visualBounds(relativeTo: nil)
        let bearBounds = bear.visualBounds(relativeTo: nil)

        // The blade reaches past the standard bumper and both front corners.
        #expect(plowBounds.max.z > 1.3)
        #expect(bearBounds.max.z < 1.25)
        #expect(plowBounds.extents.x > bearBounds.extents.x)
        #expect(plowBounds.extents.x > 1.9)

        let plowTriangles = triangleCount(plowModel)
        let bearTriangles = triangleCount(bearModel)
        #expect(
            plowTriangles > bearTriangles,
            "The snowplow adds no geometry over the Bear car"
        )

        // A white polar bear driver and a red scarf both reach the palette.
        let palette = CarScene.colors(for: .polarBear)
        #expect(palette.fur == RenderPalette.white)
        #expect(palette.scarf == RenderPalette.red)
        #expect(CarScene.colors(for: .bear).fur != palette.fur)
        #expect(CarScene.colors(for: .bear).scarf == nil)
    }

    private func triangleCount(_ model: ModelComponent) -> Int {
        model.mesh.contents.models.reduce(0) { total, meshModel in
            total + meshModel.parts.reduce(0) { sum, part in
                sum + (part.triangleIndices?.count ?? 0) / 3
            }
        }
    }
}
