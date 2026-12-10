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
        let rate: Float
    }

    struct Loop: Equatable {
        let url: URL
        var volume: Float
        var rate: Float
    }

    private(set) var prepared: [URL] = []
    private(set) var oneShots: [OneShot] = []
    private(set) var loops: [AudioLoop: Loop] = [:]
    private(set) var voice: (url: URL, volume: Float)?
    private(set) var voiceStops = 0
    private(set) var masterVolume: Float = 1

    private var voiceCompletion: (@MainActor @Sendable () -> Void)?

    var lastOneShot: OneShot? { oneShots.last }

    func prepare(urls: [URL]) async {
        prepared = urls
    }

    func playOneShot(url: URL, volume: Float, rate: Float) {
        oneShots.append(OneShot(url: url, volume: volume, rate: rate))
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
        voice = (url, volume)
        voiceCompletion = completion
    }

    func updateVoice(volume: Float) {
        guard let voice else { return }
        self.voice = (voice.url, volume)
    }

    func stopVoice() {
        voiceStops += 1
        voice = nil
        voiceCompletion = nil
    }

    func setMasterVolume(_ volume: Float) {
        masterVolume = volume
    }

    /// Ends the current voice line the same way a finished buffer would.
    func finishVoice() {
        let completion = voiceCompletion
        voiceCompletion = nil
        voice = nil
        completion?()
    }
}
