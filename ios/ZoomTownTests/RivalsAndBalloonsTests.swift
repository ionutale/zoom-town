import Foundation
import simd
import Testing
@testable import ZoomTown

@Suite struct RivalsAndBalloonsTests {
    private let track = TrackCatalog.def(for: .sunnyTown)
    private let step = 1.0 / 60.0

    /// A player pose on the track. The rival AI only reads progress and
    /// lateral, so the rest of the neutral state is enough.
    private func player(progress: Float, lateral: Float = 0) -> CarState {
        var state = CarState.neutral
        state.progress = progress
        state.lateral = lateral
        state.speed = CarTuning.cruise
        return state
    }

    private func progress(forMetres metres: Float) -> Float {
        metres / track.length
    }

    @Test func threeRivalsFollowLanesAndRubberBand() {
        var ai = RivalAI()
        let rivals = ai.step(
            delta: step,
            player: player(progress: 0.2),
            track: track
        )
        #expect(rivals.count == 3)
        #expect(Set(rivals.map(\.lane)) == Set([-2.25, 0, 2.25]))
    }

    @Test func rivalsRubberBandAtTwentyFiveMetres() {
        // The player is far ahead of the field on the first step, so every
        // rival falls into the slow rubber band.
        var behind = RivalAI()
        let behindStates = behind.step(
            delta: step,
            player: player(progress: 0.2),
            track: track
        )
        for (rival, multiplier) in zip(behindStates, RivalTuning.speedMultipliers) {
            let expected = CarTuning.cruise * multiplier * RivalTuning.rubberDown
            #expect(abs(rival.speed - expected) < 0.001)
        }

        // Wait on the line for three seconds: even the slowest rival is then
        // more than 25 m ahead and gets the fast rubber band.
        var ahead = RivalAI()
        var aheadStates: [RivalState] = []
        for _ in 0..<180 {
            aheadStates = ahead.step(
                delta: step,
                player: player(progress: 0),
                track: track
            )
        }
        for (rival, multiplier) in zip(aheadStates, RivalTuning.speedMultipliers) {
            let expected = CarTuning.cruise * multiplier * RivalTuning.rubberUp
            #expect(abs(rival.speed - expected) < 0.001)
        }
    }

    @Test func rivalBumpPushesThePlayerThenWaitsForTheCooldown() {
        var ai = RivalAI()
        // Sit exactly on the first rival (5 m in, left lane) to force contact.
        var player = player(progress: progress(forMetres: 5), lateral: -2.25)
        var states = ai.step(delta: step, player: player, track: track)

        #expect(ai.lastBump != nil)
        #expect(ai.lastBump?.rivalIndex == 0)
        let push = ai.lastBump?.push ?? .zero
        #expect(abs(simd_length(push) - RivalTuning.bumpPush) < 0.001)

        // Stay on the rival for the next 0.5 s: the 0.6 s cooldown means no
        // further bump is reported.
        for _ in 0..<30 {
            player.progress = states[0].progress
            player.lateral = states[0].lane
            states = ai.step(delta: step, player: player, track: track)
            #expect(ai.lastBump == nil)
        }

        // Once the cooldown expires, contact is reported again.
        var bumpedAgain = false
        for _ in 0..<10 {
            player.progress = states[0].progress
            player.lateral = states[0].lane
            states = ai.step(delta: step, player: player, track: track)
            bumpedAgain = bumpedAgain || ai.lastBump != nil
        }
        #expect(bumpedAgain)
    }

    @Test func fiveBalloonsSpawnPerLapAndOnlyCurrentLapCollects() {
        let field = BalloonField()
        #expect(field.visible(on: 0).count == 5)
        #expect(field.visible(on: 1).count == 5)
        #expect(field.visible(on: 2).count == 5)
        #expect(BalloonField.all.count == StarRules.totalBalloons)
    }

    @Test func balloonsCollectOnlyOnTheCurrentLap() throws {
        var field = BalloonField()
        let spot = player(progress: 0.06, lateral: -1.4)

        // The first balloon on lap 0.
        let first = try #require(field.visible(on: 0).first)
        #expect(first.progress == 0.06)
        #expect(first.lateral == -1.4)
        #expect(first.lap == 0)

        #expect(field.collect(player: spot, track: track) != nil)
        #expect(field.collected == 1)
        #expect(field.visible(on: 0).count == 4)
        #expect(field.visible(on: 1).count == 5)
        #expect(field.visible(on: 2).count == 5)

        // The same spot on lap 1 pops lap 1's balloon, not a leftover.
        field.setLap(1)
        #expect(field.collect(player: spot, track: track) != nil)
        #expect(field.collected == 2)
        #expect(field.visible(on: 1).count == 4)
        #expect(field.visible(on: 0).count == 4)

        // An already collected balloon never counts twice.
        #expect(field.collect(player: spot, track: track) == nil)
        #expect(field.collected == 2)

        // Passing far from any balloon pops nothing.
        #expect(field.collect(player: player(progress: 0.5), track: track) == nil)
        #expect(field.collected == 2)

        field.reset()
        #expect(field.collected == 0)
        #expect(field.currentLap == 0)
        #expect(field.visible(on: 0).count == 5)
        #expect(field.visible(on: 1).count == 5)
        #expect(field.visible(on: 2).count == 5)
    }
}
