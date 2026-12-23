#if DEBUG
import Foundation
import Observation

/// Debug-only scripted gameplay used to record the App Preview video.
///
/// Launch with `-ui-test-preview -demo-preview -demo-lang en` (or `it`). The
/// scenario holds the seeded garage, starts the race through
/// `AppModel.startRace()` (the GO button's own entry point), steers
/// `RaceControls` along the racing line toward each balloon, taps boost after
/// the first balloon, finishes with the deterministic 15-balloon finish, lets
/// the trophy arrive and dismisses it so the card ends on the three-star
/// results. Every event time and caption cue is written to
/// `preview-timeline.json` in the app's Documents directory for
/// `scripts/compose-previews.py`.
///
/// Nothing here is compiled into Release, and nothing runs without
/// `-ui-test-preview`.
@Observable
@MainActor
final class PreviewScenario {
    static let shared = PreviewScenario()

    /// True when the app was launched with `-ui-test-preview`.
    static let isActive = ProcessInfo.processInfo.arguments.contains("-ui-test-preview")

    /// Garage hold before the GO tap, in seconds.
    static let garageHold: TimeInterval = 2.0
    /// Time the trophy stays up before it is dismissed.
    static let trophyHold: TimeInterval = 2.4
    /// Time the results card stays up after the trophy is dismissed.
    static let resultsHold: TimeInterval = 2.6
    /// Delay between the first balloon and the boost tap.
    static let boostDelay: TimeInterval = 0.5
    /// Racing time before the deterministic three-star finish.
    static let raceSeconds: TimeInterval = 15.5
    /// Pure-pursuit lookahead distance, in metres.
    static let lookaheadMeters: Float = 6.0
    /// Smallest steering magnitude the scenario holds while racing. Keeping it
    /// above `CarTuning.steerInputThreshold` stops the idle autopilot from
    /// taking over on a straight.
    static let minimumSteer: Double = 0.06

    /// `RaceView` watches this and dismisses the trophy once the hold is done.
    private(set) var dismissTrophy = false

    @ObservationIgnored private var started = false
    @ObservationIgnored private var startDate: Date?
    @ObservationIgnored private var warmingUp = false
    @ObservationIgnored private var warmupTicks = 0
    @ObservationIgnored private var events: [(name: String, time: Double)] = []
    @ObservationIgnored private var lastCollected = 0
    @ObservationIgnored private var lastCountdown = -1
    @ObservationIgnored private var countdownStart: Date?
    @ObservationIgnored private var countdownSimulated: Double = 0
    @ObservationIgnored private var sawRacing = false
    @ObservationIgnored private var boostRequested = false
    @ObservationIgnored private var finishDate: Date?
    @ObservationIgnored private var trophyDismissed = false
    @ObservationIgnored private var ended = false
    @ObservationIgnored private var language: Lang = .en

    private init() {}

    // MARK: - Garage to race

    /// Runs the scenario: warms the race screen, holds the seeded garage,
    /// starts the race and records the timeline. Called from `RootView`'s
    /// task.
    func run(model: AppModel) async {
        guard Self.isActive, !started else { return }
        started = true
        language = model.settings.lang

        while model.route != .garage || model.activeProfile == nil {
            try? await Task.sleep(for: .milliseconds(20))
        }

        // Warm the race screen before the timeline starts. The first time the
        // simulator builds the RealityKit track scene, the view is unresponsive
        // for a couple of seconds; doing that here keeps the race transition
        // inside the recorded take quick. Nothing is recorded during warm-up.
        warmingUp = true
        warmupTicks = 0
        model.startRace()
        let warmupDeadline = Date().addingTimeInterval(15)
        while warmupTicks < 3, Date() < warmupDeadline {
            try? await Task.sleep(for: .milliseconds(50))
        }
        try? await Task.sleep(for: .milliseconds(600))
        warmingUp = false
        model.route = .garage

        // Let the garage paint again and settle before the timeline starts.
        try? await Task.sleep(for: .milliseconds(1200))

        let start = Date()
        startDate = start
        record("garage", at: 0)

        try? await Task.sleep(for: .milliseconds(Int(Self.garageHold * 1000)))
        record("tap_go", at: Date().timeIntervalSince(start))
        model.startRace()
    }

    // MARK: - Per-frame driving

    /// One frame of the scripted race. Called from `RaceSceneDriver.tick`
    /// before the session consumes the controls. `delta` is the clamped step
    /// the tick is about to apply to the session.
    func drive(
        controls: RaceControls,
        session: RaceSession,
        track: TrackDef,
        delta: Double
    ) {
        if warmingUp {
            warmupTicks += 1
            controls.steer = 0
            return
        }
        guard let start = startDate else { return }
        let now = Date()
        let time = now.timeIntervalSince(start)

        switch session.phase {
        case .countdown:
            controls.steer = 0
            // The countdown is simulation time and the tick clamps each step
            // to 50 ms. A loaded simulator can stall on the race scene's first
            // frames, stretching 3-2-1 past its three seconds. Catch the
            // countdown up to the wall clock so the preview's pace holds while
            // the physics step stays clamped. (The countdown branch of
            // `session.step` only decrements the timer.)
            if countdownStart == nil {
                countdownStart = now
                countdownSimulated = 0
            }
            let step = min(max(delta, 0), Double(CarTuning.maxStep))
            let elapsed = now.timeIntervalSince(countdownStart ?? now)
            let wanted = min(3, elapsed + step)
            let extra = wanted - (countdownSimulated + step)
            if extra > 0.001 {
                session.step(delta: min(extra, max(0, 3 - countdownSimulated)))
            }
            countdownSimulated = min(3, countdownSimulated + step + max(0, extra))

            // The digit changes during a step, so it is recorded at the start
            // of the next frame - the frame that renders it.
            if session.phase == .countdown, session.countdown != lastCountdown {
                lastCountdown = session.countdown
                record("count_\(session.countdown)", at: time)
            }

        case .racing:
            if !sawRacing {
                sawRacing = true
                record("racing", at: time)
            }
            if session.collectedBalloons > lastCollected {
                lastCollected = session.collectedBalloons
                record("pop_\(lastCollected)", at: time)
            }
            if session.carState.boostRemaining > 0, eventTime("boost") == nil {
                record("boost", at: time)
            }

            let goTime = eventTime("racing") ?? time
            if time - goTime >= Self.raceSeconds {
                session.finishForDemo(balloons: StarRules.totalBalloons)
                finishDate = now
                controls.steer = 0
                record("finish", at: time)
                return
            }

            controls.steer = Self.steering(session: session, track: track)
            if !boostRequested,
               let popTime = eventTime("pop_1"),
               time - popTime >= Self.boostDelay,
               session.hud.boostCharges > 0,
               session.carState.boostRemaining <= 0 {
                boostRequested = true
                controls.requestBoost()
            }

        case .finished:
            controls.steer = 0
            if finishDate == nil {
                finishDate = now
                record("finish", at: time)
            }
            let sinceFinish = now.timeIntervalSince(finishDate ?? now)
            if !trophyDismissed, sinceFinish >= Self.trophyHold {
                trophyDismissed = true
                dismissTrophy = true
                record("trophy_dismiss", at: time)
            }
            if !ended, sinceFinish >= Self.trophyHold + Self.resultsHold {
                ended = true
                record("end", at: time)
                writeTimeline(duration: time)
            }

        case .attract, .paused:
            break
        }
    }

    // MARK: - Steering

    /// Pure-pursuit steering toward the next balloon's lateral offset,
    /// returned as the `-1...1` value a held steer button produces.
    static func steering(session: RaceSession, track: TrackDef) -> Double {
        let state = session.carState
        let frame = track.spline.sample(at: state.progress)
        let position = frame.position + frame.normal * state.lateral

        let targetLateral = nextBalloonLateral(session: session, progress: state.progress)
        let ahead = track.spline.sample(
            at: state.progress + lookaheadMeters / track.length
        )
        let target = ahead.position + ahead.normal * targetLateral
        let desired = atan2(
            Double(target.x - position.x),
            Double(target.z - position.z)
        )
        let error = Double(shortestAngle(Float(state.heading) - Float(desired)))
        let speed = Double(max(state.speed, 0))
        let rate = Double(CarTuning.steeringRate(speed: state.speed))
        var steer = 2 * speed * sin(error) / (Double(lookaheadMeters) * rate)

        if abs(steer) < minimumSteer {
            steer = error >= 0 ? minimumSteer : -minimumSteer
        }
        return min(1, max(-1, steer))
    }

    /// Lateral offset of the next balloon still on the lap, or the centre line
    /// when the lap has none left.
    static func nextBalloonLateral(session: RaceSession, progress: Float) -> Float {
        var best: Float = .greatestFiniteMagnitude
        var lateral: Float = 0
        for balloon in session.visibleBalloons {
            let delta = TrackSpline.wrap(balloon.progress - progress)
            if delta < best {
                best = delta
                lateral = balloon.lateral
            }
        }
        return lateral
    }

    private static func shortestAngle(_ angle: Float) -> Float {
        Float(atan2(sin(Double(angle)), cos(Double(angle))))
    }

    // MARK: - Timeline

    private func record(_ name: String, at time: Double) {
        events.append((name: name, time: (time * 1000).rounded() / 1000))
    }

    private func eventTime(_ name: String) -> Double? {
        events.last { $0.name == name }?.time
    }

    private func makeCaptions(duration: Double) -> [[String: Any]] {
        let copy = CaptionCopy(language: language)
        var cues: [(text: String, start: Double, end: Double)] = []

        func add(_ text: String, from start: Double, to end: Double) {
            let clampedStart = max(0.1, start)
            let clampedEnd = min(duration - 0.2, end)
            guard clampedEnd - clampedStart >= 0.6 else { return }
            cues.append((text, clampedStart, clampedEnd))
        }

        if let tapGo = eventTime("tap_go"), let racing = eventTime("racing") {
            add(copy.opening, from: 0.15, to: tapGo - 0.25)
            add(copy.buttons, from: tapGo + 0.20, to: racing - 0.20)
        }
        if let racing = eventTime("racing"), let pop1 = eventTime("pop_1") {
            add(copy.balloons, from: racing + 0.25, to: pop1 + 0.10)
        }
        if let boost = eventTime("boost") {
            add(copy.boost, from: boost - 0.10, to: boost + 2.4)
            add(
                copy.circuits,
                from: boost + 3.0,
                to: (eventTime("pop_2") ?? boost + 5.0) + 1.3
            )
        }
        if let pop2 = eventTime("pop_2"), let finish = eventTime("finish") {
            add(copy.gentle, from: pop2 + 1.7, to: finish - 0.35)
        }
        if let finish = eventTime("finish"), let dismiss = eventTime("trophy_dismiss") {
            add(copy.trophy, from: finish + 0.35, to: dismiss - 0.15)
        }
        if let dismiss = eventTime("trophy_dismiss") {
            add(copy.footer, from: dismiss + 0.25, to: duration - 0.30)
        }

        return cues.map {
            ["text": $0.text, "start": $0.start, "end": $0.end]
        }
    }

    private func writeTimeline(duration: Double) {
        let missing = ["tap_go", "racing", "pop_1", "boost", "finish"].filter {
            eventTime($0) == nil
        }
        let payload: [String: Any] = [
            "scenario_start": (startDate ?? Date()).timeIntervalSince1970,
            "duration": duration,
            "events": events.map { ["name": $0.name, "time": $0.time] },
            "captions": makeCaptions(duration: duration),
            "error": missing.isEmpty
                ? ""
                : "missing events: \(missing.joined(separator: ", "))",
        ]

        do {
            let data = try JSONSerialization.data(
                withJSONObject: payload,
                options: [.prettyPrinted, .sortedKeys]
            )
            let documents = FileManager.default.urls(
                for: .documentDirectory,
                in: .userDomainMask
            )[0]
            try FileManager.default.createDirectory(
                at: documents,
                withIntermediateDirectories: true
            )
            try data.write(
                to: documents.appendingPathComponent("preview-timeline.json"),
                options: .atomic
            )
        } catch {
            NSLog("ZoomTown preview timeline write failed: \(error.localizedDescription)")
        }
    }
}

/// The caption copy for the App Preview, per app language.
private struct CaptionCopy {
    let opening: String
    let buttons: String
    let balloons: String
    let boost: String
    let circuits: String
    let gentle: String
    let trophy: String
    let footer: String

    init(language: Lang) {
        switch language {
        case .en:
            opening = "TOY-TOWN KART RACING"
            buttons = "BIG BUTTONS. NO READING."
            balloons = "COLLECT THE BALLOONS"
            boost = "TAP THE BOLT TO BOOST"
            circuits = "SIX CIRCUITS. FIVE CARS."
            gentle = "NO TIMERS. NO LOSING."
            trophy = "THREE STARS EARN A TROPHY"
            footer = "NO ADS. NO ACCOUNTS."
        case .it:
            opening = "KART NELLA CITTÀ GIOCATTOLO"
            buttons = "PULSANTI GRANDI. SENZA LEGGERE."
            balloons = "RACCOGLI I PALLONCINI"
            boost = "TOCCA IL FULMINE: TURBO"
            circuits = "SEI CIRCUITI. CINQUE AUTO."
            gentle = "NESSUN TIMER. NESSUNO PERDE."
            trophy = "TRE STELLE, UN TROFEO"
            footer = "NIENTE PUBBLICITÀ. NIENTE ACCOUNT."
        }
    }
}
#endif
