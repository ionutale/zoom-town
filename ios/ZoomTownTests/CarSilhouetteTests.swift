import RealityKit
import Testing
import simd
@testable import ZoomTown

/// SPEC 5.4: a car is never identifiable by colour alone. Every driver has a
/// distinct ear, muzzle and tail silhouette, in the 3D car and in the garage
/// mark. The polar bear keeps its scarf and snowplow on top of that.
@Suite @MainActor struct CarSilhouetteTests {
    @Test func theFiveDriversHaveFiveDifferentSilhouettes() {
        let shapes = CarID.allCases.map(CarScene.driverShape(for:))

        #expect(Set(shapes.map(\.ears)) == Set(CarScene.DriverShape.Ears.allCases))
        #expect(Set(shapes.map(\.tail)) == Set(CarScene.DriverShape.Tail.allCases))
        #expect(Set(shapes).count == 5, "Two drivers share a silhouette")
        #expect(CarScene.driverShape(for: .bear) != CarScene.driverShape(for: .polarBear))
    }

    @Test func theGarageMarkUsesTheSameSilhouetteAsThe3DCar() {
        var marks: Set<CarScene.DriverShape> = []
        for car in CarID.allCases {
            let shape = CarMark.silhouette(for: car)
            #expect(shape == CarScene.driverShape(for: car))
            marks.insert(shape)
        }
        #expect(marks.count == CarID.allCases.count)
    }

    @Test func everyDriverRendersDistinctGeometry() {
        var positions: [[SIMD3<Float>]] = []
        var bounds: [(min: SIMD3<Float>, max: SIMD3<Float>)] = []

        for car in CarID.allCases {
            let parts = CarScene.driverParts(for: car)
            #expect(!parts.isEmpty)
            positions.append(parts.flatMap(\.positions))
            bounds.append(boundsOf(parts))
        }

        for first in positions.indices {
            for second in positions.indices where second > first {
                #expect(positions[first] != positions[second])
                #expect(bounds[first] != bounds[second])
            }
        }
    }

    @Test func everyCarEntityRendersItsOwnSilhouette() throws {
        for car in CarID.allCases {
            let entity = CarScene.makeCar(car)
            #expect(entity.name == "Car")
            #expect(entity.components[ModelComponent.self] != nil)
            #expect(entity.visualBounds(relativeTo: nil).extents.y > 1.4)
        }

        // The polar bear's plow is still the widest car, and the five rendered
        // bounds are all different.
        let cars = CarID.allCases.map { CarScene.makeCar($0) }
        let bounds = cars.map { $0.visualBounds(relativeTo: nil) }
        for first in bounds.indices {
            for second in bounds.indices where second > first {
                #expect(bounds[first].extents != bounds[second].extents)
            }
        }
        let polarExtent = bounds[CarID.allCases.firstIndex(of: .polarBear) ?? 4].extents.x
        let others = bounds.enumerated()
            .filter { CarID.allCases[$0.offset] != .polarBear }
            .map(\.element.extents.x)
        #expect(others.allSatisfy { polarExtent > $0 })
    }

    @Test func theSnowplowBeaconClearsTheDriversHead() throws {
        // The gold beacon sits behind the driver on the cabin roof. The head
        // sphere is centred at z -0.06 with radius 0.27, so its rear surface is
        // z -0.33. A return to the old roof position would fail this check.
        let beaconParts = CarScene.parts(for: .polarBear).filter {
            $0.color == RenderPalette.gold
        }
        let beacon = try #require(beaconParts.count == 1 ? beaconParts.first : nil)
        let box = boundsOf([beacon])
        let centreZ = (box.min.z + box.max.z) / 2

        #expect(abs(centreZ - -0.50) < 0.001)
        #expect(box.max.z < -0.33, "The beacon intersects the driver's head")
        #expect(box.min.y >= 1.20, "The beacon floats off the cabin roof")
    }

    private func boundsOf(
        _ parts: [MeshPart]
    ) -> (min: SIMD3<Float>, max: SIMD3<Float>) {
        var minimum = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var maximum = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        for part in parts {
            for position in part.positions {
                minimum = simd_min(minimum, position)
                maximum = simd_max(maximum, position)
            }
        }
        return (minimum, maximum)
    }
}
