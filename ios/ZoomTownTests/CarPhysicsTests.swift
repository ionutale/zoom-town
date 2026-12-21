import Foundation
import Testing
@testable import ZoomTown

@Suite struct CarPhysicsTests {
    private let step = 1.0 / 60.0
    private let track = TrackCatalog.def(for: .sunnyTown)

    /// A long, flat test circuit. The bottom side is a straight run of
    /// collinear control points, so acceleration and boost can be measured
    /// without the Sunny Town opening curve.
    private var straightTrack: TrackDef {
        TrackDef(
            id: .sunnyTown,
            theme: .sunny,
            controlPoints: [
                TrackControlPoint(x: -200, z: -50),
                TrackControlPoint(x: -100, z: -50),
                TrackControlPoint(x: 0, z: -50),
                TrackControlPoint(x: 100, z: -50),
                TrackControlPoint(x: 200, z: -50),
                TrackControlPoint(x: 200, z: 50),
                TrackControlPoint(x: 0, z: 50),
                TrackControlPoint(x: -200, z: 50)
            ]
        )
    }

    /// Progress in the middle of the straight bottom side.
    private let straightProgress: Float = 0.15

    private func straightCar() -> CarPhysics {
        var car = CarPhysics()
        car.state.progress = straightProgress
        return car
    }

    @Test func carAcceleratesToCruise() {
        var car = straightCar()
        let track = straightTrack
        for _ in 0..<120 { _ = car.step(delta: 1.0 / 60.0, input: .neutral, track: track) }
        #expect(car.state.speed > 10.5 && car.state.speed <= 11.6)
    }

    @Test func launchReachesCruiseWithinOneAndAHalfSeconds() {
        var car = straightCar()
        let track = straightTrack
        for _ in 0..<90 { _ = car.step(delta: step, input: .neutral, track: track) }
        #expect(abs(car.state.speed - CarTuning.cruise) < 0.001)
    }

    @Test func fullLockAtCruiseTurnsFortyDegreesInAQuarterSecond() {
        var car = straightCar()
        let track = straightTrack
        _ = car.step(delta: step, input: .neutral, track: track)
        car.state.speed = CarTuning.cruise
        let startHeading = car.state.heading
        for _ in 0..<15 { _ = car.step(delta: step, input: CarInput(steer: -1), track: track) }
        // 2.8 rad/s for 0.25 s is 0.70 rad; allow for the small tangent pull.
        #expect(car.state.heading - startHeading > 0.65)
        #expect(car.state.heading - startHeading < 0.72)
    }

    @Test func boostWithNoChargesDoesNothing() {
        var car = straightCar()
        let track = straightTrack
        _ = car.step(delta: step, input: .neutral, track: track)
        let result = car.step(delta: step, input: CarInput(boost: true), track: track)
        #expect(result.state.boostCharges == 0)
        #expect(result.state.boostRemaining == 0)
        #expect(result.state.speed <= CarTuning.cruise)
    }

    @Test func carMakesProgressAlongTheTrack() {
        var car = straightCar()
        let track = straightTrack
        for _ in 0..<120 { _ = car.step(delta: step, input: .neutral, track: track) }
        #expect(car.state.progress > straightProgress)
        #expect(car.state.progress < straightProgress + 0.05)
    }

    @Test func unsteeredCarDriftsOnACurve() {
        // The world-space car does not follow the Sunny Town opening curve on
        // its own; it drifts towards a rail until a rail touch aligns it.
        var car = CarPhysics()
        for _ in 0..<60 { _ = car.step(delta: step, input: .neutral, track: track) }
        #expect(abs(car.state.lateral) > 0.2)

        var touchedRail = false
        for _ in 0..<120 {
            let result = car.step(delta: step, input: .neutral, track: track)
            touchedRail = touchedRail || result.railContact
        }
        #expect(touchedRail)
    }

    @Test func boostLastsTwoSecondsAndReturnsToCruise() {
        var car = straightCar()
        let track = straightTrack
        _ = car.step(delta: step, input: .neutral, track: track)
        car.state.speed = CarTuning.cruise
        car.state.boostCharges = 1

        let started = car.step(delta: step, input: CarInput(boost: true), track: track)
        #expect(started.state.boostCharges == 0)
        #expect(started.state.boostRemaining > 1.9)

        // 120 steps of 1/60 s is exactly the two-second boost.
        for _ in 0..<119 { _ = car.step(delta: step, input: .neutral, track: track) }
        #expect(car.state.boostRemaining < 0.001)
        #expect(car.state.speed > CarTuning.cruise * CarTuning.boostMultiplier - 0.1)

        // The boost target is gone, so the car brakes back to the assisted cruise.
        for _ in 0..<30 { _ = car.step(delta: step, input: .neutral, track: track) }
        #expect(abs(car.state.speed - CarTuning.cruise) < 0.01)
    }

    @Test func railClampKeepsCarCentreInsideMaxLateral() {
        var car = straightCar()
        let track = straightTrack
        for _ in 0..<60 { _ = car.step(delta: step, input: .neutral, track: track) }

        var touchedRail = false
        var maxLateralSeen: Float = 0
        for _ in 0..<180 {
            let result = car.step(delta: step, input: CarInput(steer: 1), track: track)
            touchedRail = touchedRail || result.railContact
            maxLateralSeen = max(maxLateralSeen, abs(car.state.lateral))
            #expect(abs(car.state.lateral) <= TrackTuning.maxLateral + 0.001)
        }

        #expect(touchedRail)
        #expect(maxLateralSeen > TrackTuning.maxLateral - 0.05)
        #expect(car.state.speed <= CarTuning.cruise * 0.9 + 0.2)
    }

    @Test func carCentreLimitMatchesTheWeb() {
        #expect(abs(TrackTuning.maxLateral - 3.1) < 0.0001)
        #expect(abs(TrackTuning.maxLateral - (TrackTuning.width / 2 - 0.9)) < 0.0001)
        #expect(TrackTuning.maxLateral < TrackTuning.width / 2)
        // `TrackSpline.clamp` stays the generic geometric helper for Task 3.
        #expect(track.spline.clamp(4) == TrackTuning.width / 2)
    }

    @Test func guardrailCutsMatchTheWebFactors() {
        let assistedClean = CarTuning.targetSpeed(
            advanced: false,
            straightTime: 0,
            boosting: false,
            railContact: false
        )
        let assistedRail = CarTuning.targetSpeed(
            advanced: false,
            straightTime: 0,
            boosting: false,
            railContact: true
        )
        #expect(abs(assistedRail - assistedClean * 0.9) < 0.0001)

        let advancedClean = CarTuning.targetSpeed(
            advanced: true,
            straightTime: 0,
            boosting: false,
            railContact: false
        )
        let advancedRail = CarTuning.targetSpeed(
            advanced: true,
            straightTime: 0,
            boosting: false,
            railContact: true
        )
        #expect(abs(advancedRail - advancedClean * 0.65) < 0.0001)
    }

    @Test func autopilotEngagesAfterFiveIdleSecondsAndReleasesOnInput() {
        var car = straightCar()
        let track = straightTrack
        for _ in 0..<288 { _ = car.step(delta: step, input: .neutral, track: track) }
        #expect(!car.state.autopilot)

        for _ in 0..<24 { _ = car.step(delta: step, input: .neutral, track: track) }
        #expect(car.state.autopilot)

        _ = car.step(delta: step, input: CarInput(steer: 0.6), track: track)
        #expect(!car.state.autopilot)

        // Autopilot pulls a car that wandered to the side back to the middle.
        var centred = straightCar()
        centred.state.lateral = 3
        let startProgress = centred.state.progress
        _ = centred.step(delta: step, input: .neutral, track: track)
        for _ in 0..<311 { _ = centred.step(delta: step, input: .neutral, track: track) }
        #expect(centred.state.autopilot)
        for _ in 0..<180 { _ = centred.step(delta: step, input: .neutral, track: track) }
        #expect(abs(centred.state.lateral) < 1)
        #expect(centred.state.progress > startProgress)
    }

    @Test func advancedHasNoAutopilotAndHonoursDeadZone() {
        // Advanced driving never hands control to the autopilot and reaches
        // its 52 km/h straight-line top speed.
        var car = straightCar()
        let track = straightTrack
        for _ in 0..<360 {
            _ = car.step(
                delta: step,
                input: CarInput(steer: 0, boost: false, advancedDrag: 0),
                track: track
            )
        }
        #expect(!car.state.autopilot)
        #expect(car.state.speed > 14.3)

        // A drag inside the 6 px dead zone (6 / 64) must not turn the car. A
        // control car with zero drag isolates any track-follow drift.
        var deadCar = straightCar()
        var controlCar = straightCar()
        let advancedNeutral = CarInput(steer: 0, boost: false, advancedDrag: 0)
        _ = deadCar.step(delta: step, input: advancedNeutral, track: track)
        deadCar.state.speed = 10
        _ = controlCar.step(delta: step, input: advancedNeutral, track: track)
        controlCar.state.speed = 10
        for _ in 0..<30 {
            _ = deadCar.step(
                delta: step,
                input: CarInput(steer: 0, boost: false, advancedDrag: 0.05),
                track: track
            )
            _ = controlCar.step(
                delta: step,
                input: CarInput(steer: 0, boost: false, advancedDrag: 0),
                track: track
            )
        }
        #expect(abs(deadCar.state.lateral - controlCar.state.lateral) < 0.01)

        for _ in 0..<30 {
            _ = deadCar.step(
                delta: step,
                input: CarInput(steer: 0, boost: false, advancedDrag: 1),
                track: track
            )
            _ = controlCar.step(
                delta: step,
                input: CarInput(steer: 0, boost: false, advancedDrag: 0),
                track: track
            )
        }
        #expect(abs(deadCar.state.lateral - controlCar.state.lateral) > 0.2)
    }

    @Test func tuningMatchesTheAgreedValues() {
        #expect(abs(CarTuning.cruise - 11.5) < 0.0001)
        #expect(abs(CarTuning.advancedCruise - Float(50 / 3.6)) < 0.0001)
        #expect(abs(CarTuning.advancedTop - Float(52 / 3.6)) < 0.0001)

        let assisted = CarTuning.targetSpeed(
            advanced: false,
            straightTime: 0,
            boosting: false,
            railContact: false
        )
        #expect(abs(assisted - 11.5) < 0.0001)
        #expect(abs(CarTuning.acceleration - 8) < 0.0001)
        #expect(abs(CarTuning.brakeMultiplier - 2.2) < 0.0001)
        #expect(abs(CarTuning.coastBrakeMultiplier - 2) < 0.0001)
        #expect(abs(CarTuning.steeringRate(speed: 0) - 3.1) < 0.0001)
        #expect(abs(CarTuning.steeringRate(speed: CarTuning.cruise) - 2.8) < 0.0001)
        #expect(abs(CarTuning.railTargetFactor - 0.9) < 0.0001)
        #expect(abs(CarTuning.advancedRailTargetFactor - 0.65) < 0.0001)

        let advancedCruise = CarTuning.targetSpeed(
            advanced: true,
            straightTime: 0,
            boosting: false,
            railContact: false
        )
        let advancedTop = CarTuning.targetSpeed(
            advanced: true,
            straightTime: 2.5,
            boosting: false,
            railContact: false
        )
        #expect(abs(advancedCruise - Float(50 / 3.6)) < 0.0001)
        #expect(abs(advancedTop - Float(52 / 3.6)) < 0.0001)

        let assistedBoost = CarTuning.targetSpeed(
            advanced: false,
            straightTime: 0,
            boosting: true,
            railContact: false
        )
        #expect(abs(assistedBoost - 11.5 * 1.4) < 0.0001)

        let advancedBoost = CarTuning.targetSpeed(
            advanced: true,
            straightTime: 0,
            boosting: true,
            railContact: false
        )
        #expect(abs(advancedBoost - Float(50 / 3.6) * 1.15) < 0.001)
    }

    @Test func wrongWayAutoRecoversToLastSafePointAndKeepsBoost() {
        var car = straightCar()
        let track = straightTrack
        for _ in 0..<70 { _ = car.step(delta: step, input: .neutral, track: track) }
        let safeProgress = car.state.progress
        car.state.boostCharges = 2

        let frame = track.spline.sample(at: car.state.progress)
        car.state.heading = atan2(frame.tangent.x, frame.tangent.z) + .pi

        // Hold the car still so it cannot reach a rail and be turned around
        // before the wrong-way timer fires.
        var recoveryStep: Int?
        for index in 0..<150 {
            car.state.speed = 0
            let result = car.step(delta: step, input: .neutral, track: track)
            if result.recovered {
                recoveryStep = index
                break
            }
        }

        #expect(recoveryStep != nil)
        // Recovered before the two-second stuck timer, so this is wrong-way.
        #expect((recoveryStep ?? 999) <= 100)
        #expect(car.state.speed == 0)
        #expect(abs(car.state.progress - safeProgress) < 0.02)
        #expect(car.state.boostCharges == 2)
    }

    @Test func advancedKeepsAutoRecover() {
        var car = straightCar()
        let track = straightTrack
        for _ in 0..<70 {
            _ = car.step(
                delta: step,
                input: CarInput(steer: 0, boost: false, advancedDrag: 0),
                track: track
            )
        }

        let frame = track.spline.sample(at: car.state.progress)
        car.state.heading = atan2(frame.tangent.x, frame.tangent.z) + .pi

        var recoveryStep: Int?
        for index in 0..<150 {
            car.state.speed = 0
            let result = car.step(
                delta: step,
                input: CarInput(steer: 0, boost: false, advancedDrag: 0),
                track: track
            )
            if result.recovered {
                recoveryStep = index
                break
            }
        }

        #expect(recoveryStep != nil)
        #expect((recoveryStep ?? 999) <= 100)
        #expect(car.state.speed == 0)
    }

    @Test func stuckAutoRecoversAfterTwoSecondsAndKeepsBoost() {
        var car = straightCar()
        let track = straightTrack
        _ = car.step(delta: step, input: .neutral, track: track)
        car.state.boostCharges = 2

        var recovered = false
        for _ in 0..<150 {
            car.state.speed = 0
            let result = car.step(delta: step, input: .neutral, track: track)
            if result.recovered {
                recovered = true
                break
            }
        }

        #expect(recovered)
        #expect(car.state.speed == 0)
        #expect(car.state.boostCharges == 2)
    }

    @Test func invalidDeltaIsANoOpAndLargeDeltaIsClamped() {
        var car = straightCar()
        let track = straightTrack
        let before = car.state
        let noOp = car.step(delta: 0, input: .neutral, track: track)
        #expect(car.state == before)
        #expect(noOp.state == before)
        #expect(!noOp.recovered)

        _ = car.step(delta: .nan, input: .neutral, track: track)
        #expect(car.state == before)

        // A backgrounded app can only advance the simulation by 50 ms.
        _ = car.step(delta: 1, input: .neutral, track: track)
        #expect(
            abs(car.state.speed - CarTuning.acceleration * Float(CarTuning.maxStep)) < 0.001
        )
    }

    @Test func boostChargesStayInsideTheirRange() {
        var car = straightCar()
        let track = straightTrack
        car.state.boostCharges = 99
        _ = car.step(delta: step, input: .neutral, track: track)
        #expect(car.state.boostCharges == CarTuning.maxCharges)

        car.state.boostCharges = -5
        let result = car.step(delta: step, input: CarInput(boost: true), track: track)
        #expect(result.state.boostCharges == 0)
        #expect(result.state.boostRemaining == 0)

        car.addCharge()
        car.addCharge()
        car.addCharge()
        car.addCharge()
        #expect(car.state.boostCharges == CarTuning.maxCharges)
    }
}
