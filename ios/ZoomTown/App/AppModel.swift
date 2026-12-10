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

    /// StoreKit arrives in Task 13. Until then the app is the free tier, which
    /// is exactly Sunny Town and Bear.
    let entitlement: Entitlement = .free

    /// The single audio engine for the whole app. Screens route events through
    /// it and the persisted settings are applied here, so mute and levels
    /// survive a relaunch and the app stays playable with sound off.
    @ObservationIgnored let audio: AudioEngine

    @ObservationIgnored private let store: SaveStoring

    init(
        route: AppRoute? = nil,
        store: SaveStoring? = nil,
        audio: AudioEngine? = nil
    ) {
        let resolvedStore = store ?? FileSaveStore()
        let resolvedAudio = audio ?? AudioEngine()
        self.store = resolvedStore
        self.audio = resolvedAudio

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
        // picker must still open on content this entitlement owns.
        for index in loaded.profiles.indices {
            if let profile = loaded.profiles[index] {
                loaded.profiles[index] = normalize(profile, entitlement: .free)
            }
        }
        self.save = loaded
        self.activeSlot = nil
        resolvedAudio.apply(settings: loaded.settings)

        if let route {
            self.route = route
            return
        }
        #if DEBUG
        // The race screen can be exercised without a profile. `-race-demo-track
        // <id>` opens any circuit and `-race-demo-car <id>` picks any driver,
        // so the manual Snow Town check runs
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
            self.route = .race
            raceSession.start(track: TrackCatalog.def(for: id), car: demoCar)
            return
        }
        if arguments.contains("-race-demo") {
            self.route = .race
            raceSession.start(track: TrackCatalog.def(for: .sunnyTown), car: demoCar)
            return
        }
        #endif
        self.route = .profiles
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
        route = .garage
    }

    /// Opens an existing profile. An empty slot is ignored; the picker calls
    /// `createProfile(avatar:)` for that case instead.
    func selectProfile(slot: Int) {
        guard save.profiles.indices.contains(slot),
              save.profiles[slot] != nil
        else { return }
        activeSlot = slot
        route = .garage
    }

    func selectCar(_ id: CarID) {
        guard availableCars(for: entitlement).contains(id) else { return }
        updateActiveProfile { $0.selectedCar = id }
    }

    func selectTrack(_ id: TrackID) {
        guard availableTracks(for: entitlement).contains(id) else { return }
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

    func updateSettings(_ change: (inout Settings) -> Void) {
        change(&save.settings)
        persist()
        audio.apply(settings: save.settings)
    }

    func setSound(_ sound: Bool) {
        guard save.settings.sound != sound else { return }
        save.settings.sound = sound
        persist()
        audio.setMuted(!sound)
    }

    func openSettings(returnTo: AppRoute) {
        settingsReturn = returnTo
        route = .settings
    }

    func closeSettings() {
        route = settingsReturn
    }

    // MARK: - Race

    /// Starts the selected circuit with the selected car.
    func startRace() {
        guard let profile = activeProfile else { return }
        raceSession.start(
            track: TrackCatalog.def(for: profile.selectedTrack),
            car: profile.selectedCar
        )
        route = .race
    }

    /// Re-runs the same circuit and car without leaving the race screen.
    func restartRace() {
        guard let profile = activeProfile else { return }
        raceSession.start(
            track: TrackCatalog.def(for: profile.selectedTrack),
            car: profile.selectedCar
        )
    }

    /// Records a finished race into the active profile and persists the save.
    /// The returned result is what the results screen shows.
    @discardableResult
    func finishRace() -> RaceResult? {
        guard let slot = activeSlot else { return nil }
        let (result, updated) = raceSession.finish(
            save: save,
            slot: slot,
            entitlement: entitlement
        )
        save = updated
        store.save(updated)
        return result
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

    private func persist() {
        store.save(save)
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
