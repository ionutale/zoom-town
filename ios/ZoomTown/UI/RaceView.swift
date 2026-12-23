import Foundation
import Observation
import RealityKit
import SwiftUI

/// The live race screen: one `RealityView` for the 3D world and SwiftUI for the
/// HUD and controls. `SceneEvents.Update` is the only clock; it sets the
/// session input, steps the race and then moves the car, rivals, balloons and
/// chase camera from the fresh `RaceSession` state.
@MainActor
struct RaceView: View {
    let session: RaceSession
    let flow: RaceFlow?
    let audio: AudioEngine?

    @State private var controls = RaceControls()
    @State private var driver = RaceSceneDriver()
    @State private var wakeLock = RaceWakeLock()
    @State private var result: RaceResult?
    @State private var showTrophy = false
    @State private var showTutorial = false
    @State private var finishAudioPlayed = false
    @Environment(\.scenePhase) private var scenePhase

    init(
        session: RaceSession,
        flow: RaceFlow? = nil,
        audio: AudioEngine? = nil
    ) {
        self.session = session
        self.flow = flow
        self.audio = audio ?? flow?.audio
    }

    private var track: TrackDef {
        session.track ?? TrackCatalog.def(for: .sunnyTown)
    }

    #if DEBUG
    /// Locale-independent probe for the UI tests: steering and lateral offset.
    private var probeValue: String {
        String(
            format: "steer=%.4f lateral=%.4f",
            locale: Locale(identifier: "en_US_POSIX"),
            controls.steer,
            Double(session.carState.lateral)
        )
    }
    #endif

    private var advanced: Bool { flow?.advancedDriving ?? false }
    private var calm: Bool { flow?.reducedMotion ?? false }
    private var sound: Bool { flow?.sound ?? true }
    private var lang: Lang { flow?.lang ?? .it }

    var body: some View {
        let hud = session.hud
        let phase = session.phase

        ZStack {
            RealityView { content in
                // `content` is an `inout` parameter, so copy the value before
                // the escaping subscription factory captures it.
                let sceneContent = content
                let root = driver.attach(
                    session: session,
                    track: track,
                    controls: controls,
                    calm: calm,
                    advancedDriving: advanced
                )
                sceneContent.add(root)

                #if DEBUG
                print("[Race] \(RenderStats.measure(root).summary)")
                #endif

                driver.startSubscribing { tick in
                    let subscription = sceneContent.subscribe(
                        to: SceneEvents.Update.self
                    ) { event in
                        MainActor.assumeIsolated {
                            tick(event.deltaTime)
                        }
                    }
                    return { subscription.cancel() }
                }
            }
            .ignoresSafeArea()

            if advanced {
                AdvancedDragSurface(
                    controls: controls,
                    enabled: phase == .racing,
                    lang: lang
                )
            }

            RaceHUD(
                hud: hud,
                carID: session.carID,
                phase: phase,
                countdown: session.countdown,
                boosting: driver.boosting,
                lang: lang,
                calm: calm,
                onPause: {
                    Haptics.light()
                    controls.releaseSteering()
                    session.pause()
                }
            )

            ControlPad(
                controls: controls,
                charges: hud.boostCharges,
                steerEnabled: phase == .racing || phase == .countdown,
                boostEnabled: phase == .racing,
                advanced: advanced,
                lang: lang
            )

            #if DEBUG
            Color.clear
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityIdentifier("hud.debugProbe")
                .accessibilityValue(probeValue)
            #endif

            if phase == .paused {
                if showTutorial {
                    TutorialView(
                        advanced: advanced,
                        calm: calm,
                        audio: audio,
                        lang: lang,
                        onDone: {
                            showTutorial = false
                            flow?.markTutorialSeen()
                        }
                    )
                } else {
                    PauseMenu(
                        sound: sound,
                        lang: lang,
                        onResume: {
                            controls.releaseSteering()
                            session.resume()
                        },
                        onRestart: restart,
                        onTutorial: {
                            controls.releaseSteering()
                            showTutorial = true
                        },
                        onSound: {
                            if let flow {
                                flow.setSound(!flow.sound)
                            }
                        },
                        onHome: goHome
                    )
                }
            }

            if phase == .finished, let result {
                ResultsView(
                    result: result,
                    lang: lang,
                    onAgain: restart,
                    onHome: goHome
                )

                if showTrophy {
                    TrophyView(
                        lang: lang,
                        calm: calm,
                        onClose: {
                            showTrophy = false
                        }
                    )
                }
            }
        }
        .background(Tokens.sky)
        .onAppear {
            // A disappear/reappear pair cancels the update subscription;
            // resume it before the first frame of the new appearance.
            driver.resume()
            wakeLock.update(
                phase: session.phase,
                sceneActive: scenePhase == .active
            )
            if session.phase == .finished {
                finalizeRace()
            }
            startAudioForCurrentPhase()
        }
        .onChange(of: session.phase) { oldPhase, newPhase in
            wakeLock.update(
                phase: newPhase,
                sceneActive: scenePhase == .active
            )
            handlePhaseChange(from: oldPhase, to: newPhase)
        }
        .onChange(of: session.countdown) { old, new in
            handleCountdownChange(from: old, to: new)
        }
        .onChange(of: session.hud.balloons) { old, new in
            guard new > old else { return }
            audio?.play(.pop)
            Haptics.medium()
        }
        .onChange(of: session.railContactCount) { old, new in
            guard new > old else { return }
            audio?.play(.rail)
            Haptics.soft()
        }
        .onChange(of: session.bumpCount) { old, new in
            guard new > old else { return }
            audio?.play(.bump)
            Haptics.soft()
        }
        .onChange(of: driver.boosting) { _, boosting in
            if boosting {
                audio?.play(.boost)
                Haptics.medium()
            }
        }
        .onChange(of: session.hud.speedKPH) { _, speed in
            guard session.phase == .racing else { return }
            audio?.updateEngine(
                speedRatio: Float(speed) / (CarTuning.cruise * 3.6),
                boosting: driver.boosting
            )
        }
        .onChange(of: sound) { _, newSound in
            audio?.setMuted(!newSound)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                controls.releaseSteering()
                session.pause()
            }
            wakeLock.update(phase: session.phase, sceneActive: newPhase == .active)
        }
        #if DEBUG
        // App Preview recording: drops the trophy after its hold so the
        // scripted video ends on the three-star results card.
        .onChange(of: PreviewScenario.shared.dismissTrophy) { _, dismiss in
            if dismiss {
                showTrophy = false
            }
        }
        #endif
        .onDisappear {
            wakeLock.release()
            driver.stop()
            audio?.stopMusic()
            audio?.stopEngine()
            audio?.stopVoice()
        }
    }

    // MARK: - Audio wiring

    private func startAudioForCurrentPhase() {
        switch session.phase {
        case .countdown:
            startRaceAudio()
        case .racing:
            audio?.startMusic()
            audio?.startEngine()
        default:
            break
        }
    }

    private func handlePhaseChange(from oldPhase: RacePhase, to newPhase: RacePhase) {
        switch newPhase {
        case .countdown:
            result = nil
            showTrophy = false
            showTutorial = false
            finishAudioPlayed = false
            startRaceAudio()
        case .racing:
            if oldPhase == .paused {
                audio?.startMusic()
                audio?.startEngine()
            } else {
                // The countdown's last tick becomes GO.
                audio?.countdown(final: true)
                audio?.play(.voice(voiceID: "go", lang: lang))
            }
        case .paused:
            audio?.stopMusic()
            audio?.stopEngine()
            audio?.stopVoice()
        case .finished:
            audio?.stopEngine()
            finalizeRace()
        case .attract:
            break
        }
    }

    private func startRaceAudio() {
        guard let audio else { return }
        audio.startMusic()
        audio.startEngine()
        audio.countdown(final: false)
        audio.play(.voice(voiceID: "count_3", lang: lang))
    }

    private func handleCountdownChange(from old: Int, to new: Int) {
        guard session.phase == .countdown, new < old, new >= 1 else { return }
        audio?.countdown(final: false)
        audio?.play(.voice(voiceID: "count_\(new)", lang: lang))
    }

    // MARK: - Finish and exits

    private func finalizeRace() {
        guard result == nil, session.phase == .finished else { return }

        if let flow, let recorded = flow.finish() {
            result = recorded
            showTrophy = recorded.trophy
            playFinishAudio(recorded)
            return
        }

        // The DEBUG demo has no profile; still show the finish card instead of
        // freezing on the road with no way forward.
        let demo = RaceResult(
            stars: StarRules.stars(forBalloons: session.collectedBalloons),
            balloons: session.collectedBalloons,
            trophy: false,
            recorded: false
        )
        result = demo
        playFinishAudio(demo)
    }

    /// The web plays one chime, then the trophy, new-car or star callout. The
    /// iOS save has no new-car award yet, so the reachable lines are trophy,
    /// three stars and great.
    private func playFinishAudio(_ result: RaceResult) {
        guard !finishAudioPlayed else { return }
        finishAudioPlayed = true

        audio?.play(.star)
        if result.trophy {
            audio?.play(.trophy)
            audio?.play(.voice(voiceID: "trophy", lang: lang))
        } else if result.stars == 3 {
            audio?.play(.voice(voiceID: "three_stars", lang: lang))
        } else {
            audio?.play(.voice(voiceID: "great", lang: lang))
        }
    }

    private func restart() {
        controls.releaseSteering()
        result = nil
        showTrophy = false
        showTutorial = false
        if let flow {
            flow.restart()
        } else {
            session.start(track: track, car: session.carID)
        }
    }

    private func goHome() {
        controls.releaseSteering()
        if let flow {
            flow.home()
        }
    }
}

/// The Advanced driving surface: a full-screen drag area under the HUD. The UI
/// passes `dx / 64`; `CarPhysics` owns the 6 px dead zone and the clamp.
private struct AdvancedDragSurface: View {
    let controls: RaceControls
    let enabled: Bool
    var lang: Lang = .it

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard enabled else { return }
                        controls.advancedDrag = min(
                            1,
                            max(-1, Double(value.translation.width / 64))
                        )
                    }
                    .onEnded { _ in
                        controls.advancedDrag = 0
                    }
            )
            .allowsHitTesting(enabled)
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("hud.advancedDrag")
            .accessibilityLabel(L10n.key(.hudAdvancedDrag, lang: lang))
            .accessibilityHint(L10n.key(.a11yDragToSteer, lang: lang))
    }
}

// MARK: - Scene driver

/// Owns the scene entities and the per-frame wiring between `RaceSession` and
/// RealityKit. The update subscription and the view both hold it; `stop()`
/// cancels the subscription when the race screen goes away.
@MainActor
@Observable
final class RaceSceneDriver {
    /// Whether a boost is currently active, mirrored for the HUD without
    /// re-reading the physics on every SwiftUI body pass.
    private(set) var boosting = false

    @ObservationIgnored private var session: RaceSession?
    @ObservationIgnored private var track: TrackDef?
    @ObservationIgnored private var controls: RaceControls?
    @ObservationIgnored private var root: Entity?
    @ObservationIgnored private var carEntity: Entity?
    @ObservationIgnored private var cameraEntity: PerspectiveCamera?
    @ObservationIgnored private var rivalEntities: [Entity] = []
    @ObservationIgnored private var balloonEntities: [Entity] = []
    @ObservationIgnored private var effects: EffectsScene?
    @ObservationIgnored private var previousVisible: [Balloon] = []
    @ObservationIgnored private var lastCollected = 0
    @ObservationIgnored private var elapsed: Float = 0
    @ObservationIgnored private var confettiFired = false
    @ObservationIgnored private var rig: CameraRig?
    @ObservationIgnored private var cancelSubscription: (() -> Void)?
    @ObservationIgnored private var subscriptionFactory:
        ((@escaping (Double) -> Void) -> () -> Void)?
    @ObservationIgnored private var calm = false
    @ObservationIgnored private var advancedDriving = false

    @ObservationIgnored private var cameraYaw: Float = 0
    @ObservationIgnored private var cameraFOV: Float = CameraRig.baseFOV

    /// Builds the scene once and returns it to the `RealityView`.
    func attach(
        session: RaceSession,
        track: TrackDef,
        controls: RaceControls,
        calm: Bool = false,
        advancedDriving: Bool = false
    ) -> Entity {
        if let root {
            return root
        }

        if session.phase == .attract {
            session.start(track: track, car: session.carID)
        }

        let scene = makeRaceScene(track: track, car: session.carID)
        let effects = EffectsScene(reducedMotion: calm)
        scene.addChild(effects.root)
        self.session = session
        self.track = track
        self.controls = controls
        self.root = scene
        self.effects = effects
        self.previousVisible = []
        self.lastCollected = session.collectedBalloons
        self.elapsed = 0
        self.confettiFired = false
        self.rig = CameraRig(track: track)
        self.calm = calm
        self.advancedDriving = advancedDriving
        self.carEntity = scene.findEntity(named: "Car")
        self.cameraEntity = scene.findEntity(named: "RaceCamera") as? PerspectiveCamera
        self.rivalEntities = (0..<RivalTuning.lanes.count).compactMap {
            scene.findEntity(named: "Rival\($0)")
        }
        self.balloonEntities = (0..<StarRules.totalBalloons).compactMap {
            scene.findEntity(named: "Balloon\($0)")
        }
        self.cameraYaw = session.carState.heading

        updateScene(delta: 0)
        return scene
    }

    /// Whether an update subscription is currently installed. Exposed for the
    /// disappear/reappear regression test; the renderer only reads it in DEBUG.
    var isSubscribed: Bool { cancelSubscription != nil }

    /// Installs the per-frame subscription. The factory receives the delta
    /// handler and is retained so a view that disappears and reappears can
    /// subscribe again after `stop()`. The handler holds the driver weakly, so
    /// the stored factory cannot create a retain cycle.
    func startSubscribing(
        _ factory: @escaping (@escaping (Double) -> Void) -> () -> Void
    ) {
        subscriptionFactory = factory
        resume()
    }

    /// Re-subscribes after a previous `stop()` when the view appears again.
    /// Calling it while subscribed is a no-op.
    func resume() {
        guard cancelSubscription == nil, let subscriptionFactory else { return }
        cancelSubscription = subscriptionFactory { [weak self] delta in
            self?.tick(delta: delta)
        }
    }

    /// Cancels the frame loop. The factory stays so `resume()` can restore it.
    func stop() {
        cancelSubscription?()
        cancelSubscription = nil
    }

    /// One frame: apply the child's controls, advance the race, then render the
    /// new state. Delta is clamped to the physics limit so a backgrounded app
    /// cannot teleport the car.
    func tick(delta: Double) {
        guard let session, let controls else { return }
        let dt = Float(min(max(delta, 0), CarTuning.maxStep))
        #if DEBUG
        if PreviewScenario.isActive, let track {
            PreviewScenario.shared.drive(
                controls: controls,
                session: session,
                track: track,
                delta: Double(dt)
            )
        }
        #endif
        let boost = controls.consumeBoost()

        if advancedDriving {
            session.input = CarInput(
                steer: 0,
                boost: boost,
                advancedDrag: controls.advancedDrag
            )
        } else {
            session.input = CarInput(steer: controls.steer, boost: boost)
        }

        session.step(delta: Double(dt))
        updateScene(delta: dt)
    }

    // MARK: - Rendering

    private func updateScene(delta: Float) {
        guard let session, let track else { return }
        let state = session.carState
        elapsed += delta

        if let carEntity {
            let frame = track.spline.sample(at: state.progress)
            carEntity.position = frame.position + frame.normal * state.lateral
            carEntity.orientation = simd_quatf(
                angle: state.heading,
                axis: [0, 1, 0]
            )
        }

        for (index, rival) in session.rivals.enumerated()
        where index < rivalEntities.count {
            let frame = track.spline.sample(at: rival.progress)
            let entity = rivalEntities[index]
            entity.position = frame.position + frame.normal * rival.lane
            entity.orientation = simd_quatf(
                angle: Float(atan2(frame.tangent.x, frame.tangent.z)),
                axis: [0, 1, 0]
            )
        }

        let visible = session.visibleBalloons
        for (index, balloon) in BalloonField.all.enumerated()
        where index < balloonEntities.count {
            let entity = balloonEntities[index]
            let isVisible = visible.contains(balloon)
            entity.isEnabled = isVisible
            guard isVisible else { continue }

            let frame = track.spline.sample(at: balloon.progress)
            let slot = index % BalloonField.perLap
            let lap = index / BalloonField.perLap
            let phase = Float(slot) * 0.7 + Float(lap) * 0.35
            let bob = sin(elapsed * 2.4 + phase) * 0.14
            entity.position = frame.position
                + frame.normal * balloon.lateral
                + SIMD3<Float>(0, 1.35 + bob, 0)
            entity.orientation = simd_quatf(
                angle: sin(elapsed * 0.9 + phase) * 0.25,
                axis: [0, 1, 0]
            )
        }

        if session.collectedBalloons > lastCollected {
            for balloon in previousVisible where !visible.contains(balloon) {
                guard let index = BalloonField.all.firstIndex(of: balloon) else {
                    continue
                }
                let frame = track.spline.sample(at: balloon.progress)
                let position = frame.position
                    + frame.normal * balloon.lateral
                    + SIMD3<Float>(0, 1.35, 0)
                effects?.pop(
                    position: position,
                    color: BalloonScene.colors[index % BalloonScene.colors.count]
                )
            }
        }
        lastCollected = session.collectedBalloons
        previousVisible = visible

        if session.phase == .finished, !confettiFired {
            let frame = track.spline.sample(at: state.progress)
            effects?.confettiBurst(
                position: frame.position + frame.normal * state.lateral
            )
            confettiFired = true
        }
        effects?.update(delta: delta)

        let activeBoost = state.boostRemaining > 0
        if boosting != activeBoost {
            boosting = activeBoost
        }

        updateCamera(car: state, delta: delta)
    }

    private func updateCamera(car: CarState, delta: Float) {
        guard let cameraEntity, let rig else { return }

        // The chase yaw eases with a 0.05 s time constant.
        cameraYaw += CameraRig.shortestAngle(car.heading - cameraYaw)
            * CameraRig.yawEaseAlpha(delta: delta)

        var eased = car
        eased.heading = cameraYaw
        let pose = rig.transform(
            car: eased,
            speed: car.speed,
            boost: car.boostRemaining > 0,
            calm: calm
        )

        // The web eases FOV at 4/s; a first frame applies it immediately.
        let fovAlpha: Float = delta > 0 ? min(1, delta * 4) : 1
        cameraFOV += (pose.fov - cameraFOV) * fovAlpha

        cameraEntity.position = pose.position
        cameraEntity.look(at: pose.target, from: pose.position, relativeTo: nil)
        if var lens = cameraEntity.components[PerspectiveCameraComponent.self] {
            lens.fieldOfViewInDegrees = cameraFOV
            lens.fieldOfViewOrientation = .vertical
            cameraEntity.components[PerspectiveCameraComponent.self] = lens
        }
    }
}
