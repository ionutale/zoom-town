import Foundation
import StoreKit
import Testing
@testable import ZoomTown

/// The Full unlock contract: the free tier is exactly Sunny Town and Bear, the
/// entitlement is live (purchase, restore, refund) and the trophy survives a
/// free-tier three-star run to appear once after the purchase.
@Suite @MainActor struct StoreGatingTests {
    @Test func freeTierCannotSelectLockedTrackOrCar() {
        #expect(canSelect(track: .snowTown, entitlement: .free) == false)
        #expect(canSelect(car: .cat, entitlement: .free) == false)
        #expect(canSelect(track: .snowTown, entitlement: .full) == true)
        #expect(canSelect(car: .cat, entitlement: .full) == true)
    }

    @Test func freeTierIsExactlySunnyTownAndBear() {
        #expect(availableTracks(for: .free) == [.sunnyTown])
        #expect(availableCars(for: .free) == [.bear])
        #expect(availableTracks(for: .full) == TrackID.allCases)
        #expect(availableCars(for: .full) == CarID.allCases)
    }

    /// The Task 10 follow-up: a full launch must not strip a paid selection
    /// while normalizing the save.
    @Test func fullLaunchKeepsPaidSelections() throws {
        let profile = makeProfile(
            stars: 1,
            car: .cat,
            track: .snowTown,
            trophySeen: true
        )
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let storeService = FakeStoreService(entitlement: .full)

        let model = AppModel(store: store, storeService: storeService)

        #expect(model.entitlement == .full)
        #expect(model.save.profiles[0]?.selectedCar == .cat)
        #expect(model.save.profiles[0]?.selectedTrack == .snowTown)
    }

    @Test func freeLaunchLocksSavedPaidSelectionsWithoutLosingStars() throws {
        let profile = makeProfile(
            stars: 3,
            car: .polarBear,
            track: .candyHills,
            trophySeen: false
        )
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let model = AppModel(store: store, storeService: FakeStoreService(entitlement: .free))

        #expect(model.entitlement == .free)
        #expect(model.save.profiles[0]?.selectedCar == .bear)
        #expect(model.save.profiles[0]?.selectedTrack == .sunnyTown)
        #expect(model.save.profiles[0]?.bestStars == 3)
    }

    @Test func refundRelocksPaidContentAndKeepsStars() throws {
        let profile = makeProfile(
            stars: 3,
            car: .cat,
            track: .snowTown,
            trophySeen: true
        )
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let storeService = FakeStoreService(entitlement: .full)
        let model = AppModel(store: store, storeService: storeService)
        #expect(model.save.profiles[0]?.selectedCar == .cat)

        storeService.setEntitlement(.free)

        #expect(model.entitlement == .free)
        #expect(model.save.profiles[0]?.selectedCar == .bear)
        #expect(model.save.profiles[0]?.selectedTrack == .sunnyTown)
        #expect(model.save.profiles[0]?.bestStars == 3)
        #expect(store.load().profiles[0]?.selectedCar == .bear)
        #expect(store.load().profiles[0]?.selectedTrack == .sunnyTown)
        #expect(store.load().profiles[0]?.bestStars == 3)
    }

    @Test func purchaseUnlocksWithoutRelaunchAndSurfacesTrophyOnce() async throws {
        let profile = makeProfile(stars: 3, trophySeen: false)
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let storeService = FakeStoreService(entitlement: .free)
        storeService.purchaseResult = .full
        let model = AppModel(store: store, storeService: storeService)
        model.selectProfile(slot: 0)
        #expect(model.pendingTrophy == false)

        await model.purchaseFullGame()

        #expect(model.entitlement == .full)
        #expect(model.pendingTrophy == true)
        #expect(model.save.profiles[0]?.trophySeen == true)
        #expect(store.load().profiles[0]?.trophySeen == true)

        model.selectCar(.cat)
        model.selectTrack(.snowTown)
        #expect(model.save.profiles[0]?.selectedCar == .cat)
        #expect(model.save.profiles[0]?.selectedTrack == .snowTown)

        model.dismissPendingTrophy()
        #expect(model.pendingTrophy == false)
        model.applyEntitlement(.full)
        #expect(model.pendingTrophy == false)
    }

    @Test func purchaseWithoutThreeStarsDoesNotSurfaceTheTrophy() async throws {
        let profile = makeProfile(stars: 2, trophySeen: false)
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let storeService = FakeStoreService(entitlement: .free)
        storeService.purchaseResult = .full
        let model = AppModel(store: store, storeService: storeService)
        model.selectProfile(slot: 0)

        await model.purchaseFullGame()

        #expect(model.entitlement == .full)
        #expect(model.pendingTrophy == false)
        #expect(model.save.profiles[0]?.trophySeen == false)
    }

    @Test func restoreUpdatesTheEntitlementAndPreservesProgress() async throws {
        let profile = makeProfile(stars: 3, trophySeen: true)
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let storeService = FakeStoreService(entitlement: .free)
        storeService.restoreResult = .full
        let model = AppModel(store: store, storeService: storeService)

        await model.restorePurchases()

        #expect(storeService.restoreCount == 1)
        #expect(model.entitlement == .full)
        #expect(model.save.profiles[0]?.bestStars == 3)
        #expect(model.save.profiles[0]?.trophySeen == true)
        #expect(model.storeMessage == nil)
    }

    @Test func restoreFailureLeavesTheEntitlementAndSaveAlone() async throws {
        let profile = makeProfile(stars: 2, car: .bear, track: .sunnyTown)
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let storeService = FakeStoreService(entitlement: .free)
        storeService.restoreError = StoreError.productUnavailable
        let model = AppModel(store: store, storeService: storeService)

        await model.restorePurchases()

        #expect(model.entitlement == .free)
        #expect(model.save.profiles[0] == profile)
        #expect(model.storeMessage != nil)
    }

    @Test func productLoadFailureIsGracefulAndRetryable() async {
        let storeService = FakeStoreService(entitlement: .free)
        storeService.priceError = StoreError.productUnavailable
        let model = AppModel(store: InMemorySaveStore(), storeService: storeService)

        await model.loadFullGameProduct()

        #expect(model.fullGamePrice == nil)
        #expect(model.fullGameLoadFailed == true)

        storeService.priceError = nil
        storeService.priceResult = "US$2.99"
        await model.loadFullGameProduct()

        #expect(model.fullGamePrice == "US$2.99")
        #expect(model.fullGameLoadFailed == false)
    }

    @Test func purchaseFailureLeavesTheTierUnlockedStateAlone() async {
        let storeService = FakeStoreService(entitlement: .free)
        storeService.purchaseError = StoreError.productUnavailable
        let model = AppModel(store: InMemorySaveStore(), storeService: storeService)

        await model.purchaseFullGame()

        #expect(model.entitlement == .free)
        #expect(model.storeMessage != nil)
    }

    @Test func startingARaceFallsBackWhenTheSelectedContentIsLocked() throws {
        let profile = makeProfile(car: .cat, track: .snowTown, trophySeen: true)
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let storeService = FakeStoreService(entitlement: .full)
        let model = AppModel(store: store, storeService: storeService)
        model.selectProfile(slot: 0)
        storeService.setEntitlement(.free)

        model.startRace()

        #expect(model.raceSession.track?.id == .sunnyTown)
        #expect(model.raceSession.carID == .bear)
    }

    /// The bundled StoreKit configuration must describe the same product the
    /// app asks for, including Family Sharing and the US base price.
    @Test func storeKitConfigurationMatchesTheFullUnlock() throws {
        let bundle = Bundle(for: StoreKitBundleLocator.self)
        let url = try #require(bundle.url(forResource: "ZoomTown", withExtension: "storekit"))
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        let json = try #require(object as? [String: Any])
        let products = try #require(json["products"] as? [[String: Any]])
        let product = try #require(products.first)

        #expect(product["productID"] as? String == StoreService.productID)
        #expect(product["type"] as? String == "NonConsumable")
        #expect(product["familyShareable"] as? Bool == true)
        #expect(product["displayPrice"] as? String == "2.99")
    }

    /// A manual Run with the StoreKit configuration can leave "full" in the
    /// simulator's entitlement cache. Tests inject their own free store, so
    /// that cached tier must not leak into the free-tier assertions.
    @Test func injectedFreeStoreWinsOverACachedFullTier() throws {
        let suite = "zoomtown.tests.entitlement.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set(Entitlement.full.rawValue, forKey: StoreService.entitlementCacheKey)
        #expect(StoreService.cachedEntitlement(in: defaults) == .full)

        let profile = makeProfile(stars: 2, car: .cat, track: .snowTown)
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let model = AppModel(
            store: store,
            storeService: FakeStoreService(entitlement: .free)
        )

        #expect(model.entitlement == .free)
        #expect(model.save.profiles[0]?.selectedCar == .bear)
        #expect(model.save.profiles[0]?.selectedTrack == .sunnyTown)
    }

    // MARK: - Helpers

    private func save(_ profile: Profile) -> SaveData {
        SaveData(
            profiles: [profile, nil, nil],
            settings: .default
        )
    }

    private func makeProfile(
        stars: Int = 0,
        car: CarID = .bear,
        track: TrackID = .sunnyTown,
        tutorialSeen: Bool = true,
        trophySeen: Bool = false
    ) -> Profile {
        Profile(
            avatar: .star,
            bestStars: stars,
            selectedCar: car,
            selectedTrack: track,
            tutorialSeen: tutorialSeen,
            trophySeen: trophySeen,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
    }
}

private final class StoreKitBundleLocator {}

/// A deterministic store for the gating tests. It can publish a new
/// entitlement the way `Transaction.updates` does on a refund.
@MainActor
final class FakeStoreService: StoreServicing, EntitlementObserving, FullGamePricing {
    private(set) var entitlement: Entitlement
    var onEntitlementChange: ((Entitlement) -> Void)?

    var purchaseResult: Entitlement?
    var restoreResult: Entitlement?
    var purchaseError: Error?
    var restoreError: Error?
    var priceResult: String?
    var priceError: Error?

    private(set) var purchaseCount = 0
    private(set) var restoreCount = 0

    init(entitlement: Entitlement = .free) {
        self.entitlement = entitlement
    }

    func setEntitlement(_ next: Entitlement) {
        entitlement = next
        onEntitlementChange?(next)
    }

    func loadProduct() async throws -> Product {
        throw StoreError.productUnavailable
    }

    func purchase() async throws -> Entitlement {
        purchaseCount += 1
        if let purchaseError { throw purchaseError }
        if let purchaseResult {
            entitlement = purchaseResult
            return purchaseResult
        }
        return entitlement
    }

    func restore() async throws -> Entitlement {
        restoreCount += 1
        if let restoreError { throw restoreError }
        if let restoreResult {
            entitlement = restoreResult
            return restoreResult
        }
        return entitlement
    }

    func refreshEntitlement() async -> Entitlement {
        onEntitlementChange?(entitlement)
        return entitlement
    }

    func loadDisplayPrice() async throws -> String {
        if let priceError { throw priceError }
        return priceResult ?? "US$2.99"
    }
}
