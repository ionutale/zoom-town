import SwiftUI

/// The first screen: one shape per child, three slots, no names and no typing.
/// The three shapes are the three profile slots, exactly like the web picker.
struct ProfilePicker: View {
    let model: AppModel

    private var lang: Lang { model.settings.lang }

    var body: some View {
        ZStack {
            Theme.skyGradient
                .ignoresSafeArea()

            VStack(spacing: 30) {
                title
                slots
                Text(L10n.key(.pickShape, lang: lang))
                    .font(Theme.Typography.body(18))
                    .foregroundStyle(Theme.Colors.textOnDark)
            }
            .padding(.horizontal, Theme.Layout.spacing)

            VStack {
                HStack {
                    Spacer()
                    settingsButton
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                Spacer()
            }
        }
    }

    private var title: some View {
        Text("ZOOM\nTOWN")
            .font(Theme.Typography.title(64))
            .foregroundStyle(Theme.Colors.textOnDark)
            .multilineTextAlignment(.center)
            .lineSpacing(-6)
            .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 6)
            .accessibilityAddTraits(.isHeader)
            .accessibilityLabel("Zoom Town")
            .accessibilityIdentifier("ZoomTown.Title")
    }

    private var slots: some View {
        HStack(spacing: 12) {
            ForEach(Array(AvatarID.allCases.enumerated()), id: \.element) { slot, avatar in
                slotButton(slot: slot, avatar: avatar)
            }
        }
    }

    private func slotButton(slot: Int, avatar: AvatarID) -> some View {
        let profile = model.save.profiles.indices.contains(slot)
            ? model.save.profiles[slot]
            : nil
        return Button {
            Haptics.light()
            model.audio.play(.click)
            model.audio.play(
                .voice(voiceID: "pick_driver", lang: lang)
            )
            if profile == nil {
                model.createProfile(avatar: avatar)
            } else {
                model.selectProfile(slot: slot)
            }
        } label: {
            VStack(spacing: 8) {
                avatarDisc(avatar: avatar, isNew: profile == nil)
                if let profile {
                    StarRowView(stars: profile.bestStars, size: 18, lang: lang)
                } else {
                    Circle()
                        .fill(Tokens.teal)
                        .frame(width: 9, height: 9)
                }
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Tokens.cream.opacity(profile == nil ? 0.72 : 0.94))
                    .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile.\(avatar.rawValue)")
        .accessibilityLabel(L10n.avatarName(avatar, lang: lang))
        .accessibilityValue(
            profile == nil
                ? L10n.key(.newProfile, lang: lang)
                : L10n.format(.a11yStars, lang: lang, profile?.bestStars ?? 0)
        )
    }

    private func avatarDisc(avatar: AvatarID, isNew: Bool) -> some View {
        ZStack {
            Circle()
                .fill(isNew ? Tokens.cream : Tokens.white)
                .frame(width: 84, height: 84)
                .overlay(
                    Circle()
                        .stroke(avatarColor(avatar), lineWidth: 4)
                )

            AvatarIconView(avatar: avatar, size: 52)
                .opacity(isNew ? 0.55 : 1)

            if isNew {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(Tokens.cream)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Tokens.teal))
                    .overlay(Circle().stroke(Tokens.white, lineWidth: 3))
                    .offset(x: 30, y: 30)
            }
        }
        .frame(width: 90, height: 90)
    }

    private var settingsButton: some View {
        Button {
            Haptics.light()
            model.audio.play(.click)
            model.openSettings(returnTo: .profiles)
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .frame(width: 54, height: 54)
                .background(
                    Circle()
                        .fill(Tokens.cream.opacity(0.88))
                        .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 4)
                )
        }
        .buttonStyle(.plain)
        .frame(width: 64, height: 64)
        .contentShape(Circle())
        .accessibilityIdentifier("settings.open")
        .accessibilityLabel(L10n.key(.settings, lang: lang))
        .accessibilityHint(L10n.key(.a11yOpensSettings, lang: lang))
    }

    private func avatarColor(_ avatar: AvatarID) -> Color {
        switch avatar {
        case .star: Tokens.gold
        case .flower: Tokens.pink
        case .moon: Tokens.blue
        }
    }
}

/// The three original shape avatars. Built from plain paths, never emoji.
struct AvatarIconView: View {
    let avatar: AvatarID
    let size: CGFloat

    var body: some View {
        ZStack {
            switch avatar {
            case .star:
                StarShape()
                    .fill(Tokens.gold)
                    .overlay(StarShape().stroke(Tokens.ink, lineWidth: 2))
                    .padding(size * 0.06)
            case .flower:
                FlowerShape()
                    .fill(Tokens.pink)
                Circle()
                    .fill(Tokens.gold)
                    .frame(width: size * 0.34, height: size * 0.34)
                    .overlay(Circle().stroke(Tokens.ink, lineWidth: 2))
            case .moon:
                CrescentShape()
                    .fill(Tokens.blue, style: FillStyle(eoFill: true))
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(Tokens.ink, lineWidth: 2)
                    )
                    .padding(size * 0.06)
            }
        }
        .frame(width: size, height: size)
    }
}

/// A filled star row used on the profile cards, the garage and the results.
struct StarRowView: View {
    let stars: Int
    let size: CGFloat
    var lang: Lang = .it

    var body: some View {
        HStack(spacing: size * 0.18) {
            ForEach(0..<3, id: \.self) { index in
                StarShape()
                    .fill(index < stars ? Tokens.gold : Tokens.ink.opacity(0.14))
                    .overlay(
                        StarShape()
                            .stroke(index < stars ? Tokens.ink : Tokens.ink.opacity(0.28),
                                    lineWidth: 1.4)
                    )
                    .frame(width: size, height: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.key(.stars, lang: lang))
        .accessibilityValue(L10n.format(.a11yStarsValue, lang: lang, stars))
    }
}

/// Five-point star with the same proportions as the web mark.
struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.44
        var path = Path()
        for index in 0..<10 {
            let radius = index.isMultiple(of: 2) ? outer : inner
            let angle = -Double.pi / 2 + Double(index) * Double.pi / 5
            let point = CGPoint(
                x: centre.x + CGFloat(cos(angle)) * radius,
                y: centre.y + CGFloat(sin(angle)) * radius
            )
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

/// Five soft petals around a centre; no emoji flowers.
struct FlowerShape: Shape {
    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        for index in 0..<5 {
            let angle = Double(index) * 2 * Double.pi / 5 - Double.pi / 2
            let petalCentre = CGPoint(
                x: centre.x + CGFloat(cos(angle)) * radius * 0.5,
                y: centre.y + CGFloat(sin(angle)) * radius * 0.5
            )
            let petal = CGRect(
                x: petalCentre.x - radius * 0.36,
                y: petalCentre.y - radius * 0.36,
                width: radius * 0.72,
                height: radius * 0.72
            )
            path.addEllipse(in: petal)
        }
        return path
    }
}

/// A crescent made from two circles with the even-odd rule.
struct CrescentShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addEllipse(in: rect)
        path.addEllipse(
            in: rect
                .insetBy(dx: rect.width * 0.02, dy: rect.height * 0.02)
                .offsetBy(dx: rect.width * 0.36, dy: -rect.height * 0.12)
        )
        return path
    }
}
