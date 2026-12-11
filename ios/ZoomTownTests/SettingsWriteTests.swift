import Foundation
import Testing
@testable import ZoomTown

/// Device settings are local-only. A continuous slider drag must coalesce into
/// one save, and a settings-only write must never publish progress to iCloud.
@Suite @MainActor struct SettingsWriteTests {
    @Test func sliderTicksCoalesceIntoOneLocalWrite() {
        let store = CountingSaveStore()
        let model = AppModel(
            store: store,
            storeService: FakeStoreService(entitlement: .free)
        )
        model.createProfile(avatar: .star)
        let baseline = store.saveCount

        for tick in 1...9 {
            model.updateSettings { $0.musicVolume = Double(tick) / 10 }
        }

        #expect(store.saveCount == baseline, "A tick wrote the save")
        #expect(model.settings.musicVolume == 0.9)

        model.commitSettings()

        #expect(store.saveCount == baseline + 1)
        #expect(store.load().settings.musicVolume == 0.9)
    }

    @Test func settingsOnlyWritesDoNotPublishToCloud() {
        let store = CountingSaveStore()
        let cloud = FakeCloudSave(status: .available)
        let model = AppModel(
            store: store,
            storeService: FakeStoreService(entitlement: .free),
            cloud: cloud
        )
        model.createProfile(avatar: .star)
        let cloudBaseline = cloud.saveCount
        #expect(cloudBaseline == 1)

        model.updateSettings { $0.effectsVolume = 0.25 }
        model.setSound(false)
        model.commitSettings()

        #expect(store.load().settings.effectsVolume == 0.25)
        #expect(store.load().settings.sound == false)
        #expect(cloud.saveCount == cloudBaseline, "Settings leaked to iCloud")

        // A real progress change still publishes.
        model.markTutorialSeen()
        #expect(cloud.saveCount == cloudBaseline + 1)
    }

    @Test func aSoundToggleIsAppliedImmediatelyAndSavedOnce() {
        let store = CountingSaveStore()
        let model = AppModel(
            store: store,
            storeService: FakeStoreService(entitlement: .free)
        )
        model.createProfile(avatar: .star)
        let baseline = store.saveCount

        model.setSound(false)

        #expect(model.settings.sound == false)
        #expect(store.saveCount == baseline)

        model.commitSettings()

        #expect(store.saveCount == baseline + 1)
        #expect(store.load().settings.sound == false)
    }

    @Test func committingWithNothingPendingDoesNotWrite() {
        let store = CountingSaveStore()
        let model = AppModel(
            store: store,
            storeService: FakeStoreService(entitlement: .free)
        )
        model.createProfile(avatar: .star)
        let baseline = store.saveCount

        model.commitSettings()

        #expect(store.saveCount == baseline)
    }
}

final class CountingSaveStore: SaveStoring {
    private var data: SaveData = .default
    private(set) var saveCount = 0

    func load() -> SaveData { data }

    func save(_ data: SaveData) {
        self.data = data
        saveCount += 1
    }
}
