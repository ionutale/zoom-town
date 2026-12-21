import Observation
import SwiftUI

/// The controls' shared state. The pad writes it from SwiftUI and the scene
/// loop reads it before each `RaceSession.step`, so no gesture ever touches
/// the simulation directly.
@MainActor
@Observable
final class RaceControls {
    /// Assisted steering, `-1` left, `0` straight, `1` right.
    var steer: Double = 0

    /// Advanced drag steering, `-1...1`. The UI passes `dx / 64` and leaves the
    /// 6 px dead zone to `CarPhysics`.
    var advancedDrag: Double = 0

    private var boostRequested = false

    /// A boost is a request, not a held state: each tap buys at most one
    /// charge, matching the web's `pointerdown` behaviour.
    func requestBoost() {
        boostRequested = true
    }

    /// Reads the pending boost and clears it, so the next frame needs a new tap.
    func consumeBoost() -> Bool {
        let requested = boostRequested
        boostRequested = false
        return requested
    }

    /// Drops any held direction. Every pause path and the resume path call
    /// this, so a gesture cancelled by a system interruption cannot leave the
    /// car pulling to one side or a steer button stuck down.
    func releaseSteering() {
        if steer != 0 {
            steer = 0
        }
        if advancedDrag != 0 {
            advancedDrag = 0
        }
    }
}

/// The bottom controls: steer left and right in the corners with the boost
/// button and its charge meter above them. Every target is at least 64 pt and
/// all of it sits inside the safe area. The steer buttons are live during the
/// countdown so a press held through GO already steers; boost is live only
/// while racing.
struct ControlPad: View {
    let controls: RaceControls
    let charges: Int
    let steerEnabled: Bool
    let boostEnabled: Bool
    var advanced: Bool = false
    var lang: Lang = .it

    private let maxCharges = CarTuning.maxCharges

    var body: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)

            VStack(spacing: 8) {
                chargeMeter
                BoostButton(
                    controls: controls,
                    charges: charges,
                    enabled: boostEnabled,
                    lang: lang
                )
            }

            if !advanced {
                HStack {
                    steerButton(
                        direction: -1,
                        systemName: "chevron.left",
                        identifier: "hud.steerLeft",
                        label: L10n.key(.a11ySteerLeft, lang: lang)
                    )
                    Spacer(minLength: 0)
                    steerButton(
                        direction: 1,
                        systemName: "chevron.right",
                        identifier: "hud.steerRight",
                        label: L10n.key(.a11ySteerRight, lang: lang)
                    )
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: steerEnabled) { _, isEnabled in
            if !isEnabled {
                controls.releaseSteering()
            }
        }
    }

    private var chargeMeter: some View {
        HStack(spacing: 5) {
            ForEach(0..<maxCharges, id: \.self) { index in
                Capsule()
                    .fill(index < charges ? Tokens.gold : Tokens.ink.opacity(0.22))
                    .frame(width: 20, height: 8)
                    .overlay(
                        Capsule().stroke(Tokens.ink.opacity(0.35), lineWidth: 1)
                    )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(Tokens.cream.opacity(0.85))
                .shadow(color: Tokens.shadow, radius: 0, x: 0, y: 2)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("hud.boostCharges")
        .accessibilityLabel(L10n.key(.a11yBoostChargesLabel, lang: lang))
        .accessibilityValue(
            L10n.format(.a11yCountValue, lang: lang, charges, maxCharges)
        )
    }

    private func steerButton(
        direction: Double,
        systemName: String,
        identifier: String,
        label: String
    ) -> some View {
        HoldSteerButton(
            direction: direction,
            systemName: systemName,
            identifier: identifier,
            label: label,
            enabled: steerEnabled,
            controls: controls
        )
    }
}

/// The boost button. It fires once on touch-down (a DragGesture with no
/// minimum distance) instead of on touch-up, so the boost is immediate. It
/// stays an accessible button with the same label and value for VoiceOver.
private struct BoostButton: View {
    let controls: RaceControls
    let charges: Int
    let enabled: Bool
    let lang: Lang

    @State private var held = false

    private let maxCharges = CarTuning.maxCharges

    var body: some View {
        Image(systemName: "bolt.fill")
            .font(.system(size: 30, weight: .heavy))
            .foregroundStyle(charges > 0 ? Tokens.ink : Tokens.inkSoft)
            .frame(width: 66, height: 66)
            .background(
                Circle()
                    .fill(charges > 0 ? Tokens.gold : Tokens.cream2)
                    .shadow(color: Tokens.shadow, radius: 0, x: 0, y: 4)
            )
            .overlay(
                Circle()
                    .stroke(Tokens.ink, lineWidth: 2.5)
            )
            .frame(width: 76, height: 76)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard enabled, !held else { return }
                        held = true
                        fire()
                    }
                    .onEnded { _ in
                        held = false
                    }
            )
            .onChange(of: enabled) { _, isEnabled in
                if !isEnabled {
                    held = false
                }
            }
            .opacity(enabled ? 1 : 0.6)
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("hud.boost")
            .accessibilityLabel(L10n.key(.a11yBoost, lang: lang))
            .accessibilityValue(
                L10n.format(.a11yCountValue, lang: lang, charges, maxCharges)
            )
            .accessibilityAction {
                guard enabled else { return }
                fire()
            }
    }

    private func fire() {
        Haptics.medium()
        controls.requestBoost()
    }
}

/// A press-and-hold steering button. The drag gesture reports the press state
/// immediately, so the car steers for as long as the thumb stays down; the
/// button trait keeps it a normal XCUITest and VoiceOver button.
private struct HoldSteerButton: View {
    let direction: Double
    let systemName: String
    let identifier: String
    let label: String
    let enabled: Bool
    let controls: RaceControls

    /// The visual press is derived from the shared control state rather than
    /// local `@State`, so clearing the steer (pause, resume, a cancelled
    /// gesture) also un-presses the button.
    private var pressed: Bool {
        controls.steer == direction
    }

    var body: some View {
        Button(action: {}) {
            Image(systemName: systemName)
                .font(.system(size: 30, weight: .heavy))
                .foregroundStyle(Tokens.ink)
                .frame(width: 84, height: 84)
                .background(
                    Circle()
                        .fill(pressed ? Tokens.cream2 : Tokens.cream)
                        .shadow(color: Tokens.shadow, radius: 0, x: 0, y: 4)
                )
                .overlay(
                    Circle()
                        .stroke(Tokens.ink, lineWidth: 2.5)
                )
        }
        .buttonStyle(.plain)
        .frame(width: 96, height: 96)
        .contentShape(Circle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in press(true) }
                .onEnded { _ in press(false) }
        )
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.6)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }

    private func press(_ down: Bool) {
        guard enabled else { return }
        if down {
            if controls.steer != direction {
                Haptics.light()
            }
            controls.steer = direction
        } else {
            controls.steer = 0
        }
    }
}
