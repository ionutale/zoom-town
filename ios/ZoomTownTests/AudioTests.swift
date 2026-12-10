import AVFoundation
import Foundation
import Testing
@testable import ZoomTown

/// The audio contract: the committed sample set, the event-to-file mapping and
/// the mute, volume and ducking maths. Every test runs against a fake playback
/// node, so CI never needs audio hardware or a running AVAudioEngine.
@MainActor
@Suite struct AudioTests {
    // MARK: - Bundled samples

    @Test func everyVoiceFileExistsInBothLanguages() {
        #expect(SampleBank.voiceIDs.count == 13)
        for lang in [Lang.it, .en] {
            #expect(
                SampleBank.voiceIDs.allSatisfy {
                    SampleBank.url(
                        for: .voice(voiceID: $0, lang: lang),
                        lang: lang
                    ) != nil
                }
            )
        }
    }

    @Test func everyOneShotAndLoopFileIsBundled() {
        let events: [AudioEvent] = [
            .click, .beep, .rail, .bump, .pop, .boost, .star,
            .unlock, .trophy, .countdown, .engineLoop, .musicLoop
        ]
        for event in events {
            #expect(
                SampleBank.url(for: event, lang: .it) != nil,
                "Missing bundled sample for \(event)"
            )
        }
    }

    @Test func bundledAudioFolderHoldsTheThirtySevenWebFiles() throws {
        let root = try #require(
            Bundle.main.resourceURL?.appendingPathComponent("Audio")
        )
        let files = try FileManager.default.subpathsOfDirectory(atPath: root.path)
            .filter { $0.hasSuffix(".m4a") }
        #expect(files.count == 37)
    }

    @Test func eventsMapToTheCommittedWebPaths() {
        #expect(SampleBank.url(for: .click, lang: .it)?.lastPathComponent == "click.m4a")
        #expect(SampleBank.url(for: .pop, lang: .it)?.lastPathComponent == "pop.m4a")
        #expect(SampleBank.url(for: .musicLoop, lang: .it)?.lastPathComponent == "town-loop.m4a")
        #expect(SampleBank.url(for: .engineLoop, lang: .it)?.lastPathComponent == "engine.m4a")
        #expect(
            SampleBank.url(for: .voice(voiceID: "tutorial_steer", lang: .en), lang: .en)?
                .lastPathComponent == "tutorial_steer.m4a"
        )
        #expect(
            SampleBank.url(for: .voice(voiceID: "go", lang: .it), lang: .it)?
                .deletingLastPathComponent().lastPathComponent == "it"
        )
        #expect(
            SampleBank.url(for: .voice(voiceID: "go", lang: .en), lang: .en)?
                .deletingLastPathComponent().lastPathComponent == "en"
        )
    }

    @Test func voiceIDsMatchTheWebOrder() {
        #expect(
            SampleBank.voiceIDs == [
                "tutorial_steer", "tutorial_boost", "tutorial_balloons",
                "count_3", "count_2", "count_1", "go", "great",
                "three_stars", "new_car", "trophy", "turn", "pick_driver"
            ]
        )
    }

    // MARK: - Mute and volumes

    @Test func muteSilencesAllEventsAndUnmuteRestores() async {
        let fake = FakeAudioPlayback()
        let engine = makeEngine(fake)
        await engine.preload()

        engine.play(.musicLoop)
        engine.play(.pop)
        #expect(fake.loops[.music]?.volume == AudioLevels.musicGain)
        #expect(fake.lastOneShot?.volume ?? 0 > 0)

        engine.setMuted(true)

        #expect(fake.masterVolume == 0)
        #expect(fake.loops[.music] == nil)
        engine.play(.pop)
        #expect(fake.lastOneShot?.volume == 0)

        engine.setMuted(false)

        #expect(fake.masterVolume == 1)
        #expect(fake.loops[.music]?.volume == AudioLevels.musicGain)
        engine.play(.pop)
        #expect(fake.lastOneShot?.volume ?? 0 > 0)
    }

    @Test func effectsVolumeScalesOneShotsVoiceAndEngineLoop() async {
        let fake = FakeAudioPlayback()
        let engine = makeEngine(fake)
        await engine.preload()
        engine.setEffectsVolume(0.5)

        engine.play(.pop)
        let pop = try! #require(fake.lastOneShot)
        expectClose(
            pop.volume,
            AudioLevels.effectsGain * AudioLevels.popGain * 0.5
        )

        engine.play(.voice(voiceID: "go", lang: .it))
        expectClose(fake.voice?.volume, AudioLevels.voiceGain * 0.5)

        engine.play(.engineLoop)
        expectClose(fake.loops[.engine]?.volume, AudioLevels.engineBaseLevel * 0.5)

        engine.updateEngine(speedRatio: 1, boosting: true)
        expectClose(
            fake.loops[.engine]?.volume,
            (AudioLevels.engineBaseLevel
                + AudioLevels.engineSpeedLevel
                + AudioLevels.engineBoostLevel) * 0.5
        )
        expectClose(
            fake.loops[.engine]?.rate,
            AudioLevels.engineBaseRate
                + AudioLevels.engineSpeedRate
                + AudioLevels.engineBoostRate
        )
    }

    @Test func musicVolumeAndVoiceDuckingApplyLive() async {
        let fake = FakeAudioPlayback()
        let engine = makeEngine(fake)
        await engine.preload()
        engine.setMusicVolume(0.5)
        engine.play(.musicLoop)

        expectClose(fake.loops[.music]?.volume, AudioLevels.musicGain * 0.5)

        engine.play(.voice(voiceID: "great", lang: .en))
        expectClose(
            fake.loops[.music]?.volume,
            AudioLevels.musicDuckedGain * 0.5
        )
        expectClose(fake.voice?.volume, AudioLevels.voiceGain)

        fake.finishVoice()
        expectClose(fake.loops[.music]?.volume, AudioLevels.musicGain * 0.5)
    }

    @Test func olderVoiceCompletionCannotUnduckANewerLine() async {
        let fake = FakeAudioPlayback()
        let engine = makeEngine(fake)
        await engine.preload()
        engine.play(.musicLoop)

        engine.play(.voice(voiceID: "great", lang: .en))
        engine.play(.voice(voiceID: "go", lang: .en))
        #expect(fake.voiceLines.count == 2)
        expectClose(
            fake.loops[.music]?.volume,
            AudioLevels.musicDuckedGain
        )

        // The line the child interrupted finishes after the new one started.
        // Its stale completion must not restore the music yet.
        fake.finishVoice(at: 0)
        expectClose(
            fake.loops[.music]?.volume,
            AudioLevels.musicDuckedGain
        )

        fake.finishVoice(at: 0)
        expectClose(fake.loops[.music]?.volume, AudioLevels.musicGain)
    }

    @Test func engineRateWrapperDrivesAVarispeedInTheGraph() throws {
        let control = EngineRateControl()
        #expect(control.rate == 1)
        #expect(control.player.rate == 1)

        control.setRate(1.51)

        expectClose(control.rate, 1.51)
        expectClose(control.varispeed.rate, 1.51)
        // The player's own rate is not the mechanism and is left untouched.
        expectClose(control.player.rate, 1)

        let engine = AVAudioEngine()
        let format = try #require(
            AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
        )
        control.attach(to: engine, format: format)

        let playerOutput = engine.outputConnectionPoints(
            for: control.player,
            outputBus: 0
        )
        #expect(playerOutput.contains { $0.node === control.varispeed })

        let varispeedOutput = engine.outputConnectionPoints(
            for: control.varispeed,
            outputBus: 0
        )
        #expect(varispeedOutput.contains { $0.node === engine.mainMixerNode })
    }

    @Test func engineRateWrapperClampsToVarispeedRange() {
        let control = EngineRateControl()
        control.setRate(0.1)
        expectClose(control.varispeed.rate, 0.25)
        control.setRate(8)
        expectClose(control.varispeed.rate, 4)
    }

    @Test func interruptionEndReactivatesSessionBeforeResuming() {
        let session = FakeAudioSession()
        var running = true
        var pauses = 0
        var resumes = 0
        let recovery = InterruptionRecovery(
            session: session,
            isRunning: { running },
            pause: {
                pauses += 1
                running = false
            },
            resume: {
                resumes += 1
                running = true
            }
        )

        recovery.handle(
            typeRaw: AVAudioSession.InterruptionType.began.rawValue,
            optionsRaw: 0
        )
        #expect(pauses == 1)
        #expect(!running)

        recovery.handle(
            typeRaw: AVAudioSession.InterruptionType.ended.rawValue,
            optionsRaw: AVAudioSession.InterruptionOptions.shouldResume.rawValue
        )
        #expect(session.activateCount == 1)
        #expect(resumes == 1)
        #expect(running)
    }

    @Test func interruptionEndWithoutShouldResumeStaysSilent() {
        let session = FakeAudioSession()
        var resumes = 0
        let recovery = InterruptionRecovery(
            session: session,
            isRunning: { true },
            pause: {},
            resume: { resumes += 1 }
        )

        recovery.handle(
            typeRaw: AVAudioSession.InterruptionType.ended.rawValue,
            optionsRaw: 0
        )

        #expect(session.activateCount == 0)
        #expect(resumes == 0)
    }

    @Test func failedSessionReactivationDoesNotFakeAResume() {
        let session = FakeAudioSession()
        session.error = TestAudioError.activation
        var resumes = 0
        let recovery = InterruptionRecovery(
            session: session,
            isRunning: { true },
            pause: {},
            resume: { resumes += 1 }
        )

        recovery.handle(
            typeRaw: AVAudioSession.InterruptionType.began.rawValue,
            optionsRaw: 0
        )
        recovery.handle(
            typeRaw: AVAudioSession.InterruptionType.ended.rawValue,
            optionsRaw: AVAudioSession.InterruptionOptions.shouldResume.rawValue
        )

        #expect(session.activateCount == 1)
        #expect(resumes == 0)
    }

    @Test func engineLoopFollowsSpeedAndStops() async {
        let fake = FakeAudioPlayback()
        let engine = makeEngine(fake)
        await engine.preload()

        engine.play(.engineLoop)
        #expect(fake.loops[.engine] != nil)

        engine.updateEngine(speedRatio: 0.5, boosting: false)
        expectClose(fake.loops[.engine]?.rate, AudioLevels.engineBaseRate + 0.275)

        engine.stopEngine()
        #expect(fake.loops[.engine] == nil)
    }

    @Test func mutingIsIdempotentAndClampsVolume() async {
        let fake = FakeAudioPlayback()
        let engine = makeEngine(fake)
        await engine.preload()

        engine.setMusicVolume(8)
        engine.setEffectsVolume(-3)
        #expect(engine.musicVolume == 1)
        #expect(engine.effectsVolume == 0)
        expectClose(fake.masterVolume, 1)

        engine.setMuted(true)
        engine.setMuted(true)
        #expect(fake.masterVolume == 0)
    }

    @Test func duckerMathMatchesTheWebGains() {
        var ducker = MusicDucker()
        expectClose(ducker.targetVolume(musicVolume: 1), AudioLevels.musicGain)
        expectClose(ducker.targetVolume(musicVolume: 0.5), AudioLevels.musicGain * 0.5)
        expectClose(ducker.targetVolume(musicVolume: 4), AudioLevels.musicGain)

        ducker.duckForVoice(true)
        #expect(ducker.isDucked)
        expectClose(ducker.targetVolume(musicVolume: 1), AudioLevels.musicDuckedGain)
        expectClose(
            ducker.targetVolume(musicVolume: 0.25),
            AudioLevels.musicDuckedGain * 0.25
        )

        ducker.duckForVoice(false)
        #expect(!ducker.isDucked)
        expectClose(ducker.targetVolume(musicVolume: 1), AudioLevels.musicGain)
    }

    @Test func preloadCollectsEveryBundledFile() async {
        let fake = FakeAudioPlayback()
        let engine = makeEngine(fake)

        await engine.preload()

        #expect(engine.isReady)
        #expect(fake.prepared.count == 37)
        #expect(Set(fake.prepared.map(\.path)).count == 37)
    }

    // MARK: - Helpers

    private func makeEngine(_ playback: FakeAudioPlayback) -> AudioEngine {
        AudioEngine(
            playback: playback,
            urlResolver: { _, _ in
                URL(fileURLWithPath: "/tmp/ZoomTownAudio/click.m4a")
            }
        )
    }

    private func expectClose(
        _ actual: Float?,
        _ expected: Float,
        tolerance: Float = 0.0001,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let value = actual ?? .nan
        #expect(
            abs(value - expected) <= tolerance,
            "Expected \(expected), got \(value)",
            sourceLocation: sourceLocation
        )
    }
}

// MARK: - Fake playback

/// Records what the engine asked the audio graph to do. Loops keep their last
/// volume so mute, volume and ducking assertions can inspect the node value.
@MainActor
final class FakeAudioPlayback: AudioPlayback {
    struct OneShot: Equatable {
        let url: URL
        let volume: Float
    }

    struct Loop: Equatable {
        let url: URL
        var volume: Float
        var rate: Float
    }

    struct VoiceLine {
        let url: URL
        var volume: Float
        let completion: @MainActor @Sendable () -> Void
    }

    private(set) var prepared: [URL] = []
    private(set) var oneShots: [OneShot] = []
    private(set) var loops: [AudioLoop: Loop] = [:]
    private(set) var voiceLines: [VoiceLine] = []
    private(set) var voiceStops = 0
    private(set) var masterVolume: Float = 1

    var lastOneShot: OneShot? { oneShots.last }
    var voice: (url: URL, volume: Float)? {
        guard let line = voiceLines.last else { return nil }
        return (line.url, line.volume)
    }

    func prepare(urls: [URL]) async {
        prepared = urls
    }

    func playOneShot(url: URL, volume: Float) {
        oneShots.append(OneShot(url: url, volume: volume))
    }

    func startLoop(_ channel: AudioLoop, url: URL, volume: Float, rate: Float) {
        loops[channel] = Loop(url: url, volume: volume, rate: rate)
    }

    func updateLoop(_ channel: AudioLoop, volume: Float, rate: Float) {
        guard var loop = loops[channel] else { return }
        loop.volume = volume
        loop.rate = rate
        loops[channel] = loop
    }

    func stopLoop(_ channel: AudioLoop) {
        loops[channel] = nil
    }

    func playVoice(
        url: URL,
        volume: Float,
        completion: @escaping @MainActor @Sendable () -> Void
    ) {
        voiceLines.append(
            VoiceLine(url: url, volume: volume, completion: completion)
        )
    }

    func updateVoice(volume: Float) {
        guard !voiceLines.isEmpty else { return }
        voiceLines[voiceLines.count - 1].volume = volume
    }

    func stopVoice() {
        voiceStops += 1
        voiceLines.removeAll()
    }

    func setMasterVolume(_ volume: Float) {
        masterVolume = volume
    }

    /// Ends the newest voice line the same way a finished buffer would.
    func finishVoice() {
        guard !voiceLines.isEmpty else { return }
        voiceLines.removeLast().completion()
    }

    /// Ends one specific line. Used to prove a stopped older line's completion
    /// cannot un-duck music that a newer line still owns.
    func finishVoice(at index: Int) {
        guard voiceLines.indices.contains(index) else { return }
        voiceLines.remove(at: index).completion()
    }
}

@MainActor
final class FakeAudioSession: AudioSessionActivating {
    private(set) var activateCount = 0
    var error: Error?

    func activate() throws {
        activateCount += 1
        if let error { throw error }
    }
}

enum TestAudioError: Error {
    case activation
}
