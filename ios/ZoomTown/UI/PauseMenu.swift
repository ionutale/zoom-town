import SwiftUI

/// The race pause card: resume, restart, replay the tutorial, mute and go home.
/// It replaces the minimal Task 8 overlay; the race itself stays frozen behind.
struct PauseMenu: View {
    let sound: Bool
    var lang: Lang = .it
    let onResume: () -> Void
    let onRestart: () -> Void
    let onTutorial: () -> Void
    let onSound: () -> Void
    let onHome: () -> Void

    var body: some View {
        ZStack {
            Tokens.ink.opacity(0.52)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Text(L10n.key(.paused, lang: lang))
                    .font(Theme.Typography.title(30))
                    .foregroundStyle(Tokens.ink)
                    .accessibilityAddTraits(.isHeader)

                Button {
                    Haptics.light()
                    onResume()
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 40, weight: .heavy))
                        .foregroundStyle(Tokens.ink)
                        .frame(width: 94, height: 94)
                        .background(
                            Circle()
                                .fill(Tokens.teal)
                                .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 6)
                        )
                        .overlay(Circle().stroke(Tokens.ink, lineWidth: 3))
                }
                .buttonStyle(.plain)
                .frame(width: 110, height: 110)
                .contentShape(Circle())
                .accessibilityIdentifier("pause.resume")
                .accessibilityLabel(L10n.key(.resume, lang: lang))

                HStack(spacing: 12) {
                    smallButton(
                        systemName: "arrow.counterclockwise",
                        identifier: "pause.restart",
                        label: L10n.key(.restart, lang: lang),
                        action: onRestart
                    )
                    smallButton(
                        systemName: "questionmark",
                        identifier: "pause.tutorial",
                        label: L10n.key(.tutorial, lang: lang),
                        action: onTutorial
                    )
                    smallButton(
                        systemName: sound ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        identifier: "pause.sound",
                        label: sound
                            ? L10n.key(.mute, lang: lang)
                            : L10n.key(.unmute, lang: lang),
                        action: onSound
                    )
                    smallButton(
                        systemName: "house.fill",
                        identifier: "pause.home",
                        label: L10n.key(.home, lang: lang),
                        action: onHome
                    )
                }
                .padding(.top, 2)
            }
            .padding(22)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Tokens.cream)
                    .shadow(color: Theme.Colors.shadow, radius: 14, x: 0, y: 8)
            )
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel(L10n.key(.paused, lang: lang))
    }

    private func smallButton(
        systemName: String,
        identifier: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .frame(width: 58, height: 58)
                .background(
                    Circle()
                        .fill(Tokens.white)
                        .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 4)
                )
        }
        .buttonStyle(.plain)
        .frame(width: 64, height: 64)
        .contentShape(Circle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }
}
