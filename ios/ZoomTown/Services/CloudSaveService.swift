import Foundation

/// The resolved iCloud state shown to a parent in Settings. It never gates
/// play: the local save is the source of truth in every case.
enum CloudSaveStatus: Equatable, Sendable {
    /// Signed in and syncing.
    case available
    /// Signed in, but iCloud is not syncing right now (quota or a transient
    /// restriction). The game keeps using the local save.
    case unavailable
    /// No Apple Account or iCloud is turned off. Progress stays on this iPhone.
    case off
}

/// The cloud side of progress sync. Only the three profiles travel; device
/// settings never do.
@MainActor
protocol CloudSaveServicing: AnyObject {
    /// The last payload written by any device, or nil when there is none or it
    /// is unreadable. A corrupt cloud payload is treated like a missing one.
    func load() -> SaveData?
    /// Writes the whole save. A failure is silent: the local save already has
    /// it and the next sync tries again.
    func save(_ data: SaveData)
}

/// The extra signals the app needs to show a status row and to merge another
/// device's write. Kept separate so a test double can implement only the two
/// store methods it needs.
@MainActor
protocol CloudSaveObserving: AnyObject {
    var status: CloudSaveStatus { get }
    /// True once the key-value store has completed its first download. Before
    /// that, a nil payload means "not downloaded yet", not "no save anywhere".
    var hasCompletedInitialSync: Bool { get }
    /// Called when another device changes the shared payload. A nil save means
    /// the first download finished with no payload at all.
    var onExternalChange: ((SaveData?) -> Void)? { get set }
}

/// The key-value store calls behind `CloudSaveService`. Tests inject a
/// dictionary so no test touches iCloud.
protocol CloudKeyValueStoring: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ value: Any?, forKey key: String)
}

extension NSUbiquitousKeyValueStore: CloudKeyValueStoring {}

/// `NSUbiquitousKeyValueStore`-backed progress sync.
///
/// Local-first: the caller has already written the local save before this
/// service is asked to write the cloud. A missing account, a corrupt payload
/// or a quota failure simply leaves the local save in charge.
@MainActor
final class CloudSaveService: CloudSaveServicing, CloudSaveObserving {
    /// The one key in the iCloud key-value store.
    static let key = "zoomtown.save.v1"

    private let store: CloudKeyValueStoring
    private let availability: () -> Bool
    private var isBlocked = false
    private var lastSaved: SaveData?
    private var observerToken: NotificationToken?

    /// False until the store has produced a payload or reported its first
    /// download. While false, AppModel refuses to publish a local save: on a
    /// reinstall that local save is empty and the cloud payload may still be
    /// downloading.
    private(set) var hasCompletedInitialSync: Bool

    var onExternalChange: ((SaveData?) -> Void)?

    var status: CloudSaveStatus {
        guard availability() else { return .off }
        return isBlocked ? .unavailable : .available
    }

    init(
        kvStore: CloudKeyValueStoring? = nil,
        notificationCenter: NotificationCenter = .default,
        availability: @escaping () -> Bool = {
            FileManager.default.ubiquityIdentityToken != nil
        }
    ) {
        let resolvedStore = kvStore ?? NSUbiquitousKeyValueStore.default
        store = resolvedStore
        self.availability = availability
        // A cached payload is already in hand even before the server answers.
        hasCompletedInitialSync = resolvedStore.data(forKey: Self.key) != nil

        let token = notificationCenter.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            // Only the reason is Sendable; the notification itself stays here.
            let reason = notification
                .userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int
            Task { @MainActor [weak self] in
                self?.handleExternalChange(reason: reason)
            }
        }
        observerToken = NotificationToken(center: notificationCenter, token: token)
    }

    func load() -> SaveData? {
        guard let raw = store.data(forKey: Self.key) else { return nil }
        hasCompletedInitialSync = true
        return try? SaveData.decode(from: raw)
    }

    func save(_ data: SaveData) {
        let normalized = Self.normalizedSlots(data)
        guard let encoded = try? normalized.encoded() else { return }
        lastSaved = normalized
        store.set(encoded, forKey: Self.key)
    }

    /// The cloud payload always carries exactly three slots and default device
    /// settings. Settings never leave the device; the merge only reads the
    /// profiles.
    private static func normalizedSlots(_ data: SaveData) -> SaveData {
        var copy = data
        if copy.profiles.count > 3 {
            copy.profiles = Array(copy.profiles.prefix(3))
        }
        while copy.profiles.count < 3 {
            copy.profiles.append(nil)
        }
        copy.settings = .default
        return copy
    }

    /// Handles the key-value store's external-change notification. An echo of
    /// our own write is ignored so the app cannot start a save/merge loop.
    func handleExternalChange(reason: Int?) {
        if reason == NSUbiquitousKeyValueStoreQuotaViolationChange {
            isBlocked = true
        } else {
            isBlocked = false
            if reason == NSUbiquitousKeyValueStoreAccountChange {
                // A different account starts downloading from scratch.
                hasCompletedInitialSync = false
            } else if reason != nil {
                hasCompletedInitialSync = true
            }
        }

        guard status == .available else { return }

        guard let remote = load() else {
            // The first download can finish with nothing in it. Only then is it
            // safe for the app to publish a local save of its own.
            if hasCompletedInitialSync {
                onExternalChange?(nil)
            }
            return
        }

        guard remote != lastSaved else { return }
        onExternalChange?(remote)
    }
}

/// Removes its notification observer when the service goes away, keeping the
/// cleanup out of the main-actor `deinit`.
private final class NotificationToken: @unchecked Sendable {
    private let center: NotificationCenter
    private let token: NSObjectProtocol

    init(center: NotificationCenter, token: NSObjectProtocol) {
        self.center = center
        self.token = token
    }

    deinit {
        center.removeObserver(token)
    }
}

// MARK: - Merge

/// Merges the local save with the cloud save, slot by slot.
///
/// - Best stars win; tutorial and trophy flags are ORed.
/// - Avatar and the current car/track come from the profile with the newer
///   `updatedAt`, so an older cloud payload can never replace a newer local
///   selection.
/// - A nil slot on one side takes the other side; both nil stays nil.
/// - Exactly three slots are returned, padding and truncating like the save
///   decoder.
/// - Settings always stay local.
func merge(local: SaveData, cloud: SaveData) -> SaveData {
    var profiles: [Profile?] = []
    for index in 0..<3 {
        let localProfile = local.profiles.indices.contains(index) ? local.profiles[index] : nil
        let cloudProfile = cloud.profiles.indices.contains(index) ? cloud.profiles[index] : nil

        switch (localProfile, cloudProfile) {
        case let (local?, cloud?):
            profiles.append(merge(local: local, cloud: cloud))
        case let (local?, nil):
            profiles.append(local)
        case let (nil, cloud?):
            profiles.append(cloud)
        case (nil, nil):
            profiles.append(nil)
        }
    }

    return SaveData(
        version: max(local.version, cloud.version),
        profiles: profiles,
        settings: local.settings
    )
}

/// The per-profile half of the merge policy.
func merge(local: Profile, cloud: Profile) -> Profile {
    // A tie means the same edit; the cloud profile is already the published
    // one, so it wins without losing anything.
    let newer = cloud.updatedAt >= local.updatedAt ? cloud : local
    return Profile(
        avatar: newer.avatar,
        bestStars: min(3, max(0, max(local.bestStars, cloud.bestStars))),
        selectedCar: newer.selectedCar,
        selectedTrack: newer.selectedTrack,
        tutorialSeen: local.tutorialSeen || cloud.tutorialSeen,
        trophySeen: local.trophySeen || cloud.trophySeen,
        updatedAt: max(local.updatedAt, cloud.updatedAt)
    )
}
