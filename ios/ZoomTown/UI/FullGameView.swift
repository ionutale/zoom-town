import SwiftUI

/// The parent-facing Full game sheet. It is the only unlock entry: the garage
/// card, a locked car or track, and Settings open it, while the results screen
/// never does. The price always comes from StoreKit's `displayPrice`.
struct FullGameView: View {
    let model: AppModel

    private var unlocked: Bool { model.entitlement == .full }
    private var lang: Lang { model.settings.lang }

    private var priceText: String {
        if unlocked { return L10n.key(.unlocked, lang: lang) }
        if let price = model.fullGamePrice { return price }
        return model.fullGameLoadFailed
            ? L10n.key(.fullgamePriceUnavailable, lang: lang)
            : L10n.key(.fullgameLoadingPrice, lang: lang)
    }

    private var buyTitle: String {
        if unlocked { return L10n.key(.unlocked, lang: lang) }
        if let price = model.fullGamePrice {
            return L10n.format(.fullgameBuyFor, lang: lang, price)
        }
        return L10n.key(.fullgameBuy, lang: lang)
    }

    var body: some View {
        ZStack {
            Tokens.cream
                .ignoresSafeArea()

            VStack(spacing: 16) {
                header

                Image(systemName: unlocked ? "checkmark.seal.fill" : "car.2.fill")
                    .font(.system(size: 52, weight: .bold))
                    .foregroundStyle(unlocked ? Tokens.teal : Tokens.gold)
                    .frame(width: 104, height: 104)
                    .background(
                        Circle()
                            .fill(Tokens.white)
                            .overlay(Circle().stroke(Tokens.ink, lineWidth: 3))
                    )

                Text(unlocked
                     ? L10n.key(.fullgameUnlockedTitle, lang: lang)
                     : L10n.key(.fullgameTitle, lang: lang))
                    .font(Theme.Typography.title(32))
                    .foregroundStyle(Tokens.ink)
                    .multilineTextAlignment(.center)

                Text(unlocked
                     ? L10n.key(.fullgameUnlockedBody, lang: lang)
                     : L10n.key(.fullgameLockedBody, lang: lang))
                    .font(Theme.Typography.body(17))
                    .foregroundStyle(Tokens.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)

                priceRow

                if model.fullGameLoadFailed && !unlocked {
                    Button {
                        Haptics.light()
                        Task { await model.loadFullGameProduct() }
                    } label: {
                        Text(L10n.key(.retry, lang: lang))
                            .font(Theme.Typography.heading(17))
                            .foregroundStyle(Tokens.blue)
                            .frame(minHeight: 64)
                            .padding(.horizontal, 20)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("unlock.retry")
                    .accessibilityLabel(L10n.key(.fullgameRetry, lang: lang))
                }

                if let message = model.storeMessage {
                    Text(message)
                        .font(Theme.Typography.body(15))
                        .foregroundStyle(Tokens.red)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 320)
                        .accessibilityIdentifier("unlock.message")
                }

                if !unlocked {
                    buyButton
                }

                restoreButton

                familySharingNote

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 18)
        }
        .task {
            model.storeMessage = nil
            await model.loadFullGameProduct()
        }
    }

    private var header: some View {
        HStack {
            Text(L10n.key(.fullgameParent, lang: lang))
                .font(Theme.Typography.heading(15))
                .foregroundStyle(Tokens.inkSoft)
                .accessibilityIdentifier("unlock.parentLabel")

            Spacer()

            Button {
                Haptics.light()
                model.audio.play(.click)
                model.showFullGame = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 50, height: 50)
                    .background(Circle().fill(Tokens.white.opacity(0.9)))
            }
            .buttonStyle(.plain)
            .frame(width: 64, height: 64)
            .contentShape(Circle())
            .accessibilityIdentifier("unlock.close")
            .accessibilityLabel(L10n.key(.close, lang: lang))
        }
    }

    private var priceRow: some View {
        HStack(spacing: 12) {
            Text(L10n.key(.price, lang: lang))
                .font(Theme.Typography.heading(18))
                .foregroundStyle(Tokens.ink)

            Spacer()

            Text(priceText)
                .font(Theme.Typography.title(24))
                .foregroundStyle(Tokens.ink)
                .monospacedDigit()
                .accessibilityIdentifier("unlock.price")
                .accessibilityLabel(L10n.key(.price, lang: lang))
                .accessibilityValue(priceText)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 64)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Tokens.white.opacity(0.85))
        )
    }

    private var buyButton: some View {
        Button {
            Haptics.light()
            Task { await model.purchaseFullGame() }
        } label: {
            Text(buyTitle)
                .font(Theme.Typography.heading(21))
                .foregroundStyle(Tokens.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 64)
                .background(
                    Capsule()
                        .fill(Tokens.teal)
                        .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 5)
                )
                .overlay(Capsule().stroke(Tokens.ink, lineWidth: 2.5))
        }
        .buttonStyle(.plain)
        .disabled(model.storeBusy || model.fullGamePrice == nil)
        .opacity(model.fullGamePrice == nil ? 0.55 : 1)
        .accessibilityIdentifier("unlock.buy")
        .accessibilityLabel(buyTitle)
    }

    private var restoreButton: some View {
        Button {
            Haptics.light()
            Task { await model.restorePurchases() }
        } label: {
            Text(
                model.storeBusy
                    ? L10n.key(.pleaseWait, lang: lang)
                    : L10n.key(.restore, lang: lang)
            )
            .font(Theme.Typography.heading(18))
            .foregroundStyle(Tokens.blue)
            .frame(minHeight: 64)
            .padding(.horizontal, 24)
            .background(Capsule().fill(Tokens.white.opacity(0.75)))
            .overlay(Capsule().stroke(Tokens.blue.opacity(0.4), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .disabled(model.storeBusy)
        .accessibilityIdentifier("unlock.restore")
        .accessibilityLabel(L10n.key(.restore, lang: lang))
    }

    private var familySharingNote: some View {
        HStack(spacing: 8) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 15, weight: .semibold))
            Text(L10n.key(.fullgameFamilySharing, lang: lang))
                .font(Theme.Typography.body(14))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Tokens.inkSoft)
        .padding(.horizontal, 12)
        .frame(maxWidth: 330)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("unlock.familySharing")
    }
}
