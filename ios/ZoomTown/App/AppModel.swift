import Foundation
import Observation

/// The app-level state: the persisted save, the active profile and the route.
///
/// Screens read and write through the model; only the model touches the save
/// store. A race finishes through `finishRace()` so the result and the profile
/// are written together, in one place.
@MainActor
@Observable
final class AppModel {
    var route: AppRoute

    /// The decoded three-slot save. Every mutation is persisted immediately so
    /// a child can close the app at any moment without losing stars.
    var save: SaveData

    /// The profile slot the current garage/race flow belongs to.
    var activeSlot: Int?

    /// Where the settings screen returns to. Settings is reachable from the
    /// profile picker and the garage, and it must not strand the child.
    var settingsReturn: AppRoute = .profiles

    /// The race the `.race` route shows. The garage starts it; results and
    /// restart reuse the same session instance.
    var raceSession = RaceSession()

    /// The live Full-unlock state. StoreKit resolves it at launch, after a
    /// purchase or restore, and on a transaction update such as a refund.
    private(set) var entitlement: Entitlement

    /// The parent-facing unlock sheet. The garage card, a locked car or track,
    /// and Settings open it; the results screen never does.
    var showFullGame = false

    /// The localized price from StoreKit's `displayPrice`, never a hardcoded
    /// amount. Nil until the product loads or when the load failed.
    var fullGamePrice: String?
    var fullGameLoadFailed = false
    var storeBusy = false
    var storeMessage: String?

    /// A free-tier three-star trophy waiting to be shown once after purchase.
    var pendingTrophy = false

    /// The standard Game Center dashboard, opened from Settings. It is Apple's
    /// own screen; the app has no leaderboard or achievement UI of its own.
    var showGameCenter = false

    /// The last resolved Game Center sign-in state. Authentication is silent
    /// and optional, so this starts false and updates after a launch or a
    /// Settings attempt without ever blocking play.
    private(set) var gameCenterAuthenticated: Bool

    /// The last resolved iCloud state for the parent-facing Settings row. The
    /// game is fully playable in every case.
    private(set) var cloudStatus: CloudSaveStatus

    /// The single audio engine for the whole app. Screens route events through
    /// it and the persisted settings are applied here, so mute and levels
    /// survive a relaunch and the app stays playable with sound off.
    @ObservationIgnored let audio: AudioEngine

    /// Achievements and the best-stars leaderboard. Optional: a signed-out
    /// child plays exactly the same game.
    @ObservationIgnored let gameCenter: GameCenterServicing

    /// Progress sync through iCloud. Optional: the local save is the source of
    /// truth and the game never waits for the cloud.
    @ObservationIgnored let cloud: CloudSaveServicing

    /// The last merged, un-normalized save. Entitlement fallbacks never reach
    /// this copy, so a free device cannot publish `.bear`/`.sunnyTown` over a
    /// paid selection owned by another device.
    private var cloudMirror: SaveData?

    /// The local save as it was at the previous write. Comparing it with the
    /// current save tells a user selection change apart from an entitlement
    /// fallback, which must not travel to iCloud.
    private var lastPersistedLocal: SaveData = .default

    @ObservationIgnored private let store: SaveStoring
    @ObservationIgnored private let storeService: StoreServicing

    /// Settings live on this device only, so their writes are debounced rather
    /// than hitting the disk (and the cloud) on every slider tick.
    @ObservationIgnored private var settingsPersistTask: Task<Void, Never>?
    @ObservationIgnored private var settingsDirty = false
    private static let settingsDebounceMilliseconds = 350

    /// Set only by the DEBUG demo launch arguments. Both stay false in
    /// Release, where `DemoLaunch` does not even compile.
    @ObservationIgnored private var demoMode = false
    @ObservationIgnored private var demoUnlock = false

    init(
        route: AppRoute? = nil,
        store: SaveStoring? = nil,
        storeService: StoreServicing? = nil,
        audio: AudioEngine? = nil,
        gameCenter: GameCenterServicing? = nil,
        cloud: CloudSaveServicing? = nil
    ) {
        let resolvedStore = store ?? FileSaveStore()
        let resolvedStoreService = storeService ?? StoreService()
        let resolvedAudio = audio ?? AudioEngine()
        let resolvedGameCenter = gameCenter ?? GameCenterService()
        let resolvedCloud = cloud ?? CloudSaveService()
        #if DEBUG
        // The UI suite and screenshot script use these deterministic seeds.
        // Nothing here exists in Release.
        let demo = DemoLaunch(arguments: ProcessInfo.processInfo.arguments)
        #endif
        let initialEntitlement: Entitlement
        #if DEBUG
        initialEntitlement = demo?.fullUnlock == true
            ? .full
            : resolvedStoreService.entitlement
        #else
        initialEntitlement = resolvedStoreService.entitlement
        #endif
        self.store = resolvedStore
        self.storeService = resolvedStoreService
        self.entitlement = initialEntitlement
        self.audio = resolvedAudio
        self.gameCenter = resolvedGameCenter
        self.cloud = resolvedCloud
        self.gameCenterAuthenticated = resolvedGameCenter.isAuthenticated
        self.cloudStatus = (resolvedCloud as? CloudSaveObserving)?.status ?? .off

        #if DEBUG
        if let demo {
            demoMode = true
            demoUnlock = demo.fullUnlock
        }
        #endif

        #if DEBUG
        // UI tests start from the empty three-slot save. The argument is only
        // honoured in DEBUG and is never part of a normal launch.
        if ProcessInfo.processInfo.arguments.contains("-reset-save"),
           let fileStore = resolvedStore as? FileSaveStore {
            try? FileManager.default.removeItem(at: fileStore.fileURL)
        }
        #endif

        var loaded = resolvedStore.load()
        // A save written by a paid build can hold a locked car or track. The
        // live entitlement decides what to keep: a full launch preserves the
        // paid selection, the free tier falls back to Bear and Sunny Town.
        for index in loaded.profiles.indices {
            if let profile = loaded.profiles[index] {
                loaded.profiles[index] = normalize(profile, entitlement: initialEntitlement)
            }
        }
        #if DEBUG
        // Seeds are applied after the reset and the entitlement fallback, and
        // are written straight back so a relaunch sees the same child.
        if let demo {
            let seeded = demo.apply(to: loaded)
            if seeded != loaded {
                loaded = seeded
                resolvedStore.save(loaded)
            }
        }
        #endif
        self.save = loaded
        self.lastPersistedLocal = loaded
        self.activeSlot = nil
        resolvedAudio.apply(settings: loaded.settings)

        let resolvedRoute: AppRoute
        var demoStart: (track: TrackID, car: CarID)?
        if let route {
            resolvedRoute = route
        } else {
            #if DEBUG
            if let demo, demo.usesDemoRoute {
                resolvedRoute = demo.route ?? .profiles
                demoStart = demo.race
            } else {
                // The race screen can be exercised without a profile.
                // `-race-demo-track <id>` opens any circuit and `-race-demo-car <id>`
                // picks any driver, so the manual Snow Town check runs
                // `-race-demo-track snow-town -race-demo-car polar-bear`.
                // `-race-demo` stays the Sunny Town route with Bear.
                let arguments = ProcessInfo.processInfo.arguments
                let demoCar = arguments
                    .firstIndex(of: "-race-demo-car")
                    .flatMap { index in
                        index + 1 < arguments.count
                            ? CarID(demoArgument: arguments[index + 1])
                            : nil
                    } ?? .bear
                if let index = arguments.firstIndex(of: "-race-demo-track"),
                   index + 1 < arguments.count,
                   let id = TrackID(demoArgument: arguments[index + 1]) {
                    demoStart = (id, demoCar)
                } else if arguments.contains("-race-demo") {
                    demoStart = (.sunnyTown, demoCar)
                }
                resolvedRoute = demoStart == nil ? .profiles : .race
            }
            #else
            resolvedRoute = .profiles
            #endif
        }
        self.route = resolvedRoute

        #if DEBUG
        // A demo garage or race belongs to the seeded Star child. Results and
        // the trophy are recorded into that same slot.
        if demo?.route == .garage || demo?.route == .race {
            activeSlot = 0
        }
        #endif

        if let demoStart {
            #if DEBUG
            if demo?.seed != nil {
                activeSlot = 0
            }
            #endif
            raceSession.start(
                track: TrackCatalog.def(for: demoStart.track),
                car: demoStart.car
            )
            #if DEBUG
            if let charges = demo?.boostCharges {
                raceSession.grantBoostForDemo(charges)
            }
            if let finish = demo?.finishBalloons {
                raceSession.finishForDemo(balloons: finish)
            }
            #endif
        }

        // iCloud merges before the first frame so a second device never shows
        // stale stars for a frame. When there is no payload yet this publishes
        // the local save; when there is no account it does nothing.
        if let observingCloud = resolvedCloud as? CloudSaveObserving {
            observingCloud.onExternalChange = { [weak self] remote in
                self?.cloudDidChange(remote)
            }
        }
        syncCloud()

        if let observing = resolvedStoreService as? EntitlementObserving {
            observing.onEntitlementChange = { [weak self] updated in
                self?.applyEntitlement(updated)
            }
            // StoreKit is the source of truth. The cached tier only keeps the
            // first frame correct while this launch read resolves.
            Task { [weak self] in
                let resolved = await observing.refreshEntitlement()
                self?.applyEntitlement(resolved)
            }
        }
    }

    /// True only while a DEBUG demo launch is running. Release always returns
    /// false, so the demo scroll affordance is inert in a shipped app.
    var isDemoLaunch: Bool {
        #if DEBUG
        demoMode
        #else
        false
        #endif
    }

    // MARK: - Profile and garage

    /// The profile the garage and race screens read. Nil on the picker.
    var activeProfile: Profile? {
        guard let activeSlot,
              save.profiles.indices.contains(activeSlot)
        else { return nil }
        return save.profiles[activeSlot]
    }

    var settings: Settings { save.settings }

    /// Creates a profile in the slot that owns `avatar`, or selects it when the
    /// slot already has a child. The three shapes are the three slots, exactly
    /// like the web picker.
    func createProfile(avatar: AvatarID) {
        let slot = AvatarID.allCases.firstIndex(of: avatar) ?? 0
        guard save.profiles.indices.contains(slot) else { return }

        if save.profiles[slot] != nil {
            activeSlot = slot
            surfacePendingTrophyIfNeeded()
            route = .garage
            return
        }

        save.profiles[slot] = Profile(
            avatar: avatar,
            bestStars: 0,
            selectedCar: .bear,
            selectedTrack: .sunnyTown,
            tutorialSeen: false,
            trophySeen: false,
            updatedAt: Date()
        )
        activeSlot = slot
        persist()
        surfacePendingTrophyIfNeeded()
        route = .garage
    }

    /// Opens an existing profile. An empty slot is ignored; the picker calls
    /// `createProfile(avatar:)` for that case instead.
    func selectProfile(slot: Int) {
        guard save.profiles.indices.contains(slot),
              save.profiles[slot] != nil
        else { return }
        activeSlot = slot
        surfacePendingTrophyIfNeeded()
        route = .garage
    }

    func selectCar(_ id: CarID) {
        guard canSelect(car: id, entitlement: entitlement) else { return }
        updateActiveProfile { $0.selectedCar = id }
    }

    func selectTrack(_ id: TrackID) {
        guard canSelect(track: id, entitlement: entitlement) else { return }
        updateActiveProfile { $0.selectedTrack = id }
    }

    func markTutorialSeen() {
        guard let slot = activeSlot,
              save.profiles.indices.contains(slot),
              var profile = save.profiles[slot],
              !profile.tutorialSeen
        else { return }
        profile.tutorialSeen = true
        profile.updatedAt = Date()
        save.profiles[slot] = profile
        persist()
    }

    /// Clears one slot. The other two children keep their stars. The settings
    /// screen stays open so the row can show the slot is now empty.
    func resetProfile(slot: Int) {
        guard save.profiles.indices.contains(slot) else { return }
        save.profiles[slot] = nil
        if activeSlot == slot {
            activeSlot = nil
        }
        persist()
    }

    // MARK: - Settings

    /// Changes a device setting now and schedules one save. A continuous
    /// slider drag calls this on every tick; the debounce coalesces the run
    /// into a single local write. Settings are local-only, so no cloud publish
    /// is scheduled.
    func updateSettings(_ change: (inout Settings) -> Void) {
        let previous = save.settings
        change(&save.settings)
        guard save.settings != previous else { return }
        audio.apply(settings: save.settings)
        scheduleSettingsPersist()
    }

    func setSound(_ sound: Bool) {
        guard save.settings.sound != sound else { return }
        save.settings.sound = sound
        audio.setMuted(!sound)
        scheduleSettingsPersist()
    }

    /// Flushes a pending settings write. Called when Settings closes, when the
    /// app leaves the foreground and by tests.
    func commitSettings() {
        settingsPersistTask?.cancel()
        settingsPersistTask = nil
        guard settingsDirty else { return }
        settingsDirty = false
        persist(publishingToCloud: false)
    }

    private func scheduleSettingsPersist() {
        settingsDirty = true
        settingsPersistTask?.cancel()
        settingsPersistTask = Task { [weak self] in
            try? await Task.sleep(
                for: .milliseconds(Self.settingsDebounceMilliseconds)
            )
            guard let self, !Task.isCancelled else { return }
            self.commitSettings()
        }
    }

    func openSettings(returnTo: AppRoute) {
        settingsReturn = returnTo
        route = .settings
    }

    func closeSettings() {
        commitSettings()
        route = settingsReturn
    }

    // MARK: - Race

    /// Starts the selected circuit with the selected car. If the live
    /// entitlement no longer owns that selection (a refund, or a launch that
    /// has not resolved yet), the free tier starts instead of leaking paid
    /// content into a race.
    func startRace() {
        guard let profile = activeProfile else { return }
        let selection = raceSelection(for: profile)
        raceSession.start(
            track: TrackCatalog.def(for: selection.track),
            car: selection.car
        )
        route = .race
    }

    /// Re-runs the same circuit and car without leaving the race screen.
    func restartRace() {
        guard let profile = activeProfile else { return }
        let selection = raceSelection(for: profile)
        raceSession.start(
            track: TrackCatalog.def(for: selection.track),
            car: selection.car
        )
    }

    private func raceSelection(for profile: Profile) -> (track: TrackID, car: CarID) {
        let track = canSelect(track: profile.selectedTrack, entitlement: entitlement)
            ? profile.selectedTrack
            : .sunnyTown
        let car = canSelect(car: profile.selectedCar, entitlement: entitlement)
            ? profile.selectedCar
            : .bear
        return (track, car)
    }

    /// Records a finished race into the active profile and persists the save.
    /// The returned result is what the results screen shows.
    @discardableResult
    func finishRace() -> RaceResult? {
        guard let slot = activeSlot else { return nil }
        // A profile with no best stars has never finished a race: every result
        // awards at least one star. Read it before recording so the first-race
        // badge is not lost.
        let isFirstRace = activeProfile?.bestStars == 0

        let (result, updated) = raceSession.finish(
            save: save,
            slot: slot,
            entitlement: entitlement
        )
        save = updated
        persist()

        if result.recorded {
            reportGameCenter(result, isFirstRace: isFirstRace)
        }
        return result
    }

    /// Reports the race's badges and the profile's best stars. Failures only
    /// queue; they never alter the save or the results screen.
    private func reportGameCenter(_ result: RaceResult, isFirstRace: Bool) {
        guard let track = raceSession.track?.id else { return }
        let events = RaceEvents(
            balloons: result.balloons,
            track: track,
            car: raceSession.carID,
            stars: result.stars,
            trophy: result.trophy,
            isFirstRace: isFirstRace
        )
        for achievement in events.achievements {
            gameCenter.report(achievement)
        }
        if let profile = activeProfile {
            gameCenter.submit(bestStars: profile.bestStars)
        }
    }

    // MARK: - Game Center

    /// The Settings Game Center row. It never awaits authentication: when
    /// GameKit has already offered a sign-in controller it is presented at
    /// once, otherwise Apple's dashboard opens immediately. The status refresh
    /// runs afterwards, so a stalled GameKit callback cannot strand the tap.
    func openGameCenter() {
        if !gameCenter.isAuthenticated, gameCenter.signInController != nil {
            gameCenter.presentSignIn()
        } else {
            showGameCenter = true
        }

        Task { [weak self] in
            await self?.startGameCenter()
        }
    }

    /// Silent authentication, queue flush and the active profile's best-stars
    /// submission. RootView calls it at launch and Settings calls it after an
    /// explicit Game Center tap. The game is already playable; nothing waits.
    func startGameCenter() async {
        await gameCenter.authenticate()
        gameCenterAuthenticated = gameCenter.isAuthenticated
        if gameCenterAuthenticated, let profile = activeProfile {
            gameCenter.submit(bestStars: profile.bestStars)
        }
    }

    func goHome() {
        route = .garage
    }

    /// The race screen's callbacks, built fresh each time it appears.
    var raceFlow: RaceFlow {
        RaceFlow(
            advancedDriving: save.settings.advancedDriving,
            reducedMotion: save.settings.reducedMotion,
            sound: save.settings.sound,
            lang: save.settings.lang,
            audio: audio,
            finish: { [weak self] in self?.finishRace() },
            restart: { [weak self] in self?.restartRace() },
            home: { [weak self] in self?.goHome() },
            markTutorialSeen: { [weak self] in self?.markTutorialSeen() },
            setSound: { [weak self] sound in self?.setSound(sound) }
        )
    }

    // MARK: - StoreKit

    /// Loads the one product and keeps its localized price for the sheet. The
    /// failure is retryable and leaves the game fully playable.
    func loadFullGameProduct() async {
        guard fullGamePrice == nil else { return }
        fullGameLoadFailed = false

        do {
            if let pricing = storeService as? FullGamePricing {
                fullGamePrice = try await pricing.loadDisplayPrice()
            } else {
                fullGamePrice = try await storeService.loadProduct().displayPrice
            }
        } catch {
            fullGamePrice = nil
            fullGameLoadFailed = true
        }
    }

    func purchaseFullGame() async {
        guard !storeBusy else { return }
        storeBusy = true
        storeMessage = nil
        defer { storeBusy = false }

        do {
            let updated = try await storeService.purchase()
            applyEntitlement(updated)
            if updated == .full {
                showFullGame = false
            }
        } catch {
            storeMessage = L10n.key(.storeError, lang: settings.lang)
        }
    }

    func restorePurchases() async {
        guard !storeBusy else { return }
        storeBusy = true
        storeMessage = nil
        defer { storeBusy = false }

        do {
            let updated = try await storeService.restore()
            applyEntitlement(updated)
            if updated == .full {
                showFullGame = false
            } else {
                storeMessage = L10n.key(.noPurchase, lang: settings.lang)
            }
        } catch {
            storeMessage = L10n.key(.restoreError, lang: settings.lang)
        }
    }

    /// Re-reads StoreKit. The root view calls this when the app becomes active
    /// so a refund or a Family Sharing purchase settles without a relaunch.
    func refreshEntitlement() async {
        if demoUnlock { return }
        guard let observing = storeService as? EntitlementObserving else { return }
        let updated = await observing.refreshEntitlement()
        applyEntitlement(updated)
    }

    /// Applies a resolved entitlement to the save. Stars and flags survive a
    /// downgrade; only the selected car and track fall back to the free tier.
    func applyEntitlement(_ next: Entitlement) {
        // The demo entitlement is a DEBUG-only session view. StoreKit must
        // never re-lock content in the middle of a test or screenshot run.
        if demoUnlock { return }

        guard next != entitlement else {
            if next == .full {
                surfacePendingTrophyIfNeeded()
            }
            return
        }

        entitlement = next

        var updated = save
        var changed = false
        for index in updated.profiles.indices {
            guard let profile = updated.profiles[index] else { continue }
            let normalized = normalize(profile, entitlement: next)
            if normalized != profile {
                updated.profiles[index] = normalized
                changed = true
            }
        }
        if changed {
            save = updated
            // Entitlement normalization is not a user selection: write the
            // local fallback but leave the cloud mirror alone.
            store.save(save)
            lastPersistedLocal = save
        }

        if next == .full {
            surfacePendingTrophyIfNeeded()
        }

        // Re-merge after the tier settles so a paid selection from another
        // device comes back before anything is published.
        syncCloud()
    }

    /// A free-tier child can reach three stars before buying. The trophy is
    /// persisted as seen when it is surfaced, exactly once per profile.
    func surfacePendingTrophyIfNeeded() {
        guard entitlement == .full,
              let slot = activeSlot,
              save.profiles.indices.contains(slot),
              var profile = save.profiles[slot],
              profile.bestStars >= 3,
              !profile.trophySeen
        else { return }

        profile.trophySeen = true
        profile.updatedAt = Date()
        save.profiles[slot] = profile
        persist()
        pendingTrophy = true
        // The trophy is "seen" here as well as after a race, so report the
        // badge at the moment it is surfaced. The service dedupes, and a
        // signed-out child's badge is queued like any other.
        gameCenter.report(.trophy)
    }

    func dismissPendingTrophy() {
        pendingTrophy = false
    }

    // MARK: - iCloud

    /// Reads the cloud save and merges it into the local one. Called at launch
    /// and on every foreground; also after another device writes the shared
    /// payload. When the cloud is unavailable the local save is untouched.
    func syncCloud() {
        // A demo launch is a deterministic local session; a possibly stale
        // iCloud payload must not replace the seeded save.
        if demoMode { return }

        refreshCloudStatus()
        guard cloudStatus == .available else { return }

        guard let remote = cloud.load() else {
            // A nil payload only means "publish" after the store has finished
            // its first download. Otherwise this is a reinstall whose cloud
            // profiles are still arriving.
            publishCloudIfSafe()
            return
        }
        mergeCloud(remote)
    }

    /// The key-value store reported another device's write, or its first
    /// download finishing with no payload at all.
    private func cloudDidChange(_ remote: SaveData?) {
        refreshCloudStatus()
        guard cloudStatus == .available else { return }

        if let remote {
            mergeCloud(remote)
        } else {
            publishCloudIfSafe()
        }
    }

    /// Merges a cloud payload, slot by slot, and converges the two sides.
    ///
    /// The local save is written first. The cloud is only written back when
    /// the merge learned progress the payload did not have; that guard is what
    /// keeps our own external-change echo from starting a feedback loop.
    private func mergeCloud(_ remote: SaveData) {
        refreshCloudStatus()
        guard cloudStatus == .available else { return }

        let merged = merge(local: save, cloud: remote)
        // Keep the un-normalized merge. This is the only representation that
        // may be published, so a paid selection survives an entitlement
        // fallback on this device.
        cloudMirror = merged

        var normalized = merged
        for index in normalized.profiles.indices {
            if let profile = normalized.profiles[index] {
                normalized.profiles[index] = normalize(profile, entitlement: entitlement)
            }
        }

        if normalized != save {
            save = normalized
            store.save(save)
        }
        lastPersistedLocal = save

        if merged != remote, hasProfiles(merged) {
            cloud.save(merged)
        }
    }

    /// Publishes the local save when there is no cloud payload and the store
    /// has finished its first download. An empty local save is never published:
    /// on a reinstall it would erase the profiles still downloading.
    private func publishCloudIfSafe() {
        guard cloudStatus == .available, cloudIsReady else { return }

        let payload = cloudMirror ?? save
        guard hasProfiles(payload) else { return }

        cloudMirror = payload
        cloud.save(payload)
    }

    /// Folds the local save into the published mirror after a local mutation.
    ///
    /// Stars and flags merge, but a car or track is copied only when the user
    /// actually changed it. An entitlement fallback (.bear/.sunnyTown) is a
    /// display choice, not a selection, and must not replace the paid selection
    /// another device owns.
    private func updateCloudMirror() {
        defer { lastPersistedLocal = save }

        var payload = cloudMirror ?? SaveData(version: save.version, settings: save.settings)
        payload.version = max(payload.version, save.version)
        payload.settings = save.settings
        while payload.profiles.count < 3 {
            payload.profiles.append(nil)
        }

        let previousSlots = lastPersistedLocal.profiles

        for index in 0..<3 {
            let current = save.profiles.indices.contains(index) ? save.profiles[index] : nil
            let previous = previousSlots.indices.contains(index) ? previousSlots[index] : nil

            switch (previous, current) {
            case (_, nil):
                payload.profiles[index] = nil
            case let (nil, current?):
                payload.profiles[index] = current
            case let (previous?, current?):
                guard var mirror = payload.profiles[index] else {
                    payload.profiles[index] = current
                    continue
                }
                mirror.avatar = current.avatar
                mirror.bestStars = max(mirror.bestStars, current.bestStars)
                mirror.tutorialSeen = mirror.tutorialSeen || current.tutorialSeen
                mirror.trophySeen = mirror.trophySeen || current.trophySeen
                if previous.selectedCar != current.selectedCar {
                    mirror.selectedCar = current.selectedCar
                }
                if previous.selectedTrack != current.selectedTrack {
                    mirror.selectedTrack = current.selectedTrack
                }
                mirror.updatedAt = max(mirror.updatedAt, current.updatedAt)
                payload.profiles[index] = mirror
            }
        }

        cloudMirror = payload
    }

    private func refreshCloudStatus() {
        cloudStatus = (cloud as? CloudSaveObserving)?.status ?? .off
    }

    /// Protocol-only doubles have no initial-sync signal and are treated as
    /// ready; the real service reports its first download explicitly.
    private var cloudIsReady: Bool {
        (cloud as? CloudSaveObserving)?.hasCompletedInitialSync ?? true
    }

    private func hasProfiles(_ data: SaveData) -> Bool {
        data.profiles.contains { $0 != nil }
    }

    // MARK: - Persistence

    private func updateActiveProfile(_ change: (inout Profile) -> Void) {
        guard let slot = activeSlot,
              save.profiles.indices.contains(slot),
              var profile = save.profiles[slot]
        else { return }
        change(&profile)
        profile.updatedAt = Date()
        save.profiles[slot] = profile
        persist()
    }

    private func persist(publishingToCloud: Bool = true) {
        store.save(save)
        updateCloudMirror()

        if demoMode {
            lastPersistedLocal = save
            return
        }

        guard publishingToCloud else { return }

        refreshCloudStatus()
        guard cloudStatus == .available, cloudIsReady else { return }
        guard let payload = cloudMirror, hasProfiles(payload) else { return }
        cloud.save(payload)
    }
}

/// The callbacks and settings the race screen reads. Passing this instead of
/// the model keeps `RaceView` usable from the DEBUG demo without a profile.
@MainActor
struct RaceFlow {
    let advancedDriving: Bool
    let reducedMotion: Bool
    let sound: Bool
    let lang: Lang
    let audio: AudioEngine
    let finish: () -> RaceResult?
    let restart: () -> Void
    let home: () -> Void
    let markTutorialSeen: () -> Void
    let setSound: (Bool) -> Void
}

#if DEBUG
private extension TrackID {
    /// Accepts the web ids (`sunny-town`) and the Swift case names
    /// (`sunnyTown`) so either form works from `simctl launch`.
    init?(demoArgument: String) {
        let key = demoArgument
            .lowercased()
            .filter { $0 != "-" && $0 != "_" }
        switch key {
        case "sunnytown":
            self = .sunnyTown
        case "parkloop":
            self = .parkLoop
        case "harbordash":
            self = .harborDash
        case "dinovalley":
            self = .dinoValley
        case "candyhills":
            self = .candyHills
        case "snowtown":
            self = .snowTown
        default:
            return nil
        }
    }
}

private extension CarID {
    /// Accepts the raw ids (`polar-bear`) and the Swift case names
    /// (`polarBear`) so either form works from `simctl launch`.
    init?(demoArgument: String) {
        let key = demoArgument
            .lowercased()
            .filter { $0 != "-" && $0 != "_" }
        switch key {
        case "bear":
            self = .bear
        case "bunny":
            self = .bunny
        case "fox":
            self = .fox
        case "cat":
            self = .cat
        case "polarbear":
            self = .polarBear
        default:
            return nil
        }
    }
}
#endif
