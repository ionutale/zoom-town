import SwiftUI

/// The arc speedometer over the 3D scene. It is an arc with digits, like the
/// web HUD, and stays decorative for VoiceOver while `hud.speed` carries the
/// spoken value.
struct Speedometer: View {
    let speedKPH: Int
    let boosting: Bool
    var maxSpeed: Int = 60
    var lang: Lang = .it
    var calm: Bool = false

    private var clamped: Int {
        min(max(speedKPH, 0), maxSpeed)
    }

    private var ratio: Double {
        Double(clamped) / Double(max(maxSpeed, 1))
    }

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0.5, to: 1)
                .stroke(
                    Tokens.ink.opacity(0.16),
                    style: StrokeStyle(lineWidth: 9, lineCap: .round)
                )
                .padding(8)

            Circle()
                .trim(from: 0.5, to: 0.5 + 0.5 * ratio)
                .stroke(
                    Tokens.teal,
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .padding(8)

            VStack(spacing: -2) {
                Text("\(clamped)")
                    .font(Theme.Typography.title(24))
                    .foregroundStyle(Tokens.ink)
                    .monospacedDigit()
                    .accessibilityIdentifier("hud.speed")
                    .accessibilityLabel(L10n.key(.speed, lang: lang))
                    .accessibilityValue(L10n.format(.a11ySpeed, lang: lang, clamped))
                Text(L10n.key(.hudKmh, lang: lang))
                    .font(Theme.Typography.body(8))
                    .tracking(1.2)
                    .foregroundStyle(Tokens.inkSoft)
            }
            .offset(y: 10)
        }
        .frame(width: 104, height: 82)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Tokens.cream.opacity(0.94))
                .shadow(color: Tokens.shadow, radius: 0, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Tokens.white.opacity(0.55), lineWidth: 2)
        )
        .scaleEffect(boosting ? 1.06 : 1)
        .animation(calm ? nil : .easeOut(duration: 0.18), value: boosting)
        .allowsHitTesting(false)
    }
}
