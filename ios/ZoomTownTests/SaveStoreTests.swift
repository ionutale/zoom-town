import Foundation
import Testing
@testable import ZoomTown

@Suite struct SaveStoreTests {
    // MARK: - Round-trip and load

    @Test func saveRoundTripsThreeProfiles() throws {
        var data = SaveData.default
        data.profiles[0] = Profile(avatar: .star, bestStars: 2, selectedCar: .bunny,
            selectedTrack: .parkLoop, tutorialSeen: true, trophySeen: false, updatedAt: .now)
        let decoded = try SaveData.decode(from: data.encoded())
        #expect(decoded == data)
    }

    @Test func corruptSaveFallsBackToDefault() {
        let store = InMemorySaveStore(raw: Data("not json".utf8))
        #expect(store.load() == .default)
    }

    @Test func inMemoryStoreValidatesUntrustedFieldsOnLoad() throws {
        let json = """
        {
          "version": 1,
          "profiles": [
            {
              "avatar": "pirate",
              "bestStars": 2,
              "selectedCar": "rocket",
              "selectedTrack": "moon",
              "tutorialSeen": false,
              "trophySeen": false,
              "updatedAt": 0
            }
          ],
          "settings": {}
        }
        """
        let store = InMemorySaveStore(raw: Data(json.utf8))
        let loaded = store.load()
        #expect(loaded.profiles.count == 3)
        #expect(loaded.profiles[0]?.avatar == .star)
        #expect(loaded.profiles[0]?.selectedCar == .bear)
        #expect(loaded.profiles[0]?.selectedTrack == .sunnyTown)
    }

    @Test func fileStoreCreatesDirectoryAndRoundTrips() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = FileSaveStore(directory: root)
        #expect(store.load() == .default)

        var data = SaveData.default
        data.profiles[0] = makeProfile(avatar: .moon, stars: 3)
        store.save(data)

        #expect(FileManager.default.fileExists(atPath: store.fileURL.path))
        #expect(store.fileURL.lastPathComponent == "save.v1.json")
        #expect(store.fileURL.deletingLastPathComponent().lastPathComponent == "ZoomTown")
        #expect(store.load() == data)
    }

    // MARK: - Recording results

    @Test func recordingResultNeverLosesStars() {
        var data = SaveData.default
        data.profiles[0] = Profile(avatar: .star, bestStars: 0, selectedCar: .bear,
            selectedTrack: .sunnyTown, tutorialSeen: false, trophySeen: false, updatedAt: .now)
        let first = data.recordingResult(
            stars: 3, car: .bear, at: .now, entitlement: .free, slot: 0
        )
        let second = first.save.recordingResult(
            stars: 1, car: .bear, at: .now, entitlement: .free, slot: 0
        )
        #expect(first.recorded)
        #expect(second.recorded)
        #expect(second.save.profiles[0]?.bestStars == 3)
    }

    @Test func recordingResultUpdatesFlagsAndSelectionButKeepsTrack() {
        let recordedAt = Date(timeIntervalSince1970: 1_800_000_000)
        var data = SaveData.default
        data.profiles[0] = makeProfile(
            car: .bunny,
            track: .parkLoop,
            tutorialSeen: false,
            updatedAt: .distantPast
        )

        let result = data.recordingResult(
            stars: 2, car: .fox, at: recordedAt, entitlement: .free, slot: 0
        )

        #expect(result.recorded)
        #expect(result.trophy == false)
        #expect(result.save.profiles[0]?.bestStars == 2)
        #expect(result.save.profiles[0]?.selectedCar == .fox)
        #expect(result.save.profiles[0]?.selectedTrack == .parkLoop)
        #expect(result.save.profiles[0]?.tutorialSeen == true)
        #expect(result.save.profiles[0]?.trophySeen == false)
        #expect(result.save.profiles[0]?.updatedAt == recordedAt)
    }

    @Test func recordingClampsIncomingStarsToTheRatingRange() {
        var data = SaveData.default
        data.profiles[0] = makeProfile(stars: 2)

        let high = data.recordingResult(
            stars: 9, car: .bear, at: .now, entitlement: .free, slot: 0
        )
        #expect(high.save.profiles[0]?.bestStars == 3)

        let low = data.recordingResult(
            stars: -2, car: .bear, at: .now, entitlement: .free, slot: 0
        )
        #expect(low.save.profiles[0]?.bestStars == 2)
    }

    @Test func recordingTrophyUnderFullUnlockHappensOnlyOnce() {
        var data = SaveData.default
        data.profiles[0] = makeProfile(stars: 2, trophySeen: false)

        let first = data.recordingResult(
            stars: 3, car: .bear, at: .now, entitlement: .full, slot: 0
        )
        #expect(first.recorded)
        #expect(first.trophy == true)
        #expect(first.save.profiles[0]?.trophySeen == true)

        let second = first.save.recordingResult(
            stars: 3, car: .bear, at: .now, entitlement: .full, slot: 0
        )
        #expect(second.recorded)
        #expect(second.trophy == false)
        #expect(second.save.profiles[0]?.trophySeen == true)
        #expect(second.save.profiles[0]?.bestStars == 3)
    }

    @Test func recordingTrophyUnderFreeTierDoesNotConsumeIt() {
        var data = SaveData.default
        data.profiles[0] = makeProfile(stars: 2, trophySeen: false)

        let result = data.recordingResult(
            stars: 3, car: .bear, at: .now, entitlement: .free, slot: 0
        )
        #expect(result.recorded)
        #expect(result.trophy == false)
        #expect(result.save.profiles[0]?.trophySeen == false)
        #expect(result.save.profiles[0]?.bestStars == 3)
    }

    @Test func recordingTargetsOneSlotAndLeavesOthersAlone() {
        let first = makeProfile(avatar: .star, stars: 0)
        let second = makeProfile(avatar: .flower, stars: 1)
        let data = SaveData(profiles: [first, second, nil])

        let result = data.recordingResult(
            stars: 2, car: .bear, at: .now, entitlement: .free, slot: 1
        )

        #expect(result.recorded)
        #expect(result.save.profiles[0] == first)
        #expect(result.save.profiles[1]?.bestStars == 2)
        #expect(result.save.profiles[1]?.avatar == .flower)
        #expect(result.save.profiles[2] == nil)
    }

    @Test func recordingOnAnEmptySlotReportsNoProfile() {
        let result = SaveData.default.recordingResult(
            stars: 3, car: .bear, at: .now, entitlement: .full, slot: 0
        )
        #expect(result.recorded == false)
        #expect(result.save == .default)
        #expect(result.trophy == false)
    }

    @Test func recordingOnAnOutOfRangeSlotReportsNoProfile() {
        let data = SaveData(profiles: [makeProfile(), nil, nil])

        let result = data.recordingResult(
            stars: 3, car: .bear, at: .now, entitlement: .full, slot: 5
        )

        #expect(result.recorded == false)
        #expect(result.save == data)
        #expect(result.trophy == false)
    }

    // MARK: - Profile reset and slot updates

    @Test func resetOnlyClearsOneSlot() {
        let first = makeProfile(avatar: .star)
        let second = makeProfile(avatar: .flower)
        let data = SaveData(profiles: [first, second, nil])

        let reset = resetProfile(data, slot: 0)

        #expect(reset.profiles[0] == nil)
        #expect(reset.profiles[1] == second)
        #expect(reset.profiles[2] == nil)
        #expect(reset.profiles.count == 3)
    }

    @Test func resetWithAnUnknownSlotLeavesTheSaveAlone() {
        let first = makeProfile(avatar: .star)
        let data = SaveData(profiles: [first, nil, nil])

        #expect(resetProfile(data, slot: 7) == data)
    }

    @Test func withProfileWritesASingleSlot() {
        let profile = makeProfile(avatar: .moon)

        let updated = SaveData.default.withProfile(profile, at: 2)

        #expect(updated.profiles[2] == profile)
        #expect(updated.profiles[0] == nil)
        #expect(updated.profiles[1] == nil)
        #expect(SaveData.default.withProfile(profile, at: 9) == .default)
    }

    // MARK: - Entitlement normalization

    @Test func selectedCarFallsBackToBearWhenNotOwned() {
        let cat = makeProfile(car: .cat)

        #expect(normalize(cat, entitlement: .free).selectedCar == .bear)
        #expect(normalize(cat, entitlement: .full).selectedCar == .cat)
    }

    @Test func selectedTrackFallsBackToSunnyTownWhenNotOwned() {
        let snow = makeProfile(track: .snowTown)

        #expect(normalize(snow, entitlement: .free).selectedTrack == .sunnyTown)
        #expect(normalize(snow, entitlement: .full).selectedTrack == .snowTown)
    }

    @Test func normalizeClampsStarsAndKeepsEverythingElse() {
        let profile = makeProfile(avatar: .flower, stars: 9, car: .bunny, track: .parkLoop)

        let normalized = normalize(profile, entitlement: .full)

        #expect(normalized.avatar == .flower)
        #expect(normalized.bestStars == 3)
        #expect(normalized.selectedCar == .bunny)
        #expect(normalized.selectedTrack == .parkLoop)
        #expect(normalized.tutorialSeen == profile.tutorialSeen)
        #expect(normalized.trophySeen == profile.trophySeen)
        #expect(normalized.updatedAt == profile.updatedAt)
    }

    // MARK: - Untrusted save decoding

    @Test func missingBestStarsDecodesAsZero() throws {
        let json = """
        {
          "avatar": "star",
          "selectedCar": "bear",
          "selectedTrack": "sunnyTown",
          "tutorialSeen": false,
          "trophySeen": false,
          "updatedAt": 0
        }
        """
        let profile = try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
        #expect(profile.bestStars == 0)
    }

    @Test func bestStarsKeepsTheZeroAndThreeBoundaries() throws {
        #expect(try decodeProfile(bestStars: 0).bestStars == 0)
        #expect(try decodeProfile(bestStars: 3).bestStars == 3)
        #expect(try decodeProfile(bestStars: -1).bestStars == 0)
        #expect(try decodeProfile(bestStars: 4).bestStars == 3)
    }

    @Test func settingsDecodeToleratesMissingAndOutOfRangeValues() throws {
        let json = """
        { "musicVolume": 4.5, "effectsVolume": -1 }
        """
        let settings = try JSONDecoder().decode(Settings.self, from: Data(json.utf8))

        #expect(settings.sound == true)
        #expect(settings.lang == .it)
        #expect(settings.reducedMotion == false)
        #expect(settings.advancedDriving == false)
        #expect(settings.musicVolume == 1)
        #expect(settings.effectsVolume == 0)
    }

    @Test func saveDecodePadsAndTruncatesToThreeSlots() throws {
        let star = makeProfile(avatar: .star)
        let flower = makeProfile(avatar: .flower)
        let moon = makeProfile(avatar: .moon)

        let padded = try SaveData.decode(from: SaveData(profiles: [star]).encoded())
        #expect(padded.profiles.count == 3)
        #expect(padded.profiles[0] == star)
        #expect(padded.profiles[1] == nil)
        #expect(padded.profiles[2] == nil)

        let truncated = try SaveData.decode(
            from: SaveData(profiles: [star, flower, moon, star, flower]).encoded()
        )
        #expect(truncated.profiles.count == 3)
        #expect(truncated.profiles[2] == moon)
    }

    @Test func newerSaveKeepsEveryKnownField() throws {
        let profile = makeProfile(avatar: .flower, stars: 2, car: .bunny, track: .parkLoop)
        let data = SaveData(version: 9, profiles: [profile, nil, nil], settings: .default)

        let decoded = try SaveData.decode(from: data.encoded())

        #expect(decoded.version == 9)
        #expect(decoded.profiles[0] == profile)
        #expect(decoded.settings == .default)
    }

    @Test func aBrokenSlotBecomesEmptyWithoutLosingOtherSlots() throws {
        let json = """
        {
          "version": 1,
          "profiles": [
            42,
            {
              "avatar": "moon",
              "bestStars": 3,
              "selectedCar": "bear",
              "selectedTrack": "sunnyTown",
              "tutorialSeen": true,
              "trophySeen": false,
              "updatedAt": 0
            },
            null
          ],
          "settings": {}
        }
        """
        let decoded = try SaveData.decode(from: Data(json.utf8))

        #expect(decoded.profiles.count == 3)
        #expect(decoded.profiles[0] == nil)
        #expect(decoded.profiles[1]?.avatar == .moon)
        #expect(decoded.profiles[1]?.bestStars == 3)
        #expect(decoded.profiles[2] == nil)
    }

    @Test func nonArrayProfilesRejectTheWholeSave() {
        let json = """
        { "version": 1, "profiles": { "slot": 0 }, "settings": {} }
        """
        let store = InMemorySaveStore(raw: Data(json.utf8))
        #expect(store.load() == .default)
    }

    // MARK: - Helpers

    private func makeProfile(
        avatar: AvatarID = .star,
        stars: Int = 0,
        car: CarID = .bear,
        track: TrackID = .sunnyTown,
        tutorialSeen: Bool = false,
        trophySeen: Bool = false,
        updatedAt: Date = Date(timeIntervalSince1970: 1_800_000_000)
    ) -> Profile {
        Profile(
            avatar: avatar,
            bestStars: stars,
            selectedCar: car,
            selectedTrack: track,
            tutorialSeen: tutorialSeen,
            trophySeen: trophySeen,
            updatedAt: updatedAt
        )
    }

    private func decodeProfile(bestStars: Int) throws -> Profile {
        let json = """
        {
          "avatar": "star",
          "bestStars": \(bestStars),
          "selectedCar": "bear",
          "selectedTrack": "sunnyTown",
          "tutorialSeen": false,
          "trophySeen": false,
          "updatedAt": 0
        }
        """
        return try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
    }
}

/// Test-only store. It decodes through the same `SaveData.decode` validation
/// path as the file store, so tests can exercise corrupt and untrusted payloads.
final class InMemorySaveStore: SaveStoring {
    private var raw: Data?

    init(raw: Data? = nil) {
        self.raw = raw
    }

    func load() -> SaveData {
        guard let raw else { return .default }
        return (try? SaveData.decode(from: raw)) ?? .default
    }

    func save(_ data: SaveData) {
        raw = try? data.encoded()
    }
}
