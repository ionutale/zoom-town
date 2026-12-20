import Foundation
import StoreKit

/// The store contract the app talks to. The real implementation is StoreKit 2;
/// tests inject a deterministic fake so no network or App Store account is
/// needed to prove the gating and purchase flow.
@MainActor
protocol StoreServicing {
    var entitlement: Entitlement { get }
    func loadProduct() async throws -> Product
    func purchase() async throws -> Entitlement
    func restore() async throws -> Entitlement
}

/// A store that can re-read the current entitlement and announce a change.
/// `Transaction.updates` uses this to re-lock content after a refund without a
/// relaunch.
@MainActor
protocol EntitlementObserving: AnyObject {
    var onEntitlementChange: ((Entitlement) -> Void)? { get set }
    func refreshEntitlement() async -> Entitlement
}

/// The price the unlock sheet shows. Split from `Product` so tests can prove
/// the price path without constructing a StoreKit `Product`.
@MainActor
protocol FullGamePricing {
    func loadDisplayPrice() async throws -> String
}

enum StoreError: Error, Equatable {
    case productUnavailable
    case unverifiedTransaction
}

/// A verified transaction reduced to the only fields the entitlement rule
/// reads. Keeping StoreKit's types out of the seam lets a unit test prove the
/// revocation filter without an App Store account.
struct StoreTransaction: Equatable, Sendable {
    let productID: String
    let revocationDate: Date?
}

/// StoreKit 2 implementation of the one-time Full unlock.
///
/// The single non-consumable product is `com.aiu_media.zoomtown.full`. There is
/// no receipt server: the entitlement comes from `Transaction.currentEntitlements`,
/// purchases are finished locally, and `restore()` calls `AppStore.sync()`.
@MainActor
final class StoreService: StoreServicing, EntitlementObserving, FullGamePricing {
    /// The product id in App Store Connect and `ZoomTown.storekit`.
    static let productID = "com.aiu_media.zoomtown.full"

    /// The last entitlement we resolved. It makes the first frame after launch
    /// use the last known tier instead of briefly normalizing a paid save to
    /// the free tier. StoreKit remains authoritative and overwrites this.
    static let entitlementCacheKey = "zoomtown.entitlement"

    /// Reads the verified non-consumable transactions. Production walks
    /// `Transaction.currentEntitlements`; tests inject a fixed list.
    typealias TransactionReader = @MainActor () async -> [StoreTransaction]

    private let defaults: UserDefaults
    private let readTransactions: TransactionReader

    private(set) var entitlement: Entitlement
    var onEntitlementChange: ((Entitlement) -> Void)?

    /// The last known tier used for the first frame, before StoreKit answers.
    static func cachedEntitlement(in defaults: UserDefaults) -> Entitlement {
        Entitlement(
            rawValue: defaults.string(forKey: entitlementCacheKey) ?? ""
        ) ?? .free
    }

    init(
        defaults: UserDefaults = .standard,
        readTransactions: TransactionReader? = nil,
        observeUpdates: Bool = true
    ) {
        self.defaults = defaults
        self.readTransactions = readTransactions ?? Self.liveTransactions

        #if DEBUG
        // UI tests start from a clean free tier. The argument is never honoured
        // outside DEBUG and never part of a normal launch.
        if ProcessInfo.processInfo.arguments.contains("-reset-save") {
            defaults.removeObject(forKey: Self.entitlementCacheKey)
        }
        #endif

        entitlement = Self.cachedEntitlement(in: defaults)

        // Keep the entitlement current for Family Sharing purchases and
        // refunds that arrive while the app is running.
        if observeUpdates {
            Task { [weak self] in
                for await update in Transaction.updates {
                    guard let self else { return }
                    if case .verified(let transaction) = update {
                        await transaction.finish()
                    }
                    _ = await self.refreshEntitlement()
                }
            }
        }
    }

    /// The production transaction reader. Only verified transactions reach the
    /// entitlement rule; an unverified result is ignored, exactly like a
    /// missing purchase.
    static let liveTransactions: TransactionReader = {
        var transactions: [StoreTransaction] = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            transactions.append(
                StoreTransaction(
                    productID: transaction.productID,
                    revocationDate: transaction.revocationDate
                )
            )
        }
        return transactions
    }

    func loadProduct() async throws -> Product {
        let products = try await Product.products(for: [Self.productID])
        guard let product = products.first(where: { $0.id == Self.productID }) else {
            throw StoreError.productUnavailable
        }
        return product
    }

    func loadDisplayPrice() async throws -> String {
        try await loadProduct().displayPrice
    }

    func purchase() async throws -> Entitlement {
        let product = try await loadProduct()

        switch try await product.purchase() {
        case .success(let verification):
            guard case .verified(let transaction) = verification else {
                throw StoreError.unverifiedTransaction
            }
            await transaction.finish()
            // Read the authoritative entitlement after the purchase, but a
            // verified success owns the product even if the local
            // `currentEntitlements` view has not caught up yet.
            let refreshed = await refreshEntitlement()
            return refreshed == .full ? refreshed : publish(.full)

        case .userCancelled, .pending:
            // Ask to Buy and a cancelled sheet leave the tier unchanged.
            return entitlement

        @unknown default:
            return entitlement
        }
    }

    func restore() async throws -> Entitlement {
        try await AppStore.sync()
        return await refreshEntitlement()
    }

    /// Re-reads the non-consumable transaction and publishes any change.
    @discardableResult
    func refreshEntitlement() async -> Entitlement {
        let transactions = await readTransactions()
        return publish(Self.entitlement(from: transactions))
    }

    /// The entitlement rule: the exact product, verified and not revoked.
    static func entitlement(from transactions: [StoreTransaction]) -> Entitlement {
        transactions.contains {
            $0.productID == productID && $0.revocationDate == nil
        } ? .full : .free
    }

    private func publish(_ next: Entitlement) -> Entitlement {
        guard next != entitlement else { return entitlement }
        entitlement = next
        defaults.set(next.rawValue, forKey: Self.entitlementCacheKey)
        onEntitlementChange?(next)
        return next
    }
}
