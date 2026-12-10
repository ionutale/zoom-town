import Foundation
import Testing
@testable import ZoomTown

@Suite struct ModelRulesTests {
    @Test func starsFollowWebThresholds() {
        #expect(StarRules.laps == 3)
        #expect(StarRules.balloonsPerLap == 5)
        #expect(StarRules.totalBalloons == 15)
        #expect(StarRules.stars(forBalloons: 0) == 1)
        #expect(StarRules.stars(forBalloons: 7) == 1)
        #expect(StarRules.stars(forBalloons: 8) == 2)
        #expect(StarRules.stars(forBalloons: 14) == 2)
        #expect(StarRules.stars(forBalloons: 15) == 3)
    }

    @Test func freeTierExposesOnlySunnyTownAndBear() {
        #expect(availableTracks(for: .free) == [.sunnyTown])
        #expect(availableCars(for: .free) == [.bear])
        #expect(availableTracks(for: .full) == [
            .sunnyTown, .parkLoop, .harborDash, .dinoValley, .candyHills, .snowTown
        ])
        #expect(availableCars(for: .full) == [.bear, .bunny, .fox, .cat, .polarBear])
    }

    @Test func trophyRequiresThreeStarsAndFullUnlock() {
        #expect(trophyEarned(bestStars: 3, entitlement: .free) == false)
        #expect(trophyEarned(bestStars: 3, entitlement: .full) == true)
        #expect(trophyEarned(bestStars: 2, entitlement: .full) == false)
    }

    @Test func defaultSaveHasThreeEmptySlotsAndDefaultSettings() {
        let save = SaveData.default
        #expect(save.version == 1)
        #expect(save.profiles.count == 3)
        #expect(save.profiles.allSatisfy { $0 == nil })
        #expect(save.settings == Settings.default)
        #expect(save.settings.sound)
        #expect(save.settings.lang == .it)
        #expect(save.settings.reducedMotion == false)
        #expect(save.settings.advancedDriving == false)
        #expect(save.settings.musicVolume == 1)
        #expect(save.settings.effectsVolume == 1)
    }

    @Test func saveRoundTripsThroughJSON() throws {
        let profile = Profile(
            avatar: .moon,
            bestStars: 2,
            selectedCar: .fox,
            selectedTrack: .parkLoop,
            tutorialSeen: true,
            trophySeen: false,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
        let save = SaveData(profiles: [profile, nil, nil], settings: .default)
        let decoded = try SaveData.decode(from: save.encoded())
        #expect(decoded == save)
    }

    @Test func bestStarsClampsOnDecode() throws {
        #expect(try decodeProfile(bestStars: 9).bestStars == 3)
        #expect(try decodeProfile(bestStars: -4).bestStars == 0)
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
