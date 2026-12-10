import SwiftUI

/// The child's garage: choose a car, choose a circuit, then GO. Everything is
/// visible; paid content carries a lock until the Full unlock is owned. A
/// locked tap opens the parent-facing unlock sheet. The tutorial sits here,
/// before the very first race.
struct GarageView: View {
    let model: AppModel

    @State private var showTutorial = false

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
            roundButton(systemName: "chevron.left", identifier: "garage.back", label: "Back") {
                model.route = .profiles
            }

            HStack(spacing: 8) {
                AvatarIconView(avatar: profile.avatar, size: 30)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Tokens.white))
                StarRowView(stars: profile.bestStars, size: 20)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(Tokens.cream.opacity(0.86))
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Your stars")
            .accessibilityValue("\(profile.bestStars) of 3")

            Spacer(minLength: 0)

            roundButton(systemName: "gearshape.fill", identifier: "settings.open", label: "Settings") {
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
        .accessibilityIdentifier("garage.cars")
    }

    private func carCard(_ id: CarID, profile: Profile) -> some View {
        let unlocked = availableCars(for: model.entitlement).contains(id)
        let isSelected = profile.selectedCar == id
        return Button {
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

                Text(id.displayName)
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
        .accessibilityLabel(id.displayName)
        .accessibilityValue(unlocked ? (isSelected ? "Selected" : "") : "Locked")
    }

    private var trackSection: some View {
        VStack(spacing: 2) {
            Text("Circuit")
                .font(Theme.Typography.heading(16))
                .foregroundStyle(Tokens.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 20)

            TrackPicker(model: model)
        }
    }

    private var fullGameCard: some View {
        Button {
            model.audio.play(.click)
            model.showFullGame = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Tokens.inkSoft)
                    .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Full game")
                        .font(Theme.Typography.heading(16))
                        .foregroundStyle(Tokens.ink)
                    Text("All six tracks and five cars")
                        .font(Theme.Typography.body(12))
                        .foregroundStyle(Tokens.inkSoft)
                }

                Spacer(minLength: 6)

                Text(model.fullGamePrice ?? "View")
                    .font(Theme.Typography.heading(15))
                    .foregroundStyle(Tokens.ink)
                    .monospacedDigit()

                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Tokens.inkSoft)
            }
            .padding(.horizontal, 14)
            .frame(height: 56)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Tokens.cream.opacity(0.82))
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .accessibilityIdentifier("unlock.fullGame")
        .accessibilityLabel("Full game")
        .accessibilityValue("Locked")
    }

    private var goButton: some View {
        Button {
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
        .accessibilityLabel("Go")
        .padding(.top, 2)
    }

    private func roundButton(
        systemName: String,
        identifier: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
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

/// A small original car mark: coloured body, cabin and two wheels. The driver
/// name under it is the accessible label; the art carries no emoji.
struct CarMark: View {
    let car: CarID

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            ZStack {
                Capsule()
                    .fill(Tokens.ink.opacity(0.18))
                    .frame(width: width * 0.9, height: height * 0.18)
                    .offset(y: height * 0.35)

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

                Circle()
                    .fill(Tokens.cream)
                    .frame(width: width * 0.42, height: width * 0.42)
                    .offset(y: height * -0.1)
                    .overlay(
                        FaceMark(car: car)
                            .frame(width: width * 0.3, height: width * 0.3)
                            .offset(y: height * -0.1)
                    )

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

private struct FaceMark: View {
    let car: CarID

    var body: some View {
        ZStack {
            HStack(spacing: 5) {
                Circle().fill(Tokens.ink).frame(width: 3.5, height: 3.5)
                Circle().fill(Tokens.ink).frame(width: 3.5, height: 3.5)
            }
            .offset(y: -2)

            Capsule()
                .fill(Tokens.ink)
                .frame(width: 8, height: 2.5)
                .offset(y: 4)
        }
    }
}

extension CarID {
    var displayName: String {
        switch self {
        case .bear: "Bear"
        case .bunny: "Bunny"
        case .fox: "Fox"
        case .cat: "Cat"
        case .polarBear: "Polar Bear"
        }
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
}
