import CoreGraphics
import Foundation
import Testing
@testable import ZoomTown

/// The HUD geometry and control-state contracts that the web parity review
/// called out: the ribbon is pinned to the leading edge with the web's
/// 5 pt / 18 pt / 50 % / 26 % geometry, and every pause path drops a held
/// steering direction.
@Suite struct HUDLayoutTests {
    @Test func ribbonMatchesTheWebGeometry() {
        let layout = TrackRibbonLayout(containerHeight: 874, safeLeading: 0)
        #expect(layout.width == 18)
        #expect(layout.leading == 5)
        #expect(layout.height == 437)
        #expect(abs(layout.bottomInset - 227.24) < 0.01)
        #expect(abs(layout.centerY - (874 - 227.24 - 218.5)) < 0.01)
    }

    @Test func ribbonKeepsTheSameRatiosOnASmallScreen() {
        let layout = TrackRibbonLayout(containerHeight: 667, safeLeading: 0)
        #expect(layout.height == 333.5)
        #expect(abs(layout.bottomInset - 173.42) < 0.01)
        #expect(abs(layout.centerY - (667 - 173.42 - 166.75)) < 0.01)
    }

    @Test func ribbonRespectsTheSafeLeadingInset() {
        let layout = TrackRibbonLayout(containerHeight: 874, safeLeading: 20)
        #expect(layout.leading == 25)
        #expect(layout.centerX == 34)
    }

    @Test @MainActor func releasingSteeringClearsAHeldDirection() {
        let controls = RaceControls()
        controls.steer = -1
        controls.releaseSteering()
        #expect(controls.steer == 0)

        controls.steer = 1
        controls.releaseSteering()
        #expect(controls.steer == 0)
    }

    @Test @MainActor func boostRequestIsConsumedOnce() {
        let controls = RaceControls()
        #expect(!controls.consumeBoost())
        controls.requestBoost()
        #expect(controls.consumeBoost())
        #expect(!controls.consumeBoost())
    }
}
