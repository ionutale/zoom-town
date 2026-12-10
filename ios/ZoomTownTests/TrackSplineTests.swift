import Foundation
import simd
import Testing
@testable import ZoomTown

@Suite struct TrackSplineTests {
    @Test func everyTrackIsClosedAndPositiveLength() {
        for track in TrackCatalog.all {
            let start = track.spline.sample(at: 0).position
            let end = track.spline.sample(at: 1).position
            #expect(track.length > 0)
            #expect(simd_distance(start, end) < 0.001)
        }
    }

    @Test func lateralClampKeepsCarOnRoad() {
        let track = TrackCatalog.def(for: .sunnyTown)
        #expect(abs(track.spline.clamp(4.1)) <= track.width / 2)
        #expect(abs(track.spline.clamp(-4.1)) <= track.width / 2)
        #expect(track.width == TrackTuning.width)
        #expect(TrackTuning.carWidth == 1.4)
    }

    @Test func lapWrapDoesNotDoubleCount() {
        let wrapped = TrackSpline.wrap(0.99 + 0.02)
        #expect(abs(wrapped - 0.01) < 0.0001)
        #expect(wrapped < 1)

        let beforeStart = TrackSpline.wrap(-0.01)
        #expect(abs(beforeStart - 0.99) < 0.0001)
        #expect(beforeStart < 1)
    }

    @Test func catalogHasTheSixCircuitsInOrder() {
        #expect(TrackCatalog.all.map(\.id) == [
            .sunnyTown, .parkLoop, .harborDash, .dinoValley, .candyHills, .snowTown
        ])
        #expect(
            TrackCatalog.all.map(\.theme)
                == [.sunny, .park, .harbor, .dino, .candy, .snow]
        )
        for id in TrackID.allCases {
            #expect(TrackCatalog.def(for: id).id == id)
        }
    }

    @Test func lengthsMatchTheCatalog() throws {
        let expected: [TrackID: Float] = [
            .sunnyTown: 455.956,
            .parkLoop: 352.648,
            .harborDash: 431.220,
            .dinoValley: 391.937,
            .candyHills: 374.262,
            .snowTown: 401.586
        ]
        #expect(expected.count == TrackID.allCases.count)
        for track in TrackCatalog.all {
            let target = try #require(expected[track.id])
            #expect(abs(track.length - target) < 0.2)
            #expect(track.spline.length == track.length)
        }
    }

    @Test func sampleReturnsAUnitFrameAroundTheLoop() {
        let track = TrackCatalog.def(for: .sunnyTown)
        for t in stride(from: Float(0), to: 1, by: 0.05) {
            let sample = track.spline.sample(at: t)
            #expect(abs(simd_length(sample.tangent) - 1) < 0.001)
            #expect(abs(simd_length(sample.normal) - 1) < 0.001)
            #expect(abs(simd_dot(sample.tangent, sample.normal)) < 0.001)
            #expect(abs(sample.position.y) < 0.0001)
            #expect(abs(sample.normal.y) < 0.0001)
            #expect(abs(sample.progress - t) < 0.0001)
        }
    }

    @Test func sampleStartsOnTheFirstControlPoint() {
        let track = TrackCatalog.def(for: .parkLoop)
        let start = track.spline.sample(at: 0).position
        #expect(simd_distance(start, SIMD3<Float>(-70, 0, 40)) < 0.001)
    }

    @Test func projectRecoversProgressAndLateralOffset() {
        let track = TrackCatalog.def(for: .candyHills)
        for t in [Float(0.1), 0.33, 0.5, 0.77, 0.95] {
            let sample = track.spline.sample(at: t)
            for lateral in [Float(-3), 0, 2.5] {
                let point = sample.position + sample.normal * lateral
                let projection = track.spline.project(point)
                #expect(abs(projection.progress - t) < 0.002)
                #expect(abs(projection.lateral - lateral) < 0.05)
            }
        }
    }

    @Test func clampHandlesTheExactHalfWidthBoundary() {
        let track = TrackCatalog.def(for: .harborDash)
        #expect(track.spline.clamp(4) == 4)
        #expect(track.spline.clamp(-4) == -4)
        #expect(track.spline.clamp(0) == 0)
    }
}
