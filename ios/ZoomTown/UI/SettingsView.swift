import SwiftUI

/// Device settings plus per-profile reset. Every change is written through the
/// model, so it survives a relaunch. The Full game card opens the parent-facing
/// store sheet; the Game Center row opens Apple's standard dashboard; the
/// iCloud row reports the optional progress sync without a sign-in flow.
struct SettingsView: View {
    let model: AppModel

    private var isFullGame: Bool { model.entitlement == .full }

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
                        CloudStatusView(status: model.cloudStatus)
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
            Text("Settings")
                .font(Theme.Typography.title(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityIdentifier("settings.title")

            HStack {
                Button {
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
                .accessibilityLabel("Close settings")

                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    // MARK: - Rows

    private var soundRow: some View {
        settingsRow(icon: model.settings.sound ? "speaker.wave.2.fill" : "speaker.slash.fill",
                    title: "Sound") {
            Toggle("", isOn: boolBinding(\.sound))
                .labelsHidden()
                .tint(Tokens.teal)
                .accessibilityIdentifier("settings.sound")
                .accessibilityLabel("Sound")
        }
    }

    private var musicRow: some View {
        settingsRow(icon: "music.note", title: "Music") {
            Slider(value: doubleBinding(\.musicVolume), in: 0...1)
                .tint(Tokens.teal)
                .frame(width: 140)
                .accessibilityIdentifier("settings.music")
                .accessibilityLabel("Music volume")
        }
    }

    private var effectsRow: some View {
        settingsRow(icon: "sparkles", title: "Effects") {
            Slider(value: doubleBinding(\.effectsVolume), in: 0...1)
                .tint(Tokens.teal)
                .frame(width: 140)
                .accessibilityIdentifier("settings.effects")
                .accessibilityLabel("Effects volume")
        }
    }

    private var languageRow: some View {
        settingsRow(icon: "character.book.closed.fill", title: "Language") {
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
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.lang.\(lang.rawValue)")
        .accessibilityLabel(label == "IT" ? "Italian" : "English")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    private var motionRow: some View {
        settingsRow(icon: "figure.walk.motion", title: "Calm camera") {
            Toggle("", isOn: boolBinding(\.reducedMotion))
                .labelsHidden()
                .tint(Tokens.teal)
                .accessibilityIdentifier("settings.reducedMotion")
                .accessibilityLabel("Calm camera")
        }
    }

    private var advancedRow: some View {
        settingsRow(icon: "hand.draw.fill", title: "Advanced driving") {
            Toggle("", isOn: boolBinding(\.advancedDriving))
                .labelsHidden()
                .tint(Tokens.teal)
                .accessibilityIdentifier("settings.advanced")
                .accessibilityLabel("Advanced driving")
        }
    }

    private var fullGameRow: some View {
        Button {
            model.audio.play(.click)
            model.showFullGame = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isFullGame ? "checkmark.seal.fill" : "lock.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(isFullGame ? Tokens.teal : Tokens.inkSoft)
                    .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Full game")
                        .font(Theme.Typography.heading(18))
                        .foregroundStyle(Tokens.ink)
                    Text(isFullGame ? "All tracks and cars unlocked" : "All six tracks and five cars")
                        .font(Theme.Typography.body(13))
                        .foregroundStyle(Tokens.inkSoft)
                }

                Spacer()

                Text(isFullGame ? "Unlocked" : (model.fullGamePrice ?? "View"))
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
        .accessibilityLabel("Full game")
        .accessibilityValue(isFullGame ? "Unlocked" : "Locked")
    }

    private var restoreRow: some View {
        Button {
            model.audio.play(.click)
            Task { await model.restorePurchases() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Tokens.blue)
                    .frame(width: 38, height: 38)

                Text("Restore Purchases")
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
        .accessibilityLabel("Restore Purchases")
    }

    private var gameCenterRow: some View {
        Button {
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
                    Text("Game Center")
                        .font(Theme.Typography.heading(18))
                        .foregroundStyle(Tokens.ink)
                    Text(model.gameCenterAuthenticated ? "Signed in" : "Optional")
                        .font(Theme.Typography.body(13))
                        .foregroundStyle(Tokens.inkSoft)
                }

                Spacer()

                Text(model.gameCenterAuthenticated ? "Open" : "Sign in")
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
        .accessibilityLabel("Game Center")
        .accessibilityValue(model.gameCenterAuthenticated ? "Signed in" : "Signed out")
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
                            title: "Reset \(avatarLabel(profile.avatar)) profile",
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
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Tokens.cream.opacity(0.9))
        )
    }

    private func boolBinding(_ keyPath: WritableKeyPath<Settings, Bool>) -> Binding<Bool> {
        Binding(
            get: { model.settings[keyPath: keyPath] },
            set: { value in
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

    private func avatarLabel(_ avatar: AvatarID) -> String {
        switch avatar {
        case .star: "star"
        case .flower: "flower"
        case .moon: "moon"
        }
    }
}

/// A reset control that only fires after a deliberate three-second hold. The
/// red fill shows how far the hold has got, so the child can let go.
struct HoldResetButton: View {
    let identifier: String
    let title: String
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

                Text("Hold 3s")
                    .font(Theme.Typography.body(12))
                    .foregroundStyle(Tokens.cream.opacity(0.9))
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 62)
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
            progress = 0
            onReset()
        } onPressingChanged: { pressing in
            withAnimation(pressing ? .linear(duration: 3) : .easeOut(duration: 0.2)) {
                progress = pressing ? 1 : 0
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
        .accessibilityValue("Hold three seconds to reset")
    }
}
