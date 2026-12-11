import Testing
@testable import ZoomTown

/// The race screen wake lock: countdown and racing keep the screen awake,
/// pause/finish/background/exit restore the previous idle timer, and a nested
/// acquire cannot lose the value that existed before the race.
@Suite @MainActor struct RaceWakeLockTests {
    @Test func acquiringThenReleasingRestoresThePreviousValue() {
        let timer = SpyIdleTimer(initial: false)
        let lock = RaceWakeLock(timer: timer)

        lock.acquire()
        #expect(timer.isIdleTimerDisabled == true)
        #expect(lock.isHolding == true)

        lock.release()
        #expect(timer.isIdleTimerDisabled == false)
        #expect(lock.isHolding == false)
        #expect(timer.writes == [true, false])
    }

    @Test func aPreviousWakeLockStaysOnAfterTheRace() {
        let timer = SpyIdleTimer(initial: true)
        let lock = RaceWakeLock(timer: timer)

        lock.acquire()
        lock.release()

        #expect(timer.isIdleTimerDisabled == true)
        // The lock that existed before the race is written back unchanged.
        #expect(timer.writes == [true, true])
    }

    @Test func countdownAndRacingHoldTheLock() {
        let timer = SpyIdleTimer()
        let lock = RaceWakeLock(timer: timer)

        lock.update(phase: .countdown, sceneActive: true)
        #expect(timer.isIdleTimerDisabled == true)

        lock.update(phase: .racing, sceneActive: true)
        #expect(timer.isIdleTimerDisabled == true)

        // One acquire, one release at the end: repeated phase updates do not
        // rewrite the flag.
        lock.update(phase: .paused, sceneActive: true)
        #expect(timer.isIdleTimerDisabled == false)
        #expect(timer.writes == [true, false])
    }

    @Test func pausingFinishingBackgroundingAndExitingReleaseTheLock() {
        for phase in [RacePhase.paused, .finished, .attract] {
            let timer = SpyIdleTimer()
            let lock = RaceWakeLock(timer: timer)
            lock.update(phase: .racing, sceneActive: true)
            lock.update(phase: phase, sceneActive: true)
            #expect(timer.isIdleTimerDisabled == false, "\(phase) kept the wake lock")
        }

        let timer = SpyIdleTimer()
        let lock = RaceWakeLock(timer: timer)
        lock.update(phase: .racing, sceneActive: true)
        lock.update(phase: .racing, sceneActive: false)
        #expect(timer.isIdleTimerDisabled == false)

        lock.release()
        #expect(timer.writes == [true, false])
    }

    @Test func updatingWithoutHoldingTheLockWritesNothing() {
        let timer = SpyIdleTimer(initial: false)
        let lock = RaceWakeLock(timer: timer)

        lock.update(phase: .paused, sceneActive: true)

        #expect(timer.writes.isEmpty)
        #expect(lock.isHolding == false)
    }
}

@MainActor
private final class SpyIdleTimer: IdleTimer {
    private var value: Bool
    private(set) var writes: [Bool] = []

    init(initial: Bool = false) {
        value = initial
    }

    var isIdleTimerDisabled: Bool {
        get { value }
        set {
            value = newValue
            writes.append(newValue)
        }
    }
}
