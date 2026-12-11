import Foundation
import Testing
@testable import ZoomTown

/// The live `StoreService` rules that do not need Apple's servers: the local
/// last-known cache, revocation filtering and one publish per actual change.
/// `StoreKitLiveTests` drives the real product, purchase, restore and refund.
@Suite @MainActor struct StoreServiceTests {
    @Test func cachedEntitlementMapsOnlyKnownTiers() throws {
        let suite = "zoomtown.tests.store.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(StoreService.cachedEntitlement(in: defaults) == .free)

        defaults.set(Entitlement.full.rawValue, forKey: StoreService.entitlementCacheKey)
        #expect(StoreService.cachedEntitlement(in: defaults) == .full)

        defaults.set(Entitlement.free.rawValue, forKey: StoreService.entitlementCacheKey)
        #expect(StoreService.cachedEntitlement(in: defaults) == .free)

        defaults.set("bogus", forKey: StoreService.entitlementCacheKey)
        #expect(StoreService.cachedEntitlement(in: defaults) == .free)
    }

    @Test func initialEntitlementUsesTheCache() throws {
        let suite = "zoomtown.tests.store.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Entitlement.full.rawValue, forKey: StoreService.entitlementCacheKey)

        let service = StoreService(defaults: defaults, observeUpdates: false)

        #expect(service.entitlement == .full)
    }

    @Test func revokedAndForeignTransactionsDoNotGrantTheUnlock() {
        let now = Date()
        let id = StoreService.productID

        #expect(
            StoreService.entitlement(from: [
                StoreTransaction(productID: id, revocationDate: now)
            ]) == .free
        )
        #expect(
            StoreService.entitlement(from: [
                StoreTransaction(productID: "com.example.other", revocationDate: nil)
            ]) == .free
        )
        #expect(
            StoreService.entitlement(from: [
                StoreTransaction(productID: id, revocationDate: now),
                StoreTransaction(productID: id, revocationDate: nil)
            ]) == .full
        )
        #expect(StoreService.entitlement(from: []) == .free)
    }

    @Test func refreshPublishesOnceAndIgnoresItsOwnEcho() async throws {
        let suite = "zoomtown.tests.store.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let transactions = TransactionBox()
        let service = StoreService(
            defaults: defaults,
            readTransactions: { transactions.values },
            observeUpdates: false
        )
        var changes: [Entitlement] = []
        service.onEntitlementChange = { changes.append($0) }

        transactions.values = [
            StoreTransaction(productID: StoreService.productID, revocationDate: nil)
        ]

        let first = await service.refreshEntitlement()
        #expect(first == .full)
        #expect(service.entitlement == .full)
        #expect(defaults.string(forKey: StoreService.entitlementCacheKey) == "full")
        #expect(changes == [.full])

        // A second identical read is an echo, not a new grant.
        let second = await service.refreshEntitlement()
        #expect(second == .full)
        #expect(changes == [.full])

        transactions.values = [
            StoreTransaction(productID: StoreService.productID, revocationDate: Date())
        ]
        let refunded = await service.refreshEntitlement()
        #expect(refunded == .free)
        #expect(defaults.string(forKey: StoreService.entitlementCacheKey) == "free")
        #expect(changes == [.full, .free])
    }
}

/// The injected reader runs on the main actor; the test mutates the list
/// between reads to simulate a refund or a second device.
@MainActor
private final class TransactionBox {
    var values: [StoreTransaction] = []
}
