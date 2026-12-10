import AVFoundation
import Foundation

/// The loops the engine can keep running across frames.
enum AudioLoop: Hashable, Sendable {
    case music
    case engine
}

/// The smallest audio graph the game needs. The engine talks to this protocol;
/// production uses `AVAudioPlayback` and tests use a recorder, so no test ever
/// needs a speaker or a running `AVAudioEngine`.
@MainActor
protocol AudioPlayback: AnyObject {
    func prepare(urls: [URL]) async
    func playOneShot(url: URL, volume: Float, rate: Float)
    func startLoop(_ channel: AudioLoop, url: URL, volume: Float, rate: Float)
    func updateLoop(_ channel: AudioLoop, volume: Float, rate: Float)
    func stopLoop(_ channel: AudioLoop)
    func playVoice(
        url: URL,
        volume: Float,
        completion: @escaping @MainActor @Sendable () -> Void
    )
    func updateVoice(volume: Float)
    func stopVoice()
    func setMasterVolume(_ volume: Float)
}

/// The game's audio facade: event routing, mute, the two volume bars, voice
/// ducking and the speed-following engine loop.
///
/// All state lives here so it survives screen changes; the player nodes are
/// owned by `AudioPlayback`. Nothing starts before `preload()` and the first
/// user gesture, and the app stays fully playable when every call is a no-op.
@MainActor
final class AudioEngine {
    private let playback: any AudioPlayback
    private let urlResolver: (AudioEvent, Lang) -> URL?

    private var ducker = MusicDucker()
    private(set) var isMuted = false
    private(set) var musicVolume: Float = 1
    private(set) var effectsVolume: Float = 1
    private(set) var isReady = false

    private var preloadStarted = false
    private var wantsMusic = false
    private var wantsEngine = false
    private var voiceActive = false
    private var engineLevel = AudioLevels.engineBaseLevel

    init(
        playback: any AudioPlayback = AVAudioPlayback(),
        urlResolver: @escaping (AudioEvent, Lang) -> URL? = { event, lang in
            SampleBank.url(for: event, lang: lang)
        }
    ) {
        self.playback = playback
        self.urlResolver = urlResolver
    }

    // MARK: - Loading

    /// Loads every committed sample. Called from the root view's first-frame
    /// task; repeated calls are free. A missing file only loses that sound.
    func preload() async {
        guard !preloadStarted else { return }
        preloadStarted = true
        let urls = SampleBank.allURLs()
        await playback.prepare(urls: urls)
        isReady = !urls.isEmpty

        // A child can tap GO before the 2.2 MB decode finishes. The loop
        // requests were recorded while preparing, so start them now.
        if wantsMusic { startMusic() }
        if wantsEngine { startEngine() }
    }

    /// Applies the persisted device settings without making a sound.
    func apply(settings: Settings) {
        setMuted(!settings.sound)
        setMusicVolume(Float(settings.musicVolume))
        setEffectsVolume(Float(settings.effectsVolume))
    }

    // MARK: - Event routing

    func play(_ event: AudioEvent) {
        switch event {
        case .musicLoop:
            startMusic()
        case .engineLoop:
            startEngine()
        case let .voice(voiceID, lang):
            playVoice(voiceID, lang: lang)
        default:
            playOneShot(event)
        }
    }

    /// The 3-2-1 beat and the brighter, shorter GO.
    func countdown(final: Bool) {
        play(final ? .countdown : .beep)
    }

    private func playOneShot(_ event: AudioEvent) {
        guard let url = urlResolver(event, .it) else { return }
        let gain = AudioLevels.oneShotGain(for: event)
        let volume = isMuted ? 0 : AudioLevels.effectsGain * effectsVolume * gain
        playback.playOneShot(
            url: url,
            volume: volume,
            rate: AudioLevels.oneShotRate(for: event)
        )
    }

    func playVoice(_ voiceID: String, lang: Lang) {
        let event = AudioEvent.voice(voiceID: voiceID, lang: lang)
        guard let url = urlResolver(event, lang) else { return }

        voiceActive = true
        ducker.duckForVoice(true)
        updateMusicLoopVolume()
        playback.playVoice(
            url: url,
            volume: isMuted ? 0 : AudioLevels.voiceGain * effectsVolume
        ) { [weak self] in
            guard let self else { return }
            self.voiceActive = false
            self.ducker.duckForVoice(false)
            self.updateMusicLoopVolume()
        }
    }

    func stopVoice() {
        playback.stopVoice()
        voiceActive = false
        ducker.duckForVoice(false)
        updateMusicLoopVolume()
    }

    // MARK: - Music

    func startMusic() {
        wantsMusic = true
        guard !isMuted else { return }
        guard let url = urlResolver(.musicLoop, .it) else { return }
        playback.startLoop(
            .music,
            url: url,
            volume: ducker.targetVolume(musicVolume: musicVolume),
            rate: 1
        )
    }

    func stopMusic() {
        wantsMusic = false
        playback.stopLoop(.music)
    }

    // MARK: - Engine loop

    func startEngine() {
        wantsEngine = true
        guard !isMuted else { return }
        guard let url = urlResolver(.engineLoop, .it) else { return }
        engineLevel = AudioLevels.engineBaseLevel
        playback.startLoop(
            .engine,
            url: url,
            volume: isMuted ? 0 : engineLevel * effectsVolume,
            rate: AudioLevels.engineStartRate
        )
    }

    func stopEngine() {
        wantsEngine = false
        playback.stopLoop(.engine)
    }

    /// Speed ratio is `speed / cruise`, clamped to 0...1. Voice volume and rate
    /// follow the web engine so the car always sounds like it is moving.
    func updateEngine(speedRatio: Float, boosting: Bool) {
        let ratio = AudioLevels.clamp01(speedRatio)
        engineLevel = AudioLevels.engineBaseLevel
            + ratio * AudioLevels.engineSpeedLevel
            + (boosting ? AudioLevels.engineBoostLevel : 0)

        guard wantsEngine, !isMuted else { return }
        playback.updateLoop(
            .engine,
            volume: engineLevel * effectsVolume,
            rate: AudioLevels.engineBaseRate
                + ratio * AudioLevels.engineSpeedRate
                + (boosting ? AudioLevels.engineBoostRate : 0)
        )
    }

    // MARK: - Mute and levels

    /// The master mute. Muted music and engine loops stop; unmuting restarts
    /// them only when the current screen still wants them.
    func setMuted(_ muted: Bool) {
        let changed = muted != isMuted
        isMuted = muted
        playback.setMasterVolume(muted ? 0 : 1)

        guard changed else { return }

        if muted {
            playback.stopVoice()
            voiceActive = false
            ducker.duckForVoice(false)
            playback.stopLoop(.music)
            playback.stopLoop(.engine)
            return
        }

        if wantsMusic { startMusic() }
        if wantsEngine { startEngine() }
        if voiceActive {
            playback.updateVoice(volume: AudioLevels.voiceGain * effectsVolume)
        }
    }

    func setMusicVolume(_ value: Float) {
        musicVolume = AudioLevels.clamp01(value)
        updateMusicLoopVolume()
    }

    func setEffectsVolume(_ value: Float) {
        effectsVolume = AudioLevels.clamp01(value)
        if wantsEngine, !isMuted {
            playback.updateLoop(
                .engine,
                volume: engineLevel * effectsVolume,
                rate: AudioLevels.engineBaseRate
            )
        }
        if voiceActive {
            playback.updateVoice(
                volume: isMuted ? 0 : AudioLevels.voiceGain * effectsVolume
            )
        }
    }

    /// Ducks or restores the music immediately. Voice playback calls this
    /// automatically; it stays public so a screen can pre-duck a longer line.
    func duckForVoice(_ ducked: Bool) {
        ducker.duckForVoice(ducked)
        updateMusicLoopVolume()
    }

    private func updateMusicLoopVolume() {
        guard wantsMusic, !isMuted else { return }
        playback.updateLoop(
            .music,
            volume: ducker.targetVolume(musicVolume: musicVolume),
            rate: 1
        )
    }
}

// MARK: - Production playback

/// AVAudioEngine + AVAudioPlayerNode implementation.
///
/// The session is `.ambient` with `.mixWithOthers`, so the hardware silent
/// switch is respected and other audio keeps playing. Each committed file is
/// decoded once during `prepare`; loops are scheduled with `.loops` and
/// one-shots rotate through two nodes so quick balloon pops can overlap.
@MainActor
final class AVAudioPlayback: AudioPlayback {
    private let engine = AVAudioEngine()
    private let musicPlayer = AVAudioPlayerNode()
    private let enginePlayer = AVAudioPlayerNode()
    private var buffers: [URL: AVAudioPCMBuffer] = [:]
    private var oneShotPlayers: [URL: [AVAudioPlayerNode]] = [:]
    private var oneShotCursor: [URL: Int] = [:]
    private var voicePlayers: [URL: AVAudioPlayerNode] = [:]
    private var activeVoiceURL: URL?
    private var loopURLs: [AudioLoop: URL] = [:]
    private var attached: Set<ObjectIdentifier> = []
    private var connected: Set<ObjectIdentifier> = []
    private var prepared = false
    private var interruptionObserver: NSObjectProtocol?
    private var wasRunning = false

    func prepare(urls: [URL]) async {
        guard !prepared else { return }
        prepared = true

        // Let the first frame paint before touching the audio graph.
        await Task.yield()
        configureSession()
        installInterruptionObserver()

        for url in urls {
            guard let buffer = loadBuffer(url) else { continue }
            buffers[url] = buffer

            if url.path.contains("/music/") {
                attachAndConnect(musicPlayer, format: buffer.format)
            } else if url.lastPathComponent == "engine.m4a" {
                attachAndConnect(enginePlayer, format: buffer.format)
            } else if url.path.contains("/voice/") {
                let player = AVAudioPlayerNode()
                attachAndConnect(player, format: buffer.format)
                voicePlayers[url] = player
            } else {
                let players = (0..<2).map { _ -> AVAudioPlayerNode in
                    let player = AVAudioPlayerNode()
                    attachAndConnect(player, format: buffer.format)
                    return player
                }
                oneShotPlayers[url] = players
                oneShotCursor[url] = 0
            }
        }

        engine.mainMixerNode.outputVolume = 1
        engine.prepare()
        do {
            try engine.start()
        } catch {
            // A missing output route must not stop the game; every call stays
            // a silent no-op until the engine can start.
        }
    }

    func playOneShot(url: URL, volume: Float, rate: Float) {
        guard let buffer = buffers[url],
              let players = oneShotPlayers[url],
              !players.isEmpty
        else { return }

        let index = (oneShotCursor[url] ?? 0) % players.count
        oneShotCursor[url] = (index + 1) % players.count
        let player = players[index]

        player.stop()
        player.volume = volume
        player.rate = rate
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    func startLoop(_ channel: AudioLoop, url: URL, volume: Float, rate: Float) {
        let player = channel == .music ? musicPlayer : enginePlayer
        guard let buffer = buffers[url] else { return }

        if loopURLs[channel] == url, player.isPlaying {
            player.volume = volume
            player.rate = rate
            return
        }

        player.stop()
        player.volume = volume
        player.rate = rate
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        player.play()
        loopURLs[channel] = url
    }

    func updateLoop(_ channel: AudioLoop, volume: Float, rate: Float) {
        let player = channel == .music ? musicPlayer : enginePlayer
        player.volume = volume
        player.rate = rate
    }

    func stopLoop(_ channel: AudioLoop) {
        let player = channel == .music ? musicPlayer : enginePlayer
        player.stop()
        loopURLs[channel] = nil
    }

    func playVoice(
        url: URL,
        volume: Float,
        completion: @escaping @MainActor @Sendable () -> Void
    ) {
        guard let buffer = buffers[url], let player = voicePlayers[url] else {
            return
        }

        activeVoiceURL = url
        player.stop()
        player.volume = volume
        player.scheduleBuffer(buffer, at: nil, options: .interrupts) {
            Task { @MainActor in
                completion()
            }
        }
        player.play()
    }

    func updateVoice(volume: Float) {
        guard let url = activeVoiceURL, let player = voicePlayers[url] else {
            return
        }
        player.volume = volume
    }

    func stopVoice() {
        if let url = activeVoiceURL, let player = voicePlayers[url] {
            player.stop()
        }
        activeVoiceURL = nil
    }

    func setMasterVolume(_ volume: Float) {
        engine.mainMixerNode.outputVolume = volume
    }

    // MARK: - Setup

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .ambient,
                mode: .default,
                options: [.mixWithOthers]
            )
            try session.setActive(true)
        } catch {
            // Simulators and a route change can refuse activation; playback
            // then stays silent without affecting the game.
        }
    }

    private func loadBuffer(_ url: URL) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url),
              file.length > 0,
              let buffer = AVAudioPCMBuffer(
                  pcmFormat: file.processingFormat,
                  frameCapacity: AVAudioFrameCount(file.length)
              )
        else { return nil }
        do {
            try file.read(into: buffer)
            return buffer
        } catch {
            return nil
        }
    }

    private func attachAndConnect(
        _ player: AVAudioPlayerNode,
        format: AVAudioFormat
    ) {
        let id = ObjectIdentifier(player)
        if !attached.contains(id) {
            engine.attach(player)
            attached.insert(id)
        }
        if !connected.contains(id) {
            engine.connect(player, to: engine.mainMixerNode, format: format)
            connected.insert(id)
        }
    }

    private func installInterruptionObserver() {
        guard interruptionObserver == nil else { return }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let typeRaw = notification
                .userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = notification
                .userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            MainActor.assumeIsolated {
                self?.handleInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw)
            }
        }
    }

    private func handleInterruption(typeRaw: UInt?, optionsRaw: UInt?) {
        guard let typeRaw,
              let type = AVAudioSession.InterruptionType(rawValue: typeRaw)
        else { return }

        switch type {
        case .began:
            wasRunning = engine.isRunning
            engine.pause()
        case .ended:
            let options = AVAudioSession.InterruptionOptions(
                rawValue: optionsRaw ?? 0
            )
            guard options.contains(.shouldResume), wasRunning else { return }
            do {
                try engine.start()
            } catch {
                // The next explicit gesture can start a fresh race loop.
            }
        @unknown default:
            break
        }
    }
}
