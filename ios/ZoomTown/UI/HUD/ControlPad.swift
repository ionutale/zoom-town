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
}

/// The bottom controls: steer left and right in the corners with the boost
/// button and its charge meter above them. Every target is at least 64 pt and
/// all of it sits inside the safe area.
struct ControlPad: View {
    let controls: RaceControls
    let charges: Int
    let enabled: Bool

    private let maxCharges = CarTuning.maxCharges

    var body: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)

            VStack(spacing: 8) {
                chargeMeter
                boostButton
            }

            HStack {
                steerButton(
                    direction: -1,
                    systemName: "chevron.left",
                    identifier: "hud.steerLeft",
                    label: "Steer left"
                )
                Spacer(minLength: 0)
                steerButton(
                    direction: 1,
                    systemName: "chevron.right",
                    identifier: "hud.steerRight",
                    label: "Steer right"
                )
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        .accessibilityLabel("Boost charges")
        .accessibilityValue("\(charges) of \(maxCharges)")
    }

    private var boostButton: some View {
        Button {
            controls.requestBoost()
        } label: {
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
        }
        .buttonStyle(.plain)
        .frame(width: 76, height: 76)
        .contentShape(Circle())
        .opacity(enabled ? 1 : 0.6)
        .accessibilityIdentifier("hud.boost")
        .accessibilityLabel("Boost")
        .accessibilityValue("\(charges) charges")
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
            enabled: enabled,
            controls: controls
        )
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

    @State private var pressed = false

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
                .onChanged { _ in setPressed(true) }
                .onEnded { _ in setPressed(false) }
        )
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.6)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }

    private func setPressed(_ value: Bool) {
        guard enabled else { return }
        pressed = value
        controls.steer = value ? direction : 0
    }
}
