import SwiftUI

/// The race HUD drawn over the `RealityView`: balloon count and dots, lap
/// pips, the vertical ribbon, the speedometer, the pause button and the
/// countdown. It only reads `HUDState`; the session stays the single writer.
struct RaceHUD: View {
    let hud: HUDState
    let carID: CarID
    let phase: RacePhase
    let countdown: Int
    let boosting: Bool
    var lang: Lang = .it
    var calm: Bool = false
    let onPause: () -> Void

    private let totalBalloons = StarRules.totalBalloons
    private let totalLaps = StarRules.laps

    var body: some View {
        ZStack {
            // A soft top and bottom scrim keeps the cream HUD cards readable
            // over bright sky and road without moving any control.
            VStack {
                LinearGradient(
                    colors: [Tokens.ink.opacity(0.26), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 150)
                Spacer(minLength: 0)
                LinearGradient(
                    colors: [.clear, Tokens.ink.opacity(0.22)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 190)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            GeometryReader { proxy in
                let layout = TrackRibbonLayout(
                    containerHeight: proxy.size.height,
                    safeLeading: proxy.safeAreaInsets.leading
                )
                TrackRibbon(
                    playerProgress: hud.playerProgress,
                    rivals: hud.rivals,
                    carID: carID,
                    lang: lang
                )
                .frame(width: layout.width, height: layout.height)
                .position(x: layout.centerX, y: layout.centerY)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            Speedometer(
                speedKPH: hud.speedKPH,
                boosting: boosting,
                lang: lang,
                calm: calm
            )
            .padding(.trailing, 16)
            .padding(.bottom, 136)
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: .bottomTrailing
            )
            .allowsHitTesting(false)

            if phase == .countdown {
                countdownBadge
            }

            if hud.autopilot {
                autopilotBadge
            }
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                balloonChip
                lapPips
            }
            Spacer(minLength: 0)
            pauseButton
        }
    }

    private var balloonChip: some View {
        HStack(spacing: 8) {
            BalloonMark()
                .frame(width: 20, height: 26)

            Text("\(hud.balloons)")
                .font(Theme.Typography.title(22))
                .foregroundStyle(Tokens.ink)
                .monospacedDigit()

            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(7), spacing: 3), count: 5),
                spacing: 3
            ) {
                ForEach(0..<totalBalloons, id: \.self) { index in
                    Circle()
                        .fill(index < hud.balloons ? Tokens.red : Tokens.ink.opacity(0.16))
                        .frame(width: 7, height: 7)
                }
            }
            .frame(width: 47)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Tokens.cream.opacity(0.9))
                .shadow(color: Tokens.shadow, radius: 0, x: 0, y: 3)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("hud.balloons")
        .accessibilityLabel(L10n.key(.balloons, lang: lang))
        .accessibilityValue(
            L10n.format(.a11yCountValue, lang: lang, hud.balloons, totalBalloons)
        )
    }

    private var lapPips: some View {
        HStack(spacing: 6) {
            ForEach(0..<totalLaps, id: \.self) { index in
                Capsule()
                    .fill(index < hud.lap - 1 ? Tokens.gold : Tokens.cream.opacity(0.85))
                    .frame(width: 20, height: 9)
                    .overlay(
                        Capsule()
                            .stroke(Tokens.ink.opacity(0.4), lineWidth: 1.5)
                    )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            Capsule()
                .fill(Tokens.cream.opacity(0.9))
                .shadow(color: Tokens.shadow, radius: 0, x: 0, y: 3)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("hud.lap")
        .accessibilityLabel(L10n.key(.lap, lang: lang))
        .accessibilityValue(
            L10n.format(.a11yCountValue, lang: lang, hud.lap, totalLaps)
        )
    }

    private var pauseButton: some View {
        Button(action: onPause) {
            Image(systemName: "pause.fill")
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(Tokens.ink)
                .frame(width: 56, height: 56)
                .background(
                    Circle()
                        .fill(Tokens.cream)
                        .shadow(color: Tokens.shadow, radius: 0, x: 0, y: 4)
                )
                .overlay(
                    Circle()
                        .stroke(Tokens.ink, lineWidth: 2.5)
                )
        }
        .buttonStyle(.plain)
        .frame(width: 64, height: 64)
        .contentShape(Circle())
        .accessibilityIdentifier("hud.pause")
        .accessibilityLabel(L10n.key(.a11yPause, lang: lang))
    }

    // MARK: - Badges

    private var countdownBadge: some View {
        Text(countdown == 0 ? L10n.key(.hudGo, lang: lang) : "\(countdown)")
            .font(Theme.Typography.title(110))
            .foregroundStyle(Tokens.cream)
            .shadow(color: Tokens.ink.opacity(0.55), radius: 0, x: 0, y: 7)
            .accessibilityIdentifier("hud.countdown")
            .accessibilityLabel(
                countdown == 0
                    ? L10n.key(.hudGo, lang: lang)
                    : "\(countdown)"
            )
    }

    private var autopilotBadge: some View {
        Text(L10n.key(.hudAuto, lang: lang))
            .font(Theme.Typography.heading(15))
            .tracking(1.5)
            .foregroundStyle(Tokens.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(Tokens.gold))
            .overlay(Capsule().stroke(Tokens.ink, lineWidth: 2))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.top, 78)
            .accessibilityLabel(L10n.key(.autoSteering, lang: lang))
    }
}

/// A small original balloon mark: cream knot, red body, ink outline.
private struct BalloonMark: View {
    var body: some View {
        ZStack {
            Ellipse()
                .fill(Tokens.red)
            Ellipse()
                .stroke(Tokens.ink, lineWidth: 1.6)
            VStack {
                Spacer()
                Triangle()
                    .fill(Tokens.cream)
                    .overlay(Triangle().stroke(Tokens.ink, lineWidth: 1.2))
                    .frame(width: 8, height: 6)
                    .offset(y: -1)
            }
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
