import SwiftUI

/// The finish card: best-ever stars, the balloon tally, and the only two exits
/// a child needs. There is deliberately no purchase prompt here.
struct ResultsView: View {
    let result: RaceResult
    var lang: Lang = .it
    let onAgain: () -> Void
    let onHome: () -> Void

    var body: some View {
        ZStack {
            Tokens.ink.opacity(0.48)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                StarRowView(stars: result.stars, size: 58, lang: lang)

                HStack(spacing: 8) {
                    BalloonMarkView()
                        .frame(width: 26, height: 34)

                    Text("\(result.balloons)")
                        .font(Theme.Typography.title(38))
                        .foregroundStyle(Tokens.ink)
                        .monospacedDigit()

                    Text("/ \(StarRules.totalBalloons)")
                        .font(Theme.Typography.heading(19))
                        .foregroundStyle(Tokens.inkSoft)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(L10n.key(.balloons, lang: lang))
                .accessibilityValue(
                    L10n.format(
                        .a11yBalloonTally,
                        lang: lang,
                        result.balloons,
                        StarRules.totalBalloons
                    )
                )

                HStack(spacing: 22) {
                    actionButton(
                        systemName: "arrow.counterclockwise",
                        title: L10n.key(.resultsAgain, lang: lang),
                        identifier: "results.again",
                        color: Tokens.teal,
                        action: onAgain
                    )
                    actionButton(
                        systemName: "house.fill",
                        title: L10n.key(.resultsHome, lang: lang),
                        identifier: "results.home",
                        color: Tokens.yellow,
                        action: onHome
                    )
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 28)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(Tokens.cream)
                    .shadow(color: Theme.Colors.shadow, radius: 14, x: 0, y: 9)
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("results.root")
        .accessibilityLabel(L10n.key(.resultsTitle, lang: lang))
    }

    private func actionButton(
        systemName: String,
        title: String,
        identifier: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: systemName)
                    .font(.system(size: 28, weight: .heavy))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 76, height: 76)
                    .background(
                        Circle()
                            .fill(color)
                            .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 5)
                    )
                    .overlay(Circle().stroke(Tokens.ink, lineWidth: 2.5))

                Text(title)
                    .font(Theme.Typography.heading(15))
                    .foregroundStyle(Tokens.ink)
            }
        }
        .buttonStyle(.plain)
        .frame(minWidth: 90, minHeight: 104)
        .contentShape(Rectangle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
    }
}

/// A small original balloon mark shared by the HUD and results.
struct BalloonMarkView: View {
    var body: some View {
        VStack(spacing: -2) {
            ZStack {
                Ellipse()
                    .fill(Tokens.red)
                Ellipse()
                    .stroke(Tokens.ink, lineWidth: 1.6)
            }
            TriangleDownMark()
                .fill(Tokens.cream)
                .overlay(TriangleDownMark().stroke(Tokens.ink, lineWidth: 1.2))
                .frame(width: 8, height: 6)
        }
    }
}

private struct TriangleDownMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
