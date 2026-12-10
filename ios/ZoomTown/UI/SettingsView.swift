import SwiftUI

/// Device settings plus per-profile reset. Every change is written through the
/// model, so it survives a relaunch. The Full game card opens the parent-facing
/// store sheet; the Game Center row opens Apple's standard dashboard; the
/// iCloud row reports the optional progress sync without a sign-in flow.
struct SettingsView: View {
    let model: AppModel

    private var isFullGame: Bool { model.entitlement == .full }
    private var lang: Lang { model.settings.lang }

    var body: some View {
        ZStack {
            Theme.skyGradient
                .ignoresSafeArea()

            VStack(spacing: 10) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        soundRow
                        musicRow
                        effectsRow
                        languageRow
                        motionRow
                        advancedRow
                        fullGameRow
                        restoreRow
                        gameCenterRow
                        CloudStatusView(status: model.cloudStatus, lang: lang)
                        if let message = model.storeMessage {
                            Text(message)
                                .font(Theme.Typography.body(15))
                                .foregroundStyle(Tokens.red)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("settings.storeMessage")
                        }
                        resetSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .task {
            await model.loadFullGameProduct()
        }
        .sheet(
            isPresented: Binding(
                get: { model.showGameCenter },
                set: { model.showGameCenter = $0 }
            ),
            onDismiss: {
                Task { await model.startGameCenter() }
            }
        ) {
            GameCenterView()
        }
    }

    private var header: some View {
        ZStack {
            Text(L10n.key(.settings, lang: lang))
                .font(Theme.Typography.title(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("settings.title")

            HStack {
                Button {
                    Haptics.light()
                    model.closeSettings()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                        .frame(width: 50, height: 50)
                        .background(
                            Circle()
                                .fill(Tokens.cream.opacity(0.9))
                                .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 4)
                        )
                }
                .buttonStyle(.plain)
                .frame(width: 64, height: 64)
                .contentShape(Circle())
                .accessibilityIdentifier("settings.close")
                .accessibilityLabel(L10n.key(.closeSettings, lang: lang))

                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    // MARK: - Rows

    private var soundRow: some View {
        settingsRow(
            icon: model.settings.sound ? "speaker.wave.2.fill" : "speaker.slash.fill",
            title: L10n.key(.sound, lang: lang),
            identifier: "settings.sound.row"
        ) {
            Toggle("", isOn: boolBinding(\.sound))
                .labelsHidden()
                .tint(Tokens.teal)
                .frame(minWidth: 64, minHeight: 64)
                .accessibilityIdentifier("settings.sound")
                .accessibilityLabel(L10n.key(.sound, lang: lang))
                .accessibilityHint(L10n.key(.toggleSound, lang: lang))
        }
    }

    private var musicRow: some View {
        settingsRow(
            icon: "music.note",
            title: L10n.key(.music, lang: lang),
            identifier: "settings.music.row"
        ) {
            Slider(value: doubleBinding(\.musicVolume), in: 0...1)
                .tint(Tokens.teal)
                .frame(width: 140, height: 64)
                .accessibilityIdentifier("settings.music")
                .accessibilityLabel(L10n.key(.musicVolume, lang: lang))
        }
    }

    private var effectsRow: some View {
        settingsRow(
            icon: "sparkles",
            title: L10n.key(.effects, lang: lang),
            identifier: "settings.effects.row"
        ) {
            Slider(value: doubleBinding(\.effectsVolume), in: 0...1)
                .tint(Tokens.teal)
                .frame(width: 140, height: 64)
                .accessibilityIdentifier("settings.effects")
                .accessibilityLabel(L10n.key(.effectsVolume, lang: lang))
        }
    }

    private var languageRow: some View {
        settingsRow(
            icon: "character.book.closed.fill",
            title: L10n.key(.language, lang: lang),
            identifier: "settings.language.row"
        ) {
            HStack(spacing: 4) {
                languagePill(.it, label: "IT")
                languagePill(.en, label: "EN")
            }
            .padding(4)
            .background(Capsule().fill(Tokens.ink.opacity(0.1)))
        }
    }

    private func languagePill(_ lang: Lang, label: String) -> some View {
        let isSelected = model.settings.lang == lang
        return Button {
            Haptics.light()
            model.updateSettings { $0.lang = lang }
        } label: {
            Text(label)
                .font(Theme.Typography.heading(15))
                .foregroundStyle(Tokens.ink)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(
                    Capsule()
                        .fill(isSelected ? Tokens.white : .clear)
                )
                .frame(minWidth: 64, minHeight: 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.lang.\(lang.rawValue)")
        .accessibilityLabel(L10n.languageName(lang, lang: self.lang))
        .accessibilityValue(
            isSelected
                ? L10n.key(.selected, lang: self.lang)
                : L10n.key(.notSelected, lang: self.lang)
        )
    }

    private var motionRow: some View {
        settingsRow(
            icon: "figure.walk.motion",
            title: L10n.key(.calmCamera, lang: lang),
            identifier: "settings.reducedMotion.row"
        ) {
            Toggle("", isOn: boolBinding(\.reducedMotion))
                .labelsHidden()
                .tint(Tokens.teal)
                .frame(minWidth: 64, minHeight: 64)
                .accessibilityIdentifier("settings.reducedMotion")
                .accessibilityLabel(L10n.key(.calmCamera, lang: lang))
                .accessibilityHint(L10n.key(.toggleMotion, lang: lang))
        }
    }

    private var advancedRow: some View {
        settingsRow(
            icon: "hand.draw.fill",
            title: L10n.key(.advancedDriving, lang: lang),
            identifier: "settings.advanced.row"
        ) {
            Toggle("", isOn: boolBinding(\.advancedDriving))
                .labelsHidden()
                .tint(Tokens.teal)
                .frame(minWidth: 64, minHeight: 64)
                .accessibilityIdentifier("settings.advanced")
                .accessibilityLabel(L10n.key(.advancedDriving, lang: lang))
                .accessibilityHint(L10n.key(.toggleAdvanced, lang: lang))
        }
    }

    private var fullGameRow: some View {
        Button {
            Haptics.light()
            model.audio.play(.click)
            model.showFullGame = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isFullGame ? "checkmark.seal.fill" : "lock.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(isFullGame ? Tokens.teal : Tokens.inkSoft)
                    .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.key(.fullGame, lang: lang))
                        .font(Theme.Typography.heading(18))
                        .foregroundStyle(Tokens.ink)
                    Text(
                        isFullGame
                            ? L10n.key(.allUnlocked, lang: lang)
                            : L10n.key(.allTracksAndCars, lang: lang)
                    )
                    .font(Theme.Typography.body(13))
                    .foregroundStyle(Tokens.inkSoft)
                }

                Spacer()

                Text(
                    isFullGame
                        ? L10n.key(.unlocked, lang: lang)
                        : (model.fullGamePrice ?? L10n.key(.view, lang: lang))
                )
                .font(Theme.Typography.heading(14))
                .foregroundStyle(isFullGame ? Tokens.teal : Tokens.blue)
                .monospacedDigit()
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Tokens.ink.opacity(0.08)))
            }
            .padding(.horizontal, 14)
            .frame(height: 68)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Tokens.cream.opacity(0.78))
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.fullGame")
        .accessibilityLabel(L10n.key(.fullGame, lang: lang))
        .accessibilityValue(
            isFullGame
                ? L10n.key(.unlocked, lang: lang)
                : L10n.key(.locked, lang: lang)
        )
    }

    private var restoreRow: some View {
        Button {
            Haptics.light()
            model.audio.play(.click)
            Task { await model.restorePurchases() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Tokens.blue)
                    .frame(width: 38, height: 38)

                Text(L10n.key(.restore, lang: lang))
                    .font(Theme.Typography.heading(18))
                    .foregroundStyle(Tokens.ink)

                Spacer()

                if model.storeBusy {
                    ProgressView()
                        .tint(Tokens.blue)
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Tokens.cream.opacity(0.78))
            )
        }
        .buttonStyle(.plain)
        .disabled(model.storeBusy)
        .accessibilityIdentifier("settings.restore")
        .accessibilityLabel(L10n.key(.restore, lang: lang))
    }

    private var gameCenterRow: some View {
        Button {
            Haptics.light()
            model.audio.play(.click)
            // Never await authentication here: a stalled GameKit callback must
            // not leave the "Sign in" row doing nothing.
            model.openGameCenter()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Tokens.blue)
                    .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.key(.gameCenter, lang: lang))
                        .font(Theme.Typography.heading(18))
                        .foregroundStyle(Tokens.ink)
                    Text(
                        model.gameCenterAuthenticated
                            ? L10n.key(.signedIn, lang: lang)
                            : L10n.key(.optional, lang: lang)
                    )
                    .font(Theme.Typography.body(13))
                    .foregroundStyle(Tokens.inkSoft)
                }

                Spacer()

                Text(
                    model.gameCenterAuthenticated
                        ? L10n.key(.openApp, lang: lang)
                        : L10n.key(.signIn, lang: lang)
                )
                .font(Theme.Typography.heading(14))
                .foregroundStyle(Tokens.blue)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Tokens.ink.opacity(0.08)))
            }
            .padding(.horizontal, 14)
            .frame(height: 68)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Tokens.cream.opacity(0.78))
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.gameCenter")
        .accessibilityLabel(L10n.key(.gameCenter, lang: lang))
        .accessibilityValue(
            model.gameCenterAuthenticated
                ? L10n.key(.signedIn, lang: lang)
                : L10n.key(.signedOut, lang: lang)
        )
    }

    @ViewBuilder
    private var resetSection: some View {
        let occupied = model.save.profiles.indices.filter {
            model.save.profiles[$0] != nil
        }

        if !occupied.isEmpty {
            VStack(spacing: 8) {
                ForEach(occupied, id: \.self) { slot in
                    if let profile = model.save.profiles[slot] {
                        HoldResetButton(
                            identifier: "settings.reset.\(slot)",
                            title: L10n.format(
                                .resetTitle,
                                lang: lang,
                                L10n.avatarName(profile.avatar, lang: lang)
                            ),
                            lang: lang,
                            onReset: {
                                model.resetProfile(slot: slot)
                            }
                        )
                    }
                }
            }
            .padding(.top, 6)
        }
    }

    // MARK: - Helpers

    private func settingsRow<Control: View>(
        icon: String,
        title: String,
        identifier: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Tokens.ink)
                .frame(width: 38, height: 38)

            Text(title)
                .font(Theme.Typography.heading(18))
                .foregroundStyle(Tokens.ink)

            Spacer(minLength: 8)
            control()
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 66)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Tokens.cream.opacity(0.9))
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    private func boolBinding(_ keyPath: WritableKeyPath<Settings, Bool>) -> Binding<Bool> {
        Binding(
            get: { model.settings[keyPath: keyPath] },
            set: { value in
                guard model.settings[keyPath: keyPath] != value else { return }
                Haptics.light()
                model.updateSettings { $0[keyPath: keyPath] = value }
            }
        )
    }

    private func doubleBinding(_ keyPath: WritableKeyPath<Settings, Double>) -> Binding<Double> {
        Binding(
            get: { model.settings[keyPath: keyPath] },
            set: { value in
                model.updateSettings { $0[keyPath: keyPath] = value }
            }
        )
    }
}

/// A reset control that only fires after a deliberate three-second hold. The
/// red fill shows how far the hold has got, so the child can let go.
struct HoldResetButton: View {
    let identifier: String
    let title: String
    var lang: Lang = .it
    let onReset: () -> Void

    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Tokens.ink.opacity(0.72))

            GeometryReader { proxy in
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Tokens.red)
                    .frame(width: proxy.size.width * progress)
            }

            HStack(spacing: 10) {
                Image(systemName: "trash.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Tokens.cream)

                Text(title)
                    .font(Theme.Typography.heading(16))
                    .foregroundStyle(Tokens.cream)

                Spacer()

                Text(L10n.key(.hold3s, lang: lang))
                    .font(Theme.Typography.body(12))
                    .foregroundStyle(Tokens.cream.opacity(0.9))
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Tokens.ink.opacity(0.18), lineWidth: 2)
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onLongPressGesture(
            minimumDuration: 3,
            maximumDistance: 26
        ) {
            reset()
        } onPressingChanged: { pressing in
            withAnimation(pressing ? .linear(duration: 3) : .easeOut(duration: 0.2)) {
                progress = pressing ? 1 : 0
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
        .accessibilityValue(L10n.key(.a11yHoldReset, lang: lang))
        .accessibilityHint(L10n.key(.a11yHoldReset, lang: lang))
        // VoiceOver cannot perform a three-second hold, so the same reset is a
        // direct custom action. A sighted child still needs the deliberate hold.
        .accessibilityAction(named: Text(L10n.key(.a11yResetNow, lang: lang))) {
            reset()
        }
    }

    private func reset() {
        Haptics.medium()
        progress = 0
        onReset()
    }
}
