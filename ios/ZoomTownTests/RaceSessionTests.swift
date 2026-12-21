import Foundation
import simd
import Testing
@testable import ZoomTown

/// The race orchestration: phase machine, lap counting, balloons, results and
/// the trophy. The car itself is covered by `CarPhysicsTests`; these tests run
/// the whole session so the wiring is what fails when it breaks.
@MainActor
@Suite struct RaceSessionTests {
    private let step = 0.05

    /// A closed test circuit whose start sits in the middle of the bottom
    /// straight. The car spawns pointing along +X, so the opening metres are
    /// straight and a centred car cannot miss the first balloon.
    private var testTrack: TrackDef {
        TrackDef(
            id: .sunnyTown,
            theme: .sunny,
            controlPoints: [
                TrackControlPoint(x: 0, z: -40),
                TrackControlPoint(x: 70, z: -40),
                TrackControlPoint(x: 70, z: 40),
                TrackControlPoint(x: 0, z: 40),
                TrackControlPoint(x: -70, z: 40),
                TrackControlPoint(x: -70, z: -40)
            ]
        )
    }

    /// A small steering controller that holds the car near the centreline so
    /// pickups and laps are deterministic. Positive lateral is along the
    /// track's right-hand normal; negative steer turns the car back towards it.
    private func centreInput(for session: RaceSession) -> CarInput {
        CarInput(steer: -Double(session.carState.lateral) * 0.5)
    }

    private func startRacing(_ session: RaceSession, track: TrackDef) {
        session.start(track: track, car: .bear)
        // The countdown is exactly 3 s at 50 ms steps.
        for _ in 0..<60 { session.step(delta: step) }
        #expect(session.phase == .racing)
    }

    private func drive(_ session: RaceSession, seconds: Double) {
        var elapsed = 0.0
        while elapsed < seconds, session.phase == .racing {
            session.input = centreInput(for: session)
            session.step(delta: step)
            elapsed += step
        }
    }

    // MARK: - Helpers for the result path

    private func save(bestStars: Int, trophySeen: Bool = false) -> SaveData {
        let profile = Profile(
            avatar: .star,
            bestStars: bestStars,
            selectedCar: .bear,
            selectedTrack: .sunnyTown,
            tutorialSeen: false,
            trophySeen: trophySeen,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        return SaveData(profiles: [profile, nil, nil], settings: .default)
    }

    /// A field holding exactly `count` collected balloons, built through the
    /// real pickup API so the session sees a genuine total.
    private func balloonField(_ count: Int, track: TrackDef) -> BalloonField {
        var field = BalloonField()
        var remaining = count
        for lap in 0..<StarRules.laps {
            field.setLap(lap)
            for balloon in field.visible() {
                guard remaining > 0 else { break }
                var player = CarState.neutral
                player.progress = balloon.progress
                player.lateral = balloon.lateral
                _ = field.collect(player: player, track: track)
                remaining -= 1
            }
            if remaining == 0 { break }
        }
        return field
    }

    private func sessionWithBalloons(_ count: Int) -> RaceSession {
        RaceSession(balloons: balloonField(count, track: testTrack))
    }

    /// A session at the moment the results screen appears: the race has
    /// finished and the recorded balloon total is set.
    private func finishedSession(_ count: Int) -> RaceSession {
        let session = sessionWithBalloons(count)
        session.phase = .finished
        return session
    }

    // MARK: - Spawn and countdown grid

    private func startHeading(of track: TrackDef) -> Float {
        let tangent = track.spline.sample(at: 0).tangent
        return Float(atan2(Double(tangent.x), Double(tangent.z)))
    }

    @Test func startSpawnsTheCarAtTheTrackStartPose() {
        for track in [testTrack, TrackCatalog.def(for: .sunnyTown)] {
            let session = RaceSession()
            session.start(track: track, car: .bear)

            let expected = startHeading(of: track)
            #expect(session.carState.progress == 0)
            #expect(session.carState.lateral == 0)
            #expect(abs(session.carState.heading - expected) < 0.0001)

            // The countdown holds the pose and the first racing frame must not
            // snap the car from +Z to the road tangent.
            let startPose = session.carState.heading
            for _ in 0..<60 { session.step(delta: step) }
            #expect(session.phase == .racing)
            #expect(abs(session.carState.heading - startPose) < 0.001)

            session.step(delta: step)
            #expect(abs(session.carState.heading - startPose) < 0.1)
        }
    }

    @Test func startShowsTheRivalGridDuringCountdown() {
        let session = RaceSession()
        let track = testTrack
        session.start(track: track, car: .bear)

        #expect(session.phase == .countdown)
        #expect(session.rivals.count == 3)

        let gaps: [Float] = [5, 10, 15]
        let lanes: [Float] = [-2.25, 0, 2.25]
        for (index, rival) in session.rivals.enumerated() {
            #expect(abs(rival.lane - lanes[index]) < 0.0001)
            let expected = TrackSpline.wrap(gaps[index] / track.length)
            #expect(abs(rival.progress - expected) < 0.0001)
        }

        // Race-progress dots start at zero, matching the web's subtraction of
        // each rival's starting gap. The 3D states keep the 5/10/15 m head
        // start asserted above.
        #expect(session.hud.rivals.count == 3)
        #expect(session.hud.rivals.allSatisfy { $0.progress == 0 })

        let grid = session.rivals.map(\.progress)
        for _ in 0..<60 { session.step(delta: step) }
        #expect(session.phase == .racing)
        #expect(session.rivals.map(\.progress) == grid)

        session.step(delta: step)
        for (index, rival) in session.rivals.enumerated() {
            #expect(rival.progress > grid[index])
        }
    }

    @Test func heldSteerDuringCountdownAppliesOnTheFirstRacingFrame() {
        let session = RaceSession()
        let track = testTrack
        session.start(track: track, car: .bear)
        let startHeading = session.carState.heading
        session.input = CarInput(steer: -1)
        for _ in 0..<60 { session.step(delta: step) }
        #expect(session.phase == .racing)
        #expect(abs(session.carState.heading - startHeading) < 0.0001)
        #expect(session.carState.speed == 0)

        session.step(delta: step)
        #expect(session.carState.heading > startHeading + 0.1)
        #expect(session.carState.speed > 0)
    }

    // MARK: - Phase, laps and finish

    @Test func countdownThenThreeLapsFinishOnce() {
        let session = RaceSession()
        let track = testTrack
        session.start(track: track, car: .bear)

        #expect(session.phase == .countdown)
        #expect(session.countdown == 3)
        #expect(session.hud.lap == 1)
        #expect(session.carState.progress == 0)

        for _ in 0..<60 { session.step(delta: step) }
        #expect(session.phase == .racing)
        #expect(session.countdown == 0)

        var transitions: [Int] = []
        var lastLap = session.hud.lap
        var steps = 0
        while session.phase == .racing, steps < 10_000 {
            session.input = centreInput(for: session)
            session.step(delta: step)
            if session.hud.lap != lastLap {
                #expect(session.hud.lap == lastLap + 1)
                transitions.append(session.hud.lap)
                lastLap = session.hud.lap
            }
            steps += 1
        }

        #expect(session.phase == .finished)
        #expect(transitions == [2, 3])
        #expect(session.hud.lap == 3)
        #expect(session.hud.playerProgress == 1)
        #expect(session.raceDistance >= track.length * Float(StarRules.laps))
        #expect(session.carState.speed == 0)

        // The finished phase is terminal: further frames neither move the car
        // nor re-emit a result.
        let frozenHud = session.hud
        let frozenDistance = session.raceDistance
        for _ in 0..<60 { session.step(delta: step) }
        #expect(session.phase == .finished)
        #expect(session.hud == frozenHud)
        #expect(session.raceDistance == frozenDistance)
    }

    @Test func pauseFreezesSimulation() {
        let session = RaceSession()
        let track = testTrack
        startRacing(session, track: track)
        drive(session, seconds: 2)

        let before = session.carState
        let beforeHud = session.hud
        #expect(before.speed > 0)

        session.pause()
        #expect(session.phase == .paused)

        for _ in 0..<120 { session.step(delta: step) }
        #expect(session.carState == before)
        #expect(session.hud == beforeHud)

        session.resume()
        #expect(session.phase == .racing)
        session.step(delta: step)
        #expect(session.carState.progress > before.progress)
    }

    @Test func balloonPickupAddsACharge() {
        let session = RaceSession()
        let track = testTrack
        startRacing(session, track: track)

        var steps = 0
        while session.collectedBalloons == 0, steps < 600 {
            session.input = centreInput(for: session)
            session.step(delta: step)
            steps += 1
        }

        #expect(session.collectedBalloons >= 1)
        #expect(session.carState.boostCharges == session.collectedBalloons)
        #expect(session.hud.balloons == session.collectedBalloons)
    }

    // MARK: - Bump application

    @Test func rivalBumpPushesTheCarAndTheGuardrailWins() {
        var car = CarPhysics()
        let track = testTrack
        _ = car.step(delta: step, input: .neutral, track: track)
        let normal = track.spline.sample(at: car.state.progress).normal
        let outward = SIMD2<Float>(normal.x, normal.z)

        let before = car.state.lateral
        car.nudge(outward * 1)
        #expect(car.state.lateral > before + 0.5)

        // A large shove cannot put the car centre outside the guardrail.
        car.nudge(outward * 20)
        #expect(abs(car.state.lateral) <= TrackTuning.maxLateral + 0.001)
        #expect(car.state.onRail)

        // A bump back toward the road clears the rail contact again.
        car.nudge(-outward)
        #expect(abs(car.state.lateral) < TrackTuning.maxLateral)
        #expect(!car.state.onRail)
    }

    @Test func sessionAppliesTheRivalBump() {
        let session = RaceSession()
        let track = testTrack
        startRacing(session, track: track)
        session.step(delta: step)

        let normal = track.spline.sample(at: session.carState.progress).normal
        let outward = SIMD2<Float>(normal.x, normal.z)
        let before = session.carState.lateral

        session.applyBump(RivalBump(rivalIndex: 1, push: outward))
        #expect(session.carState.lateral > before + 0.5)

        session.applyBump(
            RivalBump(rivalIndex: 1, push: outward * 20)
        )
        #expect(abs(session.carState.lateral) <= TrackTuning.maxLateral + 0.001)
        #expect(session.carState.onRail)
    }

    // MARK: - Results, stars and trophy

    @Test func starsNeverDecreaseAcrossResults() {
        let empty = save(bestStars: 0, trophySeen: false)
        let three = finishedSession(15).finish(
            save: empty,
            slot: 0,
            entitlement: .full
        )
        #expect(three.result.stars == 3)
        #expect(three.result.balloons == 15)
        #expect(three.result.recorded)
        #expect(three.save.profiles[0]?.bestStars == 3)

        let one = finishedSession(0).finish(
            save: three.save,
            slot: 0,
            entitlement: .full
        )
        #expect(one.result.stars == 1)
        #expect(one.result.balloons == 0)
        #expect(one.save.profiles[0]?.bestStars == 3)

        let two = finishedSession(8).finish(
            save: empty,
            slot: 0,
            entitlement: .full
        )
        #expect(two.result.stars == 2)
        #expect(two.save.profiles[0]?.bestStars == 2)
    }

    @Test func trophyOnlyWithFullUnlockAndThreeStars() {
        let free = finishedSession(15).finish(
            save: save(bestStars: 0),
            slot: 0,
            entitlement: .free
        )
        #expect(free.result.stars == 3)
        #expect(!free.result.trophy)
        #expect(free.save.profiles[0]?.bestStars == 3)
        #expect(free.save.profiles[0]?.trophySeen == false)

        let full = finishedSession(15).finish(
            save: save(bestStars: 0),
            slot: 0,
            entitlement: .full
        )
        #expect(full.result.stars == 3)
        #expect(full.result.trophy)
        #expect(full.save.profiles[0]?.trophySeen == true)

        // A repeat race at three stars does not show the trophy again.
        let again = finishedSession(15).finish(
            save: full.save,
            slot: 0,
            entitlement: .full
        )
        #expect(!again.result.trophy)
        #expect(again.save.profiles[0]?.trophySeen == true)
    }

    @Test func finishRecordsOnlyOnce() {
        let session = finishedSession(15)
        let original = save(bestStars: 0)

        let first = session.finish(save: original, slot: 0, entitlement: .full)
        #expect(first.result.recorded)
        #expect(first.result.trophy)
        #expect(first.save.profiles[0]?.bestStars == 3)

        let second = session.finish(save: original, slot: 0, entitlement: .full)
        #expect(second.result == first.result)
        #expect(second.save == first.save)
    }

    @Test func finishOnAnEmptySlotDoesNotRecord() {
        let session = finishedSession(15)

        let outcome = session.finish(
            save: .default,
            slot: 0,
            entitlement: .full
        )
        #expect(!outcome.result.recorded)
        #expect(!outcome.result.trophy)
        #expect(outcome.save == .default)

        // An out-of-range slot is equally a no-op.
        let invalid = session.finish(
            save: .default,
            slot: 9,
            entitlement: .full
        )
        #expect(!invalid.result.recorded)
        #expect(invalid.save == .default)
    }
}
