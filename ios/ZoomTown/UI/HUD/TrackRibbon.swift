import SwiftUI

/// Geometry copied from the web ribbon (`Hud.svelte`): pinned to the leading
/// edge 5 pt inside the safe area, 18 pt wide, 50 % of the container tall and
/// 26 % above the container bottom. The race HUD passes the full-screen height,
/// so the rail lands at the same place on every iPhone size.
struct TrackRibbonLayout: Equatable {
    static let width: CGFloat = 18
    static let leadingInset: CGFloat = 5
    static let heightRatio: CGFloat = 0.5
    static let bottomRatio: CGFloat = 0.26

    let containerHeight: CGFloat
    let safeLeading: CGFloat

    init(containerHeight: CGFloat, safeLeading: CGFloat = 0) {
        self.containerHeight = max(0, containerHeight)
        self.safeLeading = max(0, safeLeading)
    }

    var width: CGFloat { Self.width }
    var leading: CGFloat { safeLeading + Self.leadingInset }
    var height: CGFloat { containerHeight * Self.heightRatio }
    var bottomInset: CGFloat { containerHeight * Self.bottomRatio }
    var centerX: CGFloat { leading + width / 2 }
    var centerY: CGFloat { containerHeight - bottomInset - height / 2 }

    var frame: CGRect {
        CGRect(
            x: leading,
            y: centerY - height / 2,
            width: width,
            height: height
        )
    }
}

/// The vertical race ribbon: the player's dot and the three rivals on one
/// whole-race scale, from the start line at the bottom to the finish at the
/// top. Drawn with `Canvas`, so it costs one SwiftUI layer at 20 Hz.
struct TrackRibbon: View {
    let playerProgress: Float
    let rivals: [RivalDot]
    let carID: CarID
    var lang: Lang = .it

    var body: some View {
        Canvas { context, size in
            let rail = CGRect(
                x: 6,
                y: 0,
                width: 6,
                height: max(1, size.height)
            )
            context.fill(
                Path(roundedRect: rail, cornerRadius: 4),
                with: .color(Tokens.cream.opacity(0.55))
            )
            context.stroke(
                Path(roundedRect: rail, cornerRadius: 4),
                with: .color(Tokens.ink.opacity(0.22)),
                lineWidth: 1.5
            )

            // Keep the dots' centres inside the frame at both ends; the web
            // lets the end dots overflow, which a clipped Canvas would lose.
            let dotInset: CGFloat = 8
            let travel = max(1, size.height - dotInset * 2)

            func y(_ progress: Float) -> CGFloat {
                let clamped = CGFloat(min(max(progress, 0), 1))
                return size.height - dotInset - clamped * travel
            }

            for (index, rival) in rivals.enumerated() {
                let dotY = y(rival.progress)
                let dot = CGRect(
                    x: index % 2 == 0 ? 1 : 10,
                    y: dotY - 4,
                    width: 8,
                    height: 8
                )
                context.fill(
                    Path(ellipseIn: dot),
                    with: .color(Tokens.inkSoft)
                )
                context.stroke(
                    Path(ellipseIn: dot),
                    with: .color(Tokens.white),
                    lineWidth: 1.5
                )
            }

            let playerY = y(playerProgress)
            let player = CGRect(
                x: (size.width - 14) / 2,
                y: playerY - 7,
                width: 14,
                height: 14
            )
            context.fill(
                Path(ellipseIn: player),
                with: .color(Self.color(for: carID))
            )
            context.stroke(
                Path(ellipseIn: player),
                with: .color(Tokens.white),
                lineWidth: 2
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("hud.progress")
        .accessibilityLabel(L10n.key(.a11yRaceProgress, lang: lang))
        .accessibilityValue(
            L10n.format(
                .a11yPercent,
                lang: lang,
                Int(min(max(playerProgress, 0), 1) * 100)
            )
        )
    }

    /// The player's dot uses the car's palette, matching `hud.carColor` on the
    /// web instead of always painting Bear blue.
    static func color(for car: CarID) -> Color {
        switch car {
        case .bear:
            return Tokens.blue
        case .bunny:
            return Tokens.pink
        case .fox:
            return Tokens.orange
        case .cat:
            return Tokens.teal
        case .polarBear:
            return Tokens.water
        }
    }
}
