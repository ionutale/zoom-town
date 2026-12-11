import SwiftUI

/// The child's garage: choose a car, choose a circuit, then GO. Everything is
/// visible; paid content carries a lock until the Full unlock is owned. A
/// locked tap opens the parent-facing unlock sheet. The tutorial sits here,
/// before the very first race.
struct GarageView: View {
    let model: AppModel

    @State private var showTutorial = false

    private var lang: Lang { model.settings.lang }

    var body: some View {
        ZStack {
            Theme.skyGradient
                .ignoresSafeArea()

            if let profile = model.activeProfile {
                content(profile: profile)
            }

            if showTutorial {
                TutorialView(
                    advanced: model.settings.advancedDriving,
                    calm: model.settings.reducedMotion,
                    audio: model.audio,
                    lang: model.settings.lang,
                    onDone: {
                        showTutorial = false
                        model.markTutorialSeen()
                        model.startRace()
                    }
                )
            }
        }
        .onAppear {
            // A reset from settings can clear the active profile while the
            // garage is behind it. Never show a garage with no way back.
            if model.activeProfile == nil {
                model.route = .profiles
            }
        }
        .task {
            // The Full game card shows the real StoreKit price; a load failure
            // leaves the game playable and the sheet offers a retry.
            await model.loadFullGameProduct()
        }
    }

    private func content(profile: Profile) -> some View {
        VStack(spacing: 10) {
            header(profile: profile)
            carPicker(profile: profile)
            trackSection
            if model.entitlement == .free {
                fullGameCard
            }
            goButton
        }
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private func header(profile: Profile) -> some View {
        HStack(spacing: 12) {
            roundButton(
                systemName: "chevron.left",
                identifier: "garage.back",
                label: L10n.key(.back, lang: lang)
            ) {
                model.route = .profiles
            }

            HStack(spacing: 8) {
                AvatarIconView(avatar: profile.avatar, size: 30)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Tokens.white))
                StarRowView(stars: profile.bestStars, size: 20, lang: lang)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(Tokens.cream.opacity(0.86))
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel(L10n.key(.yourStars, lang: lang))
            .accessibilityValue(
                L10n.format(.a11yStarsValue, lang: lang, profile.bestStars)
            )

            Spacer(minLength: 0)

            roundButton(
                systemName: "gearshape.fill",
                identifier: "settings.open",
                label: L10n.key(.settings, lang: lang)
            ) {
                model.openSettings(returnTo: .garage)
            }
        }
        .padding(.horizontal, 16)
    }

    private func carPicker(profile: Profile) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(CarID.allCases, id: \.self) { id in
                    carCard(id, profile: profile)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .frame(height: 132)
        .demoScrollAnchor(model.isDemoLaunch)
        .accessibilityIdentifier("garage.cars")
    }

    private func carCard(_ id: CarID, profile: Profile) -> some View {
        let unlocked = availableCars(for: model.entitlement).contains(id)
        let isSelected = profile.selectedCar == id
        return Button {
            Haptics.light()
            model.audio.play(.click)
            if unlocked {
                model.selectCar(id)
            } else {
                model.showFullGame = true
            }
        } label: {
            VStack(spacing: 7) {
                CarMark(car: id)
                    .frame(width: 78, height: 54)
                    .opacity(unlocked ? 1 : 0.5)

                Text(id.displayName(lang))
                    .font(Theme.Typography.heading(14))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(width: 104, height: 116)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Tokens.cream.opacity(isSelected ? 0.98 : 0.72))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(isSelected ? Tokens.teal : .clear, lineWidth: 4)
            )
            .overlay(alignment: .topTrailing) {
                if !unlocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.cream)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Tokens.ink.opacity(0.82)))
                        .padding(7)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("garage.car.\(id.rawValue)")
        .accessibilityLabel(id.displayName(lang))
        .accessibilityValue(
            unlocked
                ? (isSelected
                    ? L10n.key(.selected, lang: lang)
                    : L10n.key(.notSelected, lang: lang))
                : L10n.key(.locked, lang: lang)
        )
        .accessibilityHint(
            unlocked ? "" : L10n.key(.a11yOpensFullGame, lang: lang)
        )
    }

    private var trackSection: some View {
        VStack(spacing: 2) {
            Text(L10n.key(.circuit, lang: lang))
                .font(Theme.Typography.heading(16))
                .foregroundStyle(Tokens.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 20)
                .accessibilityAddTraits(.isHeader)

            TrackPicker(model: model)
        }
    }

    private var fullGameCard: some View {
        Button {
            Haptics.light()
            model.audio.play(.click)
            model.showFullGame = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Tokens.inkSoft)
                    .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.key(.fullGame, lang: lang))
                        .font(Theme.Typography.heading(16))
                        .foregroundStyle(Tokens.ink)
                    Text(L10n.key(.allTracksAndCars, lang: lang))
                        .font(Theme.Typography.body(12))
                        .foregroundStyle(Tokens.inkSoft)
                }

                Spacer(minLength: 6)

                Text(model.fullGamePrice ?? L10n.key(.view, lang: lang))
                    .font(Theme.Typography.heading(15))
                    .foregroundStyle(Tokens.ink)
                    .monospacedDigit()

                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Tokens.inkSoft)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Tokens.cream.opacity(0.82))
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
        .accessibilityIdentifier("unlock.fullGame")
        .accessibilityLabel(L10n.key(.fullGame, lang: lang))
        .accessibilityValue(L10n.key(.locked, lang: lang))
        .accessibilityHint(L10n.key(.a11yOpensFullGame, lang: lang))
    }

    private var goButton: some View {
        Button {
            Haptics.light()
            guard let profile = model.activeProfile else { return }
            if profile.tutorialSeen {
                model.startRace()
            } else {
                showTutorial = true
            }
        } label: {
            ZStack {
                Circle()
                    .fill(Tokens.teal)
                    .frame(width: 88, height: 88)
                    .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 7)
                    .overlay(Circle().stroke(Tokens.ink, lineWidth: 3))

                Image(systemName: "play.fill")
                    .font(.system(size: 38, weight: .heavy))
                    .foregroundStyle(Tokens.ink)
                    .offset(x: 3)

                Circle()
                    .stroke(Tokens.gold.opacity(0.8), lineWidth: 4)
                    .frame(width: 102, height: 102)
            }
            .frame(width: 110, height: 110)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("garage.go")
        .accessibilityLabel(L10n.key(.go, lang: lang))
        .padding(.top, 2)
    }

    private func roundButton(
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
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .frame(width: 50, height: 50)
                .background(
                    Circle()
                        .fill(Tokens.cream.opacity(0.88))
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

/// A small original car mark: coloured body, cabin, two wheels, and the
/// driver's ear, muzzle and tail silhouette. The driver name under it is the
/// accessible label; the art carries no emoji. The silhouette comes from the
/// same `DriverShape` as the 3D car, so Bear, Bunny, Fox, Cat and the polar
/// bear never differ by colour alone.
struct CarMark: View {
    let car: CarID

    /// The silhouette the garage uses. Exposed for the distinctness test.
    static func silhouette(for car: CarID) -> CarScene.DriverShape {
        CarScene.driverShape(for: car)
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let shape = Self.silhouette(for: car)
            ZStack {
                Capsule()
                    .fill(Tokens.ink.opacity(0.18))
                    .frame(width: width * 0.9, height: height * 0.18)
                    .offset(y: height * 0.35)

                // The tail peeks out behind the body before the body covers
                // its root, so the shape still reads at icon size.
                TailMark(
                    shape: shape.tail,
                    fur: car.furDarkColor,
                    width: width,
                    height: height
                )

                RoundedRectangle(cornerRadius: height * 0.2, style: .continuous)
                    .fill(car.color)
                    .frame(width: width * 0.94, height: height * 0.48)
                    .offset(y: height * 0.08)
                    .overlay(
                        RoundedRectangle(cornerRadius: height * 0.2, style: .continuous)
                            .stroke(Tokens.ink, lineWidth: 2)
                            .frame(width: width * 0.94, height: height * 0.48)
                            .offset(y: height * 0.08)
                    )

                RoundedRectangle(cornerRadius: height * 0.14, style: .continuous)
                    .fill(car.color.opacity(0.9))
                    .frame(width: width * 0.5, height: height * 0.32)
                    .offset(y: height * -0.14)
                    .overlay(
                        RoundedRectangle(cornerRadius: height * 0.14, style: .continuous)
                            .stroke(Tokens.ink, lineWidth: 2)
                            .frame(width: width * 0.5, height: height * 0.32)
                            .offset(y: height * -0.14)
                    )

                DriverMark(car: car, size: width * 0.42)
                    .offset(y: height * -0.1)

                HStack(spacing: width * 0.44) {
                    Wheel()
                    Wheel()
                }
                .offset(y: height * 0.34)
            }
        }
    }
}

private struct Wheel: View {
    var body: some View {
        Circle()
            .fill(Tokens.ink)
            .frame(width: 18, height: 18)
            .overlay(
                Circle()
                    .fill(Tokens.cream)
                    .frame(width: 6, height: 6)
            )
    }
}

/// The driver's head with its ears behind it. The ears are deliberately drawn
/// outside the head frame; the card's clipping keeps them inside the button.
private struct DriverMark: View {
    let car: CarID
    let size: CGFloat

    var body: some View {
        let shape = CarScene.driverShape(for: car)
        ZStack {
            EarMark(shape: shape.ears, fur: car.furColor, size: size)

            Circle()
                .fill(car.furColor)
                .overlay(Circle().stroke(Tokens.ink, lineWidth: 1.5))
                .frame(width: size, height: size)

            FaceMark(car: car, size: size * 0.72)
        }
        .frame(width: size, height: size)
    }
}

private struct EarMark: View {
    let shape: CarScene.DriverShape.Ears
    let fur: Color
    let size: CGFloat

    var body: some View {
        switch shape {
        case .round:
            HStack(spacing: size * 0.28) {
                earCircle(size * 0.36)
                earCircle(size * 0.36)
            }
            .offset(y: -size * 0.34)

        case .long:
            HStack(spacing: size * 0.16) {
                earCapsule(width: size * 0.24, height: size * 0.68)
                    .rotationEffect(.degrees(-10))
                earCapsule(width: size * 0.24, height: size * 0.68)
                    .rotationEffect(.degrees(10))
            }
            .offset(y: -size * 0.50)

        case .pointed:
            HStack(spacing: size * 0.18) {
                earTriangle(width: size * 0.34, height: size * 0.42)
                    .rotationEffect(.degrees(-13))
                earTriangle(width: size * 0.34, height: size * 0.42)
                    .rotationEffect(.degrees(13))
            }
            .offset(y: -size * 0.42)

        case .triangle:
            HStack(spacing: size * 0.10) {
                earTriangle(width: size * 0.44, height: size * 0.32)
                earTriangle(width: size * 0.44, height: size * 0.32)
            }
            .offset(y: -size * 0.36)
        }
    }

    private func earCircle(_ diameter: CGFloat) -> some View {
        Circle()
            .fill(fur)
            .overlay(Circle().stroke(Tokens.ink, lineWidth: 1.2))
            .frame(width: diameter, height: diameter)
    }

    private func earCapsule(width: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .fill(fur)
            .overlay(Capsule().stroke(Tokens.ink, lineWidth: 1.2))
            .frame(width: width, height: height)
    }

    private func earTriangle(width: CGFloat, height: CGFloat) -> some View {
        EarTriangle()
            .fill(fur)
            .overlay(EarTriangle().stroke(Tokens.ink, lineWidth: 1.2))
            .frame(width: width, height: height)
    }
}

private struct EarTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct FaceMark: View {
    let car: CarID
    let size: CGFloat

    var body: some View {
        let shape = CarScene.driverShape(for: car).muzzle
        let muzzle: (width: CGFloat, height: CGFloat, y: CGFloat) = {
            switch shape {
            case .short: (size * 0.44, size * 0.26, size * 0.12)
            case .tiny: (size * 0.28, size * 0.14, size * 0.14)
            case .pointed: (size * 0.34, size * 0.30, size * 0.14)
            case .wide: (size * 0.60, size * 0.24, size * 0.12)
            }
        }()

        ZStack {
            Ellipse()
                .fill(car.furDarkColor)
                .frame(width: muzzle.width, height: muzzle.height)
                .offset(y: muzzle.y)

            HStack(spacing: size * 0.22) {
                Circle().fill(Tokens.ink).frame(width: size * 0.12, height: size * 0.12)
                Circle().fill(Tokens.ink).frame(width: size * 0.12, height: size * 0.12)
            }
            .offset(y: -size * 0.08)

            Ellipse()
                .fill(Tokens.ink)
                .frame(width: size * 0.12, height: size * 0.09)
                .offset(y: muzzle.y)
        }
    }
}

private struct TailMark: View {
    let shape: CarScene.DriverShape.Tail
    let fur: Color
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        switch shape {
        case .puff:
            tailCircle(diameter: width * 0.20)
                .offset(x: -width * 0.43, y: height * 0.02)
        case .round:
            tailCircle(diameter: width * 0.14)
                .offset(x: -width * 0.44, y: height * 0.05)
        case .brush:
            Capsule()
                .fill(fur)
                .overlay(Capsule().stroke(Tokens.ink, lineWidth: 1.5))
                .frame(width: width * 0.11, height: height * 0.36)
                .rotationEffect(.degrees(-28))
                .offset(x: -width * 0.45, y: -height * 0.04)
        case .curl:
            ZStack {
                tailCircle(diameter: width * 0.13)
                tailCircle(diameter: width * 0.10)
                    .offset(x: width * 0.10, y: -height * 0.10)
                tailCircle(diameter: width * 0.08)
                    .offset(x: width * 0.16, y: -height * 0.18)
            }
            .offset(x: -width * 0.43, y: height * 0.04)
        }
    }

    private func tailCircle(diameter: CGFloat) -> some View {
        Circle()
            .fill(fur)
            .overlay(Circle().stroke(Tokens.ink, lineWidth: 1.2))
            .frame(width: diameter, height: diameter)
    }
}

extension CarID {
    func displayName(_ lang: Lang) -> String {
        L10n.carName(self, lang: lang)
    }

    var color: Color {
        switch self {
        case .bear: Tokens.blue
        case .bunny: Tokens.pink
        case .fox: Tokens.orange
        case .cat: Tokens.teal
        case .polarBear: Tokens.water
        }
    }

    /// The same fur values as `CarScene.colors(for:)`, in SwiftUI form.
    var furColor: Color {
        switch self {
        case .bear: Color(hex: 0x9A6636)
        case .bunny: Color(hex: 0xFFF1E2)
        case .fox: Color(hex: 0xE8791E)
        case .cat: Color(hex: 0x8B6B4A)
        case .polarBear: Tokens.white
        }
    }

    var furDarkColor: Color {
        switch self {
        case .bear: Color(hex: 0x734A25)
        case .bunny: Color(hex: 0xD9BFAE)
        case .fox: Color(hex: 0xB85A12)
        case .cat: Color(hex: 0x654B32)
        case .polarBear: Color(hex: 0xFFE9BD)
        }
    }
}
