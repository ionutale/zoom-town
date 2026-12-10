import Foundation
import Testing
@testable import ZoomTown

/// The optional iCloud layer: the per-slot merge policy, the key-value store
/// service and the app wiring. Nothing here talks to iCloud; the fake store
/// and the fake service stand in for it.
@Suite @MainActor struct CloudMergeTests {
    // MARK: - Merge policy

    @Test func mergeTakesMaxStarsOrsFlagsAndNewerSelection() {
        let older = Profile(avatar: .star, bestStars: 1, selectedCar: .bear, selectedTrack: .sunnyTown,
            tutorialSeen: false, trophySeen: false, updatedAt: Date(timeIntervalSince1970: 100))
        let newer = Profile(avatar: .flower, bestStars: 2, selectedCar: .bunny, selectedTrack: .parkLoop,
            tutorialSeen: true, trophySeen: false, updatedAt: Date(timeIntervalSince1970: 200))
        let merged = merge(local: SaveData(version: 1, profiles: [older], settings: .default),
                           cloud: SaveData(version: 1, profiles: [newer], settings: .default))
        #expect(merged.profiles[0]?.bestStars == 2)
        #expect(merged.profiles[0]?.avatar == .flower)
        #expect(merged.profiles[0]?.selectedCar == .bunny)
        #expect(merged.profiles[0]?.tutorialSeen == true)
    }

    @Test func mergeKeepsTheOlderProfilesStarsAndOrsTheFlags() {
        // The newer cloud profile has a newer selection but fewer stars and
        // neither flag. A merge must not downgrade the local progress.
        let older = Profile(avatar: .star, bestStars: 3, selectedCar: .bear, selectedTrack: .sunnyTown,
            tutorialSeen: true, trophySeen: true, updatedAt: Date(timeIntervalSince1970: 100))
        let newer = Profile(avatar: .moon, bestStars: 1, selectedCar: .fox, selectedTrack: .harborDash,
            tutorialSeen: false, trophySeen: false, updatedAt: Date(timeIntervalSince1970: 200))

        let merged = merge(
            local: SaveData(version: 1, profiles: [older], settings: .default),
            cloud: SaveData(version: 1, profiles: [newer], settings: .default)
        )

        #expect(merged.profiles[0]?.bestStars == 3)
        #expect(merged.profiles[0]?.tutorialSeen == true)
        #expect(merged.profiles[0]?.trophySeen == true)
        #expect(merged.profiles[0]?.avatar == .moon)
        #expect(merged.profiles[0]?.selectedCar == .fox)
        #expect(merged.profiles[0]?.selectedTrack == .harborDash)
        #expect(merged.profiles[0]?.updatedAt == Date(timeIntervalSince1970: 200))
    }

    @Test func settingsStayLocal() {
        var local = SaveData.default
        local.settings.lang = .it
        local.settings.musicVolume = 0.3
        var cloud = SaveData.default
        cloud.settings.lang = .en
        cloud.settings.musicVolume = 1

        let merged = merge(local: local, cloud: cloud)

        #expect(merged.settings.lang == .it)
        #expect(merged.settings.musicVolume == 0.3)
    }

    @Test func nilAndOneSidedSlotsKeepTheOtherSide() {
        let localProfile = makeProfile(avatar: .star, stars: 1)
        let cloudProfile = makeProfile(avatar: .flower, stars: 2)

        let merged = merge(
            local: SaveData(version: 1, profiles: [localProfile, nil, nil], settings: .default),
            cloud: SaveData(version: 1, profiles: [nil, cloudProfile, nil], settings: .default)
        )

        #expect(merged.profiles[0] == localProfile)
        #expect(merged.profiles[1] == cloudProfile)
        #expect(merged.profiles[2] == nil)
    }

    @Test func mergeAlwaysReturnsExactlyThreeSlots() {
        let one = SaveData(version: 1, profiles: [makeProfile()], settings: .default)
        let five = SaveData(
            version: 1,
            profiles: [
                makeProfile(stars: 1),
                makeProfile(stars: 2),
                makeProfile(stars: 3),
                makeProfile(stars: 1),
                makeProfile(stars: 1),
            ],
            settings: .default
        )

        #expect(merge(local: one, cloud: .default).profiles.count == 3)
        #expect(merge(local: five, cloud: .default).profiles.count == 3)
        #expect(merge(local: .default, cloud: five).profiles.count == 3)
    }

    // MARK: - Key-value service

    @Test func cloudServiceReturnsNilForAMissingOrCorruptPayload() throws {
        let kv = FakeCloudKeyValueStore()
        let service = CloudSaveService(kvStore: kv, availability: { true })

        #expect(service.load() == nil)

        kv.set(Data("not a save".utf8), forKey: CloudSaveService.key)
        #expect(service.load() == nil)
    }

    @Test func cloudServiceRoundTripsTheSaveAsJSON() throws {
        let kv = FakeCloudKeyValueStore()
        let service = CloudSaveService(kvStore: kv, availability: { true })
        let profile = makeProfile(stars: 2)

        service.save(SaveData(version: 1, profiles: [profile], settings: .default))

        // The payload is JSON under the specified key, not an opaque blob.
        let raw = try #require(kv.data(forKey: "zoomtown.save.v1"))
        #expect((try? JSONSerialization.jsonObject(with: raw)) != nil)
        #expect(service.load()?.profiles[0] == profile)
    }

    @Test func cloudServiceDoesNotPublishDeviceSettings() throws {
        let kv = FakeCloudKeyValueStore()
        let service = CloudSaveService(kvStore: kv, availability: { true })
        var save = SaveData(version: 1, profiles: [makeProfile(stars: 1), nil, nil], settings: .default)
        save.settings.lang = .en
        save.settings.musicVolume = 0.2
        save.settings.reducedMotion = true

        service.save(save)

        #expect(service.load()?.settings == .default)
        #expect(service.load()?.profiles[0]?.bestStars == 1)
    }

    @Test func externalChangeIsForwardedOnceAndOurOwnEchoIsIgnored() throws {
        let kv = FakeCloudKeyValueStore()
        let service = CloudSaveService(kvStore: kv, availability: { true })
        let local = save(makeProfile(stars: 1))
        let cloud = save(makeProfile(stars: 3))

        service.save(local)
        var received: [SaveData] = []
        service.onExternalChange = { remote in
            if let remote { received.append(remote) }
        }

        // Our own write coming back must not start a merge loop.
        service.handleExternalChange(reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(received.isEmpty)

        kv.set(try cloud.encoded(), forKey: CloudSaveService.key)
        service.handleExternalChange(reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(received == [cloud])
    }

    @Test func serviceReportsInitialSyncWithNoPayloadOnlyAfterTheDownload() throws {
        let kv = FakeCloudKeyValueStore()
        let service = CloudSaveService(kvStore: kv, availability: { true })
        var callbacks = 0
        var lastWasNil = false
        service.onExternalChange = { remote in
            callbacks += 1
            lastWasNil = remote == nil
        }

        #expect(service.hasCompletedInitialSync == false)
        service.handleExternalChange(reason: NSUbiquitousKeyValueStoreInitialSyncChange)

        #expect(service.hasCompletedInitialSync == true)
        #expect(callbacks == 1)
        #expect(lastWasNil)
    }

    // MARK: - App wiring

    @Test func cloudUnavailableKeepsLocalSave() throws {
        let profile = makeProfile(stars: 2)
        let store = InMemorySaveStore(raw: try SaveData(profiles: [profile]).encoded())
        let cloud = FakeCloudSave(status: .off)
        let model = makeModel(store: store, cloud: cloud)

        #expect(model.save.profiles[0] == profile)
        #expect(model.cloudStatus == .off)
        #expect(cloud.loadCount == 0)
        #expect(cloud.saveCount == 0)
    }

    @Test func launchingWithNoCloudPayloadPushesTheLocalSave() throws {
        let profile = makeProfile(stars: 2)
        let store = InMemorySaveStore(raw: try SaveData(profiles: [profile]).encoded())
        let cloud = FakeCloudSave(status: .available)

        let model = makeModel(store: store, cloud: cloud)

        #expect(model.cloudStatus == .available)
        #expect(cloud.loadCount == 1)
        #expect(cloud.stored?.profiles[0] == profile)
        #expect(cloud.saveCount == 1)
    }

    @Test func anEmptyLocalSaveNeverOverwritesACloudPayload() throws {
        // A reinstall has no local save, and the shared payload may still be
        // downloading. A nil load must not turn into a default three-empty-slot
        // write over the children's progress.
        let remote = Profile(
            avatar: .flower,
            bestStars: 3,
            selectedCar: .fox,
            selectedTrack: .snowTown,
            tutorialSeen: true,
            trophySeen: true,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let cloud = FakeCloudSave(status: .available, stored: save(remote))
        cloud.loadReturnsNil = true

        let model = makeModel(store: InMemorySaveStore(), cloud: cloud)
        model.syncCloud()

        #expect(model.save.profiles.allSatisfy { $0 == nil })
        #expect(cloud.loadCount > 0)
        #expect(cloud.saveCount == 0)
        #expect(cloud.stored?.profiles[0] == remote)
    }

    @Test func aLocalSaveWaitsForTheInitialSyncBeforePublishing() throws {
        let profile = makeProfile(stars: 2)
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let cloud = FakeCloudSave(status: .available, hasCompletedInitialSync: false)

        let model = makeModel(store: store, cloud: cloud)

        #expect(model.save.profiles[0] == profile)
        #expect(cloud.saveCount == 0)

        cloud.simulateInitialSyncWithoutPayload()

        #expect(cloud.saveCount == 1)
        #expect(cloud.stored?.profiles[0] == profile)
    }

    @Test func aFreeDeviceNeverPublishesANormalizedPaidSelection() throws {
        let local = makeProfile(stars: 1)
        let store = InMemorySaveStore(raw: try save(local).encoded())
        let paid = Profile(
            avatar: .flower,
            bestStars: 3,
            selectedCar: .fox,
            selectedTrack: .snowTown,
            tutorialSeen: false,
            trophySeen: false,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let cloud = FakeCloudSave(status: .available, stored: save(paid))
        let model = makeModel(store: store, cloud: cloud, entitlement: .free)

        cloud.simulateExternal(save(paid))
        model.selectProfile(slot: 0)
        // The local view must fall back for a free device...
        #expect(model.save.profiles[0]?.selectedCar == .bear)
        #expect(model.save.profiles[0]?.selectedTrack == .sunnyTown)

        // ...but a later local mutation must not publish that fallback.
        model.markTutorialSeen()

        #expect(cloud.stored?.profiles[0]?.selectedCar == .fox)
        #expect(cloud.stored?.profiles[0]?.selectedTrack == .snowTown)
        #expect(cloud.stored?.profiles[0]?.tutorialSeen == true)
        #expect(cloud.stored?.profiles[0]?.bestStars == 3)
    }

    @Test func fullEntitlementRereadsThePaidSelectionFromTheCloud() throws {
        let local = makeProfile(stars: 1)
        let store = InMemorySaveStore(raw: try save(local).encoded())
        let paid = Profile(
            avatar: .flower,
            bestStars: 3,
            selectedCar: .fox,
            selectedTrack: .snowTown,
            tutorialSeen: false,
            trophySeen: false,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let cloud = FakeCloudSave(status: .available, stored: save(paid))
        let model = makeModel(store: store, cloud: cloud, entitlement: .free)
        cloud.simulateExternal(save(paid))
        #expect(model.save.profiles[0]?.selectedCar == .bear)

        model.applyEntitlement(.full)

        #expect(model.save.profiles[0]?.selectedCar == .fox)
        #expect(model.save.profiles[0]?.selectedTrack == .snowTown)
        #expect(cloud.stored?.profiles[0]?.selectedCar == .fox)
    }

    @Test func externalCloudChangeMergesIntoTheLocalSaveAndStore() throws {
        let local = makeProfile(avatar: .star, stars: 1)
        let store = InMemorySaveStore(raw: try SaveData(profiles: [local]).encoded())
        let cloud = FakeCloudSave(status: .available, stored: save(local))
        let model = makeModel(store: store, cloud: cloud)

        let remote = Profile(
            avatar: .flower,
            bestStars: 3,
            selectedCar: .bear,
            selectedTrack: .sunnyTown,
            tutorialSeen: true,
            trophySeen: false,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        cloud.simulateExternal(SaveData(version: 1, profiles: [remote], settings: .default))

        #expect(model.save.profiles[0]?.bestStars == 3)
        #expect(model.save.profiles[0]?.avatar == .flower)
        #expect(model.save.profiles[0]?.tutorialSeen == true)
        #expect(store.load().profiles[0]?.bestStars == 3)
        // The merged save is pushed once so both devices converge.
        #expect(cloud.stored?.profiles[0]?.bestStars == 3)
    }

    @Test func anOlderCloudSelectionNeverOverwritesANewerLocalOne() throws {
        let local = Profile(
            avatar: .star,
            bestStars: 1,
            selectedCar: .bunny,
            selectedTrack: .parkLoop,
            tutorialSeen: true,
            trophySeen: false,
            updatedAt: Date(timeIntervalSince1970: 300)
        )
        let store = InMemorySaveStore(raw: try SaveData(profiles: [local]).encoded())
        let cloud = FakeCloudSave(status: .available, stored: save(local))
        let model = makeModel(store: store, cloud: cloud, entitlement: .full)

        let remote = Profile(
            avatar: .moon,
            bestStars: 2,
            selectedCar: .fox,
            selectedTrack: .snowTown,
            tutorialSeen: false,
            trophySeen: false,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        cloud.simulateExternal(SaveData(version: 1, profiles: [remote], settings: .default))

        #expect(model.save.profiles[0]?.bestStars == 2)
        #expect(model.save.profiles[0]?.avatar == .star)
        #expect(model.save.profiles[0]?.selectedCar == .bunny)
        #expect(model.save.profiles[0]?.selectedTrack == .parkLoop)
    }

    @Test func anEchoOfTheMergedSaveDoesNotStartAFeedbackLoop() throws {
        let local = makeProfile(stars: 2)
        let store = InMemorySaveStore(raw: try SaveData(profiles: [local]).encoded())
        let cloud = FakeCloudSave(status: .available, stored: save(local))
        let model = makeModel(store: store, cloud: cloud)

        let remote = Profile(
            avatar: .flower,
            bestStars: 1,
            selectedCar: .bear,
            selectedTrack: .sunnyTown,
            tutorialSeen: false,
            trophySeen: false,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        cloud.simulateExternal(SaveData(version: 1, profiles: [remote], settings: .default))
        let afterFirstMerge = cloud.saveCount
        #expect(afterFirstMerge == 1)

        // The store reports our merged write back as an external change.
        cloud.simulateExternal(try #require(cloud.stored))

        #expect(cloud.saveCount == afterFirstMerge)
    }

    @Test func everyLocalMutationIsPushedToTheCloud() throws {
        let store = InMemorySaveStore()
        let cloud = FakeCloudSave(status: .available)
        let model = makeModel(store: store, cloud: cloud)

        model.createProfile(avatar: .star)
        let afterCreate = cloud.saveCount
        #expect(afterCreate > 0)

        model.markTutorialSeen()
        #expect(cloud.saveCount > afterCreate)
        #expect(cloud.stored?.profiles[0]?.tutorialSeen == true)
    }

    // MARK: - Helpers

    private func makeModel(
        store: InMemorySaveStore,
        cloud: FakeCloudSave,
        entitlement: Entitlement = .free
    ) -> AppModel {
        AppModel(
            store: store,
            storeService: FakeStoreService(entitlement: entitlement),
            cloud: cloud
        )
    }

    private func makeProfile(
        avatar: AvatarID = .star,
        stars: Int = 0
    ) -> Profile {
        Profile(
            avatar: avatar,
            bestStars: stars,
            selectedCar: .bear,
            selectedTrack: .sunnyTown,
            tutorialSeen: false,
            trophySeen: false,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
    }

    private func save(_ profile: Profile?) -> SaveData {
        SaveData(version: 1, profiles: [profile, nil, nil], settings: .default)
    }
}

/// A key-value store that never leaves the test process.
final class FakeCloudKeyValueStore: CloudKeyValueStoring {
    private var storage: [String: Any] = [:]

    func data(forKey key: String) -> Data? {
        storage[key] as? Data
    }

    func set(_ value: Any?, forKey key: String) {
        storage[key] = value
    }
}

/// A cloud save service for the app-wiring tests. `status` decides whether the
/// model talks to it at all, `stored` is the current payload and
/// `simulateExternal` stands in for another device's write.
@MainActor
final class FakeCloudSave: CloudSaveServicing, CloudSaveObserving {
    var status: CloudSaveStatus
    var stored: SaveData?
    /// Simulates a store whose first download has not happened, or is still in
    /// flight: loading returns nil even though a payload exists on the server.
    var loadReturnsNil = false
    var hasCompletedInitialSync = true
    var onExternalChange: ((SaveData?) -> Void)?
    private(set) var loadCount = 0
    private(set) var saved: [SaveData] = []

    init(
        status: CloudSaveStatus = .available,
        stored: SaveData? = nil,
        hasCompletedInitialSync: Bool = true
    ) {
        self.status = status
        self.stored = stored
        self.hasCompletedInitialSync = hasCompletedInitialSync
    }

    var saveCount: Int { saved.count }

    func load() -> SaveData? {
        loadCount += 1
        return loadReturnsNil ? nil : stored
    }

    func save(_ data: SaveData) {
        saved.append(data)
        stored = data
    }

    func simulateExternal(_ data: SaveData) {
        stored = data
        onExternalChange?(data)
    }

    /// The key-value store finished its first download with no payload.
    func simulateInitialSyncWithoutPayload() {
        stored = nil
        hasCompletedInitialSync = true
        onExternalChange?(nil)
    }
}
