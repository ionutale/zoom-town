import SwiftUI

/// Three short beats shown before a profile's first race and replayable from
/// the pause menu. The thumb animation is the teaching; nothing depends on the
/// child reading. Each step speaks its matching local voice line.
struct TutorialView: View {
    var advanced: Bool = false
    var calm: Bool = false
    var audio: AudioEngine? = nil
    var lang: Lang = .it
    let onDone: () -> Void

    private let voiceIDs = [
        "tutorial_steer",
        "tutorial_boost",
        "tutorial_balloons"
    ]

    @State private var step = 0
    @State private var thumbForward = false

    var body: some View {
        ZStack {
            Tokens.ink.opacity(0.5)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                stage
                    .frame(maxWidth: .infinity, minHeight: 200)

                Text(caption)
                    .font(Theme.Typography.heading(21))
                    .foregroundStyle(Tokens.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 280)
                    .accessibilityIdentifier("tutorial.caption")

                HStack {
                    HStack(spacing: 7) {
                        ForEach(0..<3, id: \.self) { index in
                            Circle()
                                .fill(index <= step ? Tokens.teal : Tokens.ink.opacity(0.16))
                                .frame(width: 10, height: 10)
                        }
                    }
                    .accessibilityHidden(true)

                    Spacer()

                    Button(action: next) {
                        HStack(spacing: 6) {
                            Text(
                                step < 2
                                    ? L10n.key(.next, lang: lang)
                                    : L10n.key(.startRacing, lang: lang)
                            )
                            .font(Theme.Typography.heading(18))
                            Image(systemName: step < 2 ? "chevron.right" : "play.fill")
                                .font(.system(size: 17, weight: .heavy))
                        }
                        .foregroundStyle(Tokens.ink)
                        .padding(.horizontal, 18)
                        .frame(height: 64)
                        .background(
                            Capsule()
                                .fill(Tokens.gold)
                                .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 4)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("tutorial.next")
                    .accessibilityLabel(
                        step < 2
                            ? L10n.key(.next, lang: lang)
                            : L10n.key(.startRacing, lang: lang)
                    )
                }
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Tokens.cream)
                    .shadow(color: Theme.Colors.shadow, radius: 12, x: 0, y: 7)
            )
            .overlay(alignment: .topTrailing) {
                Button {
                    Haptics.light()
                    audio?.play(.click)
                    onDone()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(Tokens.ink)
                        .frame(width: 48, height: 48)
                        .background(
                            Circle()
                                .fill(Tokens.white)
                                .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 3)
                        )
                }
                .buttonStyle(.plain)
                .frame(width: 64, height: 64)
                .contentShape(Circle())
                .accessibilityIdentifier("tutorial.skip")
                .accessibilityLabel(L10n.key(.skipTutorial, lang: lang))
                .offset(x: 6, y: -10)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tutorial.root")
        .accessibilityLabel(L10n.key(.tutorialTitle, lang: lang))
        .accessibilityValue(
            L10n.format(.a11yTutorialStep, lang: lang, step + 1)
        )
        .onAppear {
            startThumb()
            speakCurrentStep()
        }
    }

    @ViewBuilder
    private var stage: some View {
        switch step {
        case 0:
            if advanced {
                dragStage
            } else {
                steerStage
            }
        case 1:
            boostStage
        default:
            starStage
        }
    }

    // MARK: - Stages

    private var steerStage: some View {
        HStack(spacing: 26) {
            ghostSteer(systemName: "chevron.left", pressed: thumbForward)
            ghostSteer(systemName: "chevron.right", pressed: !thumbForward)
        }
    }

    private func ghostSteer(systemName: String, pressed: Bool) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Circle()
                .fill(pressed ? Tokens.cream2 : Tokens.yellow)
                .frame(width: 88, height: 88)
                .overlay(Circle().stroke(Tokens.ink, lineWidth: 2.5))
                .scaleEffect(pressed ? 0.95 : 1)
                .animation(calm ? nil : .easeInOut(duration: 0.9), value: pressed)

            Image(systemName: systemName)
                .font(.system(size: 32, weight: .heavy))
                .foregroundStyle(Tokens.ink)
                .frame(width: 88, height: 88)

            ThumbMark()
                .offset(x: 6, y: 6)
        }
    }

    private var dragStage: some View {
        VStack(spacing: 20) {
            Capsule()
                .fill(Tokens.ink.opacity(0.14))
                .frame(width: 230, height: 62)
                .overlay(
                    Capsule()
                        .fill(Tokens.teal)
                        .frame(width: 58, height: 46)
                        .overlay(Capsule().stroke(Tokens.ink, lineWidth: 2.5))
                        .offset(x: thumbForward ? 58 : -58)
                        .animation(calm ? nil : .easeInOut(duration: 1.1), value: thumbForward)
                )

            HStack(spacing: 84) {
                Image(systemName: "chevron.left")
                Image(systemName: "chevron.right")
            }
            .font(.system(size: 26, weight: .heavy))
            .foregroundStyle(Tokens.inkSoft)
        }
    }

    private var boostStage: some View {
        HStack(spacing: 12) {
            BalloonTutorialMark()
                .offset(y: thumbForward ? -7 : 0)
                .animation(calm ? nil : .easeInOut(duration: 1.3), value: thumbForward)

            Image(systemName: "arrow.right")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Tokens.inkSoft)

            RoundedRectangle(cornerRadius: 10)
                .fill(Tokens.ink.opacity(0.14))
                .frame(width: 26, height: 78)
                .overlay(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Tokens.gold)
                        .frame(width: 18, height: thumbForward ? 66 : 30)
                        .padding(.bottom, 4)
                        .animation(calm ? nil : .easeInOut(duration: 1.3), value: thumbForward)
                }

            Image(systemName: "arrow.right")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Tokens.inkSoft)

            ZStack {
                Circle()
                    .fill(Tokens.yellow)
                    .frame(width: 82, height: 82)
                    .overlay(Circle().stroke(Tokens.ink, lineWidth: 2.5))
                    .scaleEffect(thumbForward ? 1.06 : 1)
                    .animation(calm ? nil : .easeInOut(duration: 1.3), value: thumbForward)
                Image(systemName: "bolt.fill")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(Tokens.ink)
                ThumbMark()
                    .offset(x: 30, y: 30)
            }
        }
    }

    private var starStage: some View {
        ZStack {
            HStack(spacing: 18) {
                ForEach(0..<3, id: \.self) { index in
                    StarShape()
                        .fill(Tokens.gold)
                        .overlay(StarShape().stroke(Tokens.ink, lineWidth: 2))
                        .frame(width: 62, height: 62)
                        .scaleEffect(thumbForward ? 1 : 0.82)
                        .animation(
                            calm ? nil : .easeInOut(duration: 1.0).delay(Double(index) * 0.16),
                            value: thumbForward
                        )
                }
            }

            HStack(spacing: 72) {
                BalloonTutorialMark()
                    .scaleEffect(0.7)
                    .offset(y: thumbForward ? -54 : -44)
                    .animation(calm ? nil : .easeInOut(duration: 1.4), value: thumbForward)
                BalloonTutorialMark()
                    .scaleEffect(0.56)
                    .offset(x: 18, y: thumbForward ? -58 : -38)
                    .animation(calm ? nil : .easeInOut(duration: 1.1), value: thumbForward)
            }
        }
    }

    // MARK: - Copy and actions

    private var caption: String {
        switch step {
        case 0:
            return L10n.key(
                advanced ? .tutorialCaptionDrag : .tutorialCaptionSteer,
                lang: lang
            )
        case 1:
            return L10n.key(.tutorialCaptionBoost, lang: lang)
        default:
            return L10n.key(.tutorialCaptionStars, lang: lang)
        }
    }

    private func next() {
        Haptics.light()
        audio?.play(.click)
        if step < 2 {
            withAnimation(Theme.Motion.pop(calm: calm)) {
                step += 1
            }
            speakCurrentStep()
        } else {
            onDone()
        }
    }

    private func speakCurrentStep() {
        guard voiceIDs.indices.contains(step) else { return }
        audio?.play(.voice(voiceID: voiceIDs[step], lang: lang))
    }

    private func startThumb() {
        guard !calm else { return }
        withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
            thumbForward = true
        }
    }
}

private struct ThumbMark: View {
    var body: some View {
        Circle()
            .fill(Color(hex: 0xF2B28B))
            .frame(width: 30, height: 30)
            .overlay(
                Circle()
                    .stroke(Tokens.ink.opacity(0.22), lineWidth: 2)
            )
    }
}

private struct BalloonTutorialMark: View {
    var body: some View {
        VStack(spacing: -2) {
            ZStack {
                Ellipse()
                    .fill(Tokens.red)
                    .frame(width: 38, height: 50)
                Ellipse()
                    .stroke(Tokens.ink, lineWidth: 2)
                    .frame(width: 38, height: 50)
            }
            TriangleDown()
                .fill(Tokens.cream)
                .overlay(TriangleDown().stroke(Tokens.ink, lineWidth: 1.3))
                .frame(width: 9, height: 7)
        }
    }
}

private struct TriangleDown: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
