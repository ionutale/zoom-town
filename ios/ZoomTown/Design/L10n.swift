import Foundation

/// The app's only copy source. Every string comes from `Localizable.xcstrings`;
/// the app's saved language picks the bundle explicitly, so the UI follows
/// `Settings.lang` rather than the device language and changes live.
enum L10n {
    /// A typed key. Views use `L10n.key(.pause, lang:)` instead of literals, so
    /// a missing catalog entry is a visible test failure, never a stray literal.
    enum Key: String, CaseIterable, Sendable {
        case back = "shared.back"
        case close = "shared.close"
        case closeSettings = "shared.closeSettings"
        case settings = "shared.settings"
        case home = "shared.home"
        case race = "shared.race"
        case chooseCircuit = "shared.chooseCircuit"
        case resume = "shared.resume"
        case restart = "shared.restart"
        case tutorial = "shared.tutorial"
        case mute = "shared.mute"
        case unmute = "shared.unmute"
        case next = "shared.next"
        case startRacing = "shared.startRacing"
        case skipTutorial = "shared.skipTutorial"
        case dismiss = "shared.dismiss"
        case view = "shared.view"
        case selected = "shared.selected"
        case notSelected = "shared.notSelected"
        case locked = "shared.locked"
        case unlocked = "shared.unlocked"
        case onState = "shared.on"
        case offState = "shared.off"
        case openApp = "shared.open"
        case signIn = "shared.signIn"
        case signedIn = "shared.signedIn"
        case signedOut = "shared.signedOut"
        case optional = "shared.optional"
        case retry = "shared.retry"
        case pleaseWait = "shared.pleaseWait"
        case newProfile = "shared.newProfile"
        case yourStars = "shared.yourStars"
        case stars = "shared.stars"
        case balloons = "shared.balloons"
        case lap = "shared.lap"
        case speed = "shared.speed"
        case circuit = "shared.circuit"
        case go = "shared.go"
        case paused = "shared.paused"
        case autoSteering = "shared.autoSteering"
        case price = "shared.price"

        case profileName = "profile.name"
        case pickShape = "profile.pickShape"
        case avatarStar = "profile.avatar.star"
        case avatarFlower = "profile.avatar.flower"
        case avatarMoon = "profile.avatar.moon"

        case carBear = "car.bear"
        case carBunny = "car.bunny"
        case carFox = "car.fox"
        case carCat = "car.cat"
        case carPolarBear = "car.polarBear"

        case trackSunnyTown = "track.sunnyTown"
        case trackParkLoop = "track.parkLoop"
        case trackHarborDash = "track.harborDash"
        case trackDinoValley = "track.dinoValley"
        case trackCandyHills = "track.candyHills"
        case trackSnowTown = "track.snowTown"

        case a11yPause = "a11y.pause"
        case a11yRaceTrack = "a11y.raceTrack"
        case a11yKeyboardHint = "a11y.keyboardHint"
        case a11ySteerLeft = "a11y.steerLeft"
        case a11ySteerRight = "a11y.steerRight"
        case a11yBoost = "a11y.boost"
        case a11yDragToSteer = "a11y.dragToSteer"
        case a11ySpeed = "a11y.speed"
        case a11yBalloons = "a11y.balloons"
        case a11yLap = "a11y.lap"
        case a11yBoostCharges = "a11y.boostCharges"
        case a11yBoostChargesLabel = "a11y.boostChargesLabel"
        case a11yStars = "a11y.stars"
        case a11yStarsValue = "a11y.starsValue"
        case a11yBalloonTally = "a11y.balloonTally"
        case a11yCountValue = "a11y.countValue"
        case a11yCarLocked = "a11y.carLocked"
        case a11yHoldReset = "a11y.holdReset"
        case a11yResetNow = "a11y.resetNow"
        case a11ySlideThumb = "a11y.slideThumb"
        case a11yTutorialStep = "a11y.tutorialStep"
        case a11yOpensSettings = "a11y.opensSettings"
        case a11yOpensFullGame = "a11y.opensFullGame"
        case a11yRaceProgress = "a11y.raceProgress"
        case a11yPercent = "a11y.percent"
        case a11yRaceAgain = "a11y.raceAgain"

        case resultsTitle = "results.title"
        case resultsAgain = "results.again"
        case resultsHome = "results.home"
        case resultsRaceAgain = "results.raceAgain"
        case resultsBackToGarage = "results.backToGarage"
        case resultsTrophy = "results.trophy"

        case trophyTitle = "trophy.title"
        case trophyBody = "trophy.body"
        case trophyClose = "trophy.close"
        case trophyCloseLabel = "trophy.closeLabel"

        case sound = "settings.sound"
        case music = "settings.music"
        case effects = "settings.effects"
        case language = "settings.language"
        case calm = "settings.calm"
        case calmCamera = "settings.calmCamera"
        case advanced = "settings.advanced"
        case advancedDriving = "settings.advancedDriving"
        case installApp = "settings.installApp"
        case resetProfile = "settings.resetProfile"
        case toggleSound = "settings.toggleSound"
        case toggleMotion = "settings.toggleMotion"
        case toggleAdvanced = "settings.toggleAdvanced"
        case resetHold = "settings.resetHold"
        case musicVolume = "settings.musicVolume"
        case effectsVolume = "settings.effectsVolume"
        case italian = "settings.italian"
        case english = "settings.english"
        case resetTitle = "settings.resetTitle"
        case hold3s = "settings.hold3s"
        case fullGame = "settings.fullGame"
        case allTracksAndCars = "settings.allTracksAndCars"
        case allUnlocked = "settings.allUnlocked"
        case restore = "settings.restore"
        case gameCenter = "settings.gameCenter"
        case icloud = "settings.icloud"
        case storeError = "settings.storeError"
        case noPurchase = "settings.noPurchase"
        case restoreError = "settings.restoreError"

        case fullgameParent = "fullgame.parent"
        case fullgameTitle = "fullgame.title"
        case fullgameUnlockedTitle = "fullgame.unlockedTitle"
        case fullgameUnlockedBody = "fullgame.unlockedBody"
        case fullgameLockedBody = "fullgame.lockedBody"
        case fullgameBuy = "fullgame.buy"
        case fullgameBuyFor = "fullgame.buyFor"
        case fullgameRetry = "fullgame.retry"
        case fullgameFamilySharing = "fullgame.familySharing"
        case fullgamePriceUnavailable = "fullgame.priceUnavailable"
        case fullgameLoadingPrice = "fullgame.loadingPrice"

        case cloudSaved = "cloud.saved"
        case cloudUnavailable = "cloud.unavailable"
        case cloudLocalOnly = "cloud.localOnly"

        case installTitle = "install.title"
        case installNotSafari = "install.notSafari"
        case installOffline = "install.offline"
        case installStep1 = "install.step1"
        case installStep2 = "install.step2"
        case installStep3 = "install.step3"
        case installDone = "install.done"
        case installNever = "install.never"
        case rotate = "rotate"

        case tutorialTitle = "tutorial.title"
        case tutorialStepSteer = "tutorial.stepSteer"
        case tutorialStepBoost = "tutorial.stepBoost"
        case tutorialStepBalloons = "tutorial.stepBalloons"
        case tutorialDrag = "tutorial.drag"
        case tutorialCaptionSteer = "tutorial.captionSteer"
        case tutorialCaptionDrag = "tutorial.captionDrag"
        case tutorialCaptionBoost = "tutorial.captionBoost"
        case tutorialCaptionStars = "tutorial.captionStars"

        case hudGo = "hud.go"
        case hudAuto = "hud.auto"
        case hudKmh = "hud.kmh"
        case hudAdvancedDrag = "hud.advancedDrag"
    }

    /// Resolves one key in the saved language. A missing entry falls back to the
    /// key, which the parity test rejects.
    static func key(_ key: Key, lang: Lang) -> String {
        localized(key.rawValue, lang: lang)
    }

    /// Resolves a key that carries format arguments (`%d`, `%@`).
    static func format(_ key: Key, lang: Lang, _ arguments: CVarArg...) -> String {
        let template = self.key(key, lang: lang)
        return String(
            format: template,
            locale: Locale(identifier: lang.rawValue),
            arguments: arguments
        )
    }

    /// The compiled catalog keys for one language. The parity test compares the
    /// two sets, so a missing translation cannot hide behind a fallback.
    static func keys(lang: Lang, bundle: Bundle = .main) -> [String] {
        guard let path = bundle.path(
            forResource: "Localizable",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: lang.rawValue
        ),
              let entries = NSDictionary(contentsOfFile: path) as? [String: String]
        else { return [] }
        return entries.keys.sorted()
    }

    // MARK: - Domain names

    static func carName(_ car: CarID, lang: Lang) -> String {
        switch car {
        case .bear: key(.carBear, lang: lang)
        case .bunny: key(.carBunny, lang: lang)
        case .fox: key(.carFox, lang: lang)
        case .cat: key(.carCat, lang: lang)
        case .polarBear: key(.carPolarBear, lang: lang)
        }
    }

    static func trackName(_ track: TrackID, lang: Lang) -> String {
        switch track {
        case .sunnyTown: key(.trackSunnyTown, lang: lang)
        case .parkLoop: key(.trackParkLoop, lang: lang)
        case .harborDash: key(.trackHarborDash, lang: lang)
        case .dinoValley: key(.trackDinoValley, lang: lang)
        case .candyHills: key(.trackCandyHills, lang: lang)
        case .snowTown: key(.trackSnowTown, lang: lang)
        }
    }

    static func avatarName(_ avatar: AvatarID, lang: Lang) -> String {
        switch avatar {
        case .star: key(.avatarStar, lang: lang)
        case .flower: key(.avatarFlower, lang: lang)
        case .moon: key(.avatarMoon, lang: lang)
        }
    }

    /// The name of a language in the language the UI is currently showing.
    static func languageName(_ language: Lang, lang: Lang) -> String {
        language == .it ? key(.italian, lang: lang) : key(.english, lang: lang)
    }

    // MARK: - Bundle lookup

    private static func localized(
        _ rawKey: String,
        lang: Lang,
        bundle: Bundle = .main
    ) -> String {
        let languageBundle = languageBundles[lang] ?? bundle
        return languageBundle.localizedString(
            forKey: rawKey,
            value: rawKey,
            table: "Localizable"
        )
    }

    /// Built once. `Bundle` is an immutable lookup table, so sharing it is safe.
    private static let languageBundles: [Lang: Bundle] = {
        var bundles: [Lang: Bundle] = [:]
        for lang in [Lang.it, Lang.en] {
            guard let path = Bundle.main.path(
                forResource: lang.rawValue,
                ofType: "lproj"
            ),
                  let bundle = Bundle(path: path)
            else { continue }
            bundles[lang] = bundle
        }
        return bundles
    }()
}
