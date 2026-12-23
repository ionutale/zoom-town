import Foundation
import Testing
@testable import ZoomTown

/// The scripted drive behind the App Preview: pure-pursuit steering toward the
/// next balloon must collect the early balloons without a rail touch or the
/// idle autopilot taking over.
@MainActor
@Suite struct PreviewScenarioTests {
    private let step = 0.05

    private func startRacing(_ session: RaceSession, track: TrackDef) {
        session.start(track: track, car: .polarBear)
        for _ in 0..<60 { session.step(delta: step) }
        #expect(session.phase == .racing)
    }

    @Test func scriptedDriveCollectsThreeBalloonsWithNoRailOrAutopilot() {
        let session = RaceSession()
        let track = TrackCatalog.def(for: .snowTown)
        startRacing(session, track: track)

        var firstPop: Double?
        var boostRequested = false
        var sawAutopilot = false
        var sawRail = false
        let frames = Int(PreviewScenario.raceSeconds / step)

        for frame in 0..<frames {
            let time = Double(frame) * step
            var boostNow = false
            if let firstPop, !boostRequested,
               time - firstPop >= PreviewScenario.boostDelay {
                boostRequested = true
                boostNow = true
            }
            let steer = PreviewScenario.steering(session: session, track: track)
            session.input = CarInput(steer: steer, boost: boostNow)
            session.step(delta: step)
            if firstPop == nil, session.collectedBalloons >= 1 {
                firstPop = time
            }
            sawAutopilot = sawAutopilot || session.carState.autopilot
            sawRail = sawRail || session.carState.onRail
        }

        #expect(session.collectedBalloons >= 3)
        #expect(firstPop != nil)
        #expect(boostRequested)
        #expect(!sawAutopilot)
        #expect(!sawRail)
    }
}
