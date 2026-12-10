import Testing
@testable import ZoomTown

/// The app-level save flow. The UI tests cover the screens; these tests pin the
/// model contract those screens rely on.
@Suite @MainActor struct AppModelTests {
    @Test func createProfileUsesTheAvatarSlotAndPersists() {
        let store = InMemorySaveStore()
        let model = AppModel(store: store)

        model.createProfile(avatar: .flower)

        #expect(model.route == .garage)
        #expect(model.activeSlot == 1)
        #expect(model.activeProfile?.avatar == .flower)
        #expect(model.activeProfile?.bestStars == 0)
        #expect(model.save.profiles[0] == nil)
        #expect(store.load().profiles[1]?.avatar == .flower)
    }

    @Test func tappingAnOccupiedSlotSelectsItAgain() {
        let store = InMemorySaveStore()
        let model = AppModel(store: store)
        model.createProfile(avatar: .star)
        model.route = .profiles
        model.activeSlot = nil

        model.createProfile(avatar: .star)

        #expect(model.activeSlot == 0)
        #expect(model.route == .garage)
        #expect(store.load().profiles[0]?.avatar == .star)
    }

    @Test func lockedCarAndTrackCannotBeSelectedInTheFreeTier() {
        let store = InMemorySaveStore()
        let model = AppModel(store: store)
        model.createProfile(avatar: .star)

        model.selectCar(.cat)
        model.selectTrack(.snowTown)

        #expect(model.activeProfile?.selectedCar == .bear)
        #expect(model.activeProfile?.selectedTrack == .sunnyTown)
        #expect(store.load().profiles[0]?.selectedCar == .bear)
        #expect(store.load().profiles[0]?.selectedTrack == .sunnyTown)
    }

    @Test func settingsAndTutorialPersist() {
        let store = InMemorySaveStore()
        let model = AppModel(store: store)
        model.createProfile(avatar: .moon)

        model.markTutorialSeen()
        model.updateSettings {
            $0.lang = .en
            $0.musicVolume = 0.4
            $0.advancedDriving = true
        }

        let saved = store.load()
        #expect(saved.profiles[2]?.tutorialSeen == true)
        #expect(saved.settings.lang == .en)
        #expect(saved.settings.musicVolume == 0.4)
        #expect(saved.settings.advancedDriving == true)
    }

    @Test func resetClearsOneSlotAndLeavesTheOthersAlone() {
        let store = InMemorySaveStore()
        let model = AppModel(store: store)
        model.createProfile(avatar: .star)
        model.createProfile(avatar: .flower)

        model.resetProfile(slot: 0)

        #expect(model.save.profiles[0] == nil)
        #expect(model.save.profiles[1]?.avatar == .flower)
        #expect(model.activeSlot == 1)
        #expect(store.load().profiles[0] == nil)
        #expect(store.load().profiles[1]?.avatar == .flower)
    }

    @Test func aRelaunchedModelReadsTheSameProfiles() {
        let store = InMemorySaveStore()
        let first = AppModel(store: store)
        first.createProfile(avatar: .flower)

        let second = AppModel(store: store)

        #expect(second.route == .profiles)
        #expect(second.activeSlot == nil)
        #expect(second.save.profiles[1]?.avatar == .flower)
    }
}
