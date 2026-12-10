import Foundation
import RealityKit
import SwiftUI
import Testing
@testable import ZoomTown

/// The localization contract: the String Catalog is the only copy source,
/// Italian and English have identical keys, every key resolves to real copy in
/// both languages, and the chosen language is applied without a relaunch.
@Suite struct LocalizationTests {
    @Test func italianAndEnglishHaveIdenticalKeys() {
        let italian = Set(L10n.keys(lang: .it))
        let english = Set(L10n.keys(lang: .en))

        #expect(!italian.isEmpty, "The Italian String Catalog did not compile")
        #expect(!english.isEmpty, "The English String Catalog did not compile")
        #expect(italian == english)
    }

    @Test func everyL10nKeyExistsInBothLanguages() {
        let catalogKeys = Set(L10n.keys(lang: .it))
        let declared = Set(L10n.Key.allCases.map(\.rawValue))

        #expect(declared == catalogKeys)
    }

    @Test func everyKeyHasCopyThatIsNotTheRawKey() {
        for lang in [Lang.it, .en] {
            for key in L10n.Key.allCases {
                let value = L10n.key(key, lang: lang)
                #expect(!value.isEmpty, "\(lang.rawValue) is empty for \(key.rawValue)")
                #expect(
                    value != key.rawValue,
                    "\(lang.rawValue) has no copy for \(key.rawValue)"
                )
            }
        }
    }

    @Test func switchingLanguageChangesTheCopyImmediately() {
        #expect(L10n.key(.settings, lang: .it) == "Impostazioni")
        #expect(L10n.key(.settings, lang: .en) == "Settings")
        #expect(L10n.key(.sound, lang: .it) == "Suono")
        #expect(L10n.key(.sound, lang: .en) == "Sound")
    }

    @Test func formattedCopyKeepsItsArguments() {
        let italian = L10n.format(.profileName, lang: .it, 2)
        let english = L10n.format(.profileName, lang: .en, 2)

        #expect(italian.contains("2"))
        #expect(english.contains("2"))
        #expect(italian != key(.profileName))
        #expect(english != key(.profileName))
    }

    /// The boost meter has a separate label and value. Its label must be plain
    /// copy, never one of the `%d` templates used by `format()`.
    @Test func boostChargeLabelHasNoRawPlaceholder() {
        for lang in [Lang.it, .en] {
            let label = L10n.key(.a11yBoostChargesLabel, lang: lang)
            #expect(!label.isEmpty)
            #expect(!label.contains("%"))
            #expect(label != L10n.Key.a11yBoostChargesLabel.rawValue)
        }
        #expect(L10n.key(.a11yBoostChargesLabel, lang: .en) == "Boost charges")
    }

    @Test func vehicleAndCircuitNamesComeFromTheSameCatalog() {
        #expect(L10n.carName(.bear, lang: .it) == "Orso")
        #expect(L10n.carName(.bear, lang: .en) == "Bear")
        #expect(L10n.trackName(.snowTown, lang: .it) == "Snow Town")
        #expect(L10n.trackName(.snowTown, lang: .en) == "Snow Town")
        #expect(L10n.avatarName(.moon, lang: .it) == "Luna")
        #expect(L10n.avatarName(.moon, lang: .en) == "Moon")
    }

    private func key(_ key: L10n.Key) -> String {
        L10n.key(key, lang: .it)
    }
}

/// The haptics contract: every intent maps to one system feedback event and no
/// call can gate or fail the game. Tests swap the system backend for a spy.
@MainActor
@Suite(.serialized) struct HapticsTests {
    @Test func everyHapticIntentMapsToItsSystemFeedback() {
        let spy = HapticSpy()
        Haptics.use(spy)
        defer { Haptics.use(SystemHapticFeedback()) }

        Haptics.light()
        Haptics.medium()
        Haptics.soft()
        Haptics.success()

        #expect(spy.events == [.light, .medium, .soft, .success])
    }

    @Test func hapticsAreFireAndForget() {
        let spy = HapticSpy()
        Haptics.use(spy)
        defer { Haptics.use(SystemHapticFeedback()) }

        // The API returns Void and cannot throw; a missed haptic never stops
        // the caller. This is the compile-time half of the contract.
        let result: Void = Haptics.light()
        #expect(result == ())
        #expect(spy.events.count == 1)
    }
}

@MainActor
private final class HapticSpy: HapticFeedback {
    private(set) var events: [HapticEvent] = []

    func play(_ event: HapticEvent) {
        events.append(event)
    }
}

/// Reduced motion is a device setting, so `Theme.Motion` must return no
/// animation at all rather than a shorter one, and the celebration effects must
/// not travel across the screen.
@MainActor
@Suite struct ReducedMotionTests {
    @Test func calmMotionRemovesNonessentialAnimations() {
        #expect(Theme.Motion.fast(calm: true) == nil)
        #expect(Theme.Motion.pop(calm: true) == nil)
        #expect(Theme.Motion.arrive(calm: true) == nil)

        #expect(Theme.Motion.fast(calm: false) != nil)
        #expect(Theme.Motion.pop(calm: false) != nil)
        #expect(Theme.Motion.arrive(calm: false) != nil)
    }

    @Test func calmConfettiDoesNotTravelButPopsStillGiveFeedback() {
        let effects = EffectsScene(reducedMotion: true)

        effects.confettiBurst(position: [2, 1, 3])
        #expect(effects.activeParticles == 0)

        effects.pop(position: [0, 1.2, 0], color: RenderPalette.red)
        #expect(effects.activeRings == 1)

        effects.update(delta: 2)
        #expect(effects.activeRings == 0)
        #expect(effects.activeParticles == 0)
    }
}
