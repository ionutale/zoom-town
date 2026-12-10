import SwiftUI

/// The vertical race ribbon: the player's dot and the three rivals on one
/// whole-race scale, from the start line at the bottom to the finish at the
/// top. Drawn with `Canvas`, so it costs one SwiftUI layer at 20 Hz.
struct TrackRibbon: View {
    let playerProgress: Float
    let rivals: [RivalDot]

    var body: some View {
        Canvas { context, size in
            let inset: CGFloat = 12
            let centre = size.width / 2
            let rail = CGRect(
                x: centre - 5,
                y: inset,
                width: 10,
                height: max(1, size.height - inset * 2)
            )
            context.fill(
                Path(roundedRect: rail, cornerRadius: 5),
                with: .color(Tokens.ink.opacity(0.45))
            )
            context.stroke(
                Path(roundedRect: rail, cornerRadius: 5),
                with: .color(Tokens.cream.opacity(0.7)),
                lineWidth: 1.5
            )

            // Finish flag at the top, start line at the bottom.
            let flag = CGRect(
                x: centre - 11,
                y: inset - 6,
                width: 22,
                height: 5
            )
            context.fill(
                Path(roundedRect: flag, cornerRadius: 2),
                with: .color(Tokens.cream)
            )

            func y(_ progress: Float) -> CGFloat {
                let clamped = CGFloat(min(max(progress, 0), 1))
                return rail.maxY - clamped * rail.height
            }

            for (index, rival) in rivals.enumerated() {
                let offset: CGFloat = index % 2 == 0 ? -9 : 9
                let dotY = y(rival.progress)
                let dot = CGRect(
                    x: centre + offset - 4,
                    y: dotY - 4,
                    width: 8,
                    height: 8
                )
                context.fill(
                    Path(ellipseIn: dot),
                    with: .color(Tokens.orange)
                )
                context.stroke(
                    Path(ellipseIn: dot),
                    with: .color(Tokens.ink),
                    lineWidth: 1
                )
            }

            let playerY = y(playerProgress)
            let player = CGRect(
                x: centre - 7,
                y: playerY - 7,
                width: 14,
                height: 14
            )
            context.fill(
                Path(ellipseIn: player),
                with: .color(Tokens.blue)
            )
            context.stroke(
                Path(ellipseIn: player),
                with: .color(Tokens.cream),
                lineWidth: 2
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("hud.progress")
        .accessibilityLabel("Race progress")
        .accessibilityValue("\(Int(min(max(playerProgress, 0), 1) * 100)) percent")
    }
}
