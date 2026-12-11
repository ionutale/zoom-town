import UIKit

/// The process-wide screen wake lock seam. Production drives UIKit; tests
/// record the writes so the race lifetime can be proven without a device.
@MainActor
protocol IdleTimer: AnyObject {
    var isIdleTimerDisabled: Bool { get set }
}

/// The UIKit implementation. `isIdleTimerDisabled` is a single application
/// flag, so the lock is shared by the whole app, not the scene.
@MainActor
final class SystemIdleTimer: IdleTimer {
    var isIdleTimerDisabled: Bool {
        get { UIApplication.shared.isIdleTimerDisabled }
        set { UIApplication.shared.isIdleTimerDisabled = newValue }
    }
}

/// Holds the screen awake only while a race is running and restores whatever
/// the app had before the race.
///
/// The previous value is captured once, on the first acquire, so repeated
/// phase updates cannot overwrite it with `true`. Pausing, finishing,
/// backgrounding and leaving the race screen all release the lock. A race that
/// never acquired it leaves the idle timer untouched.
@MainActor
final class RaceWakeLock {
    private let timer: any IdleTimer
    private var previous: Bool?

    init(timer: any IdleTimer = SystemIdleTimer()) {
        self.timer = timer
    }

    /// Whether this race currently owns the wake lock.
    var isHolding: Bool { previous != nil }

    /// The spec's race lifetime: countdown and racing keep the screen on;
    /// everything else, or a non-active scene, restores the idle timer.
    func update(phase: RacePhase, sceneActive: Bool) {
        if sceneActive, phase == .countdown || phase == .racing {
            acquire()
        } else {
            release()
        }
    }

    func acquire() {
        guard previous == nil else { return }
        previous = timer.isIdleTimerDisabled
        timer.isIdleTimerDisabled = true
    }

    func release() {
        guard let previous else { return }
        timer.isIdleTimerDisabled = previous
        self.previous = nil
    }
}
