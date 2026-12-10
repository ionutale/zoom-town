import SwiftUI

/// The parent-facing Full game sheet. It is the only unlock entry: the garage
/// card, a locked car or track, and Settings open it, while the results screen
/// never does. The price always comes from StoreKit's `displayPrice`.
struct FullGameView: View {
    let model: AppModel

    private var unlocked: Bool { model.entitlement == .full }

    private var priceText: String {
        if unlocked { return "Unlocked" }
        if let price = model.fullGamePrice { return price }
        return model.fullGameLoadFailed ? "Price unavailable" : "Loading price…"
    }

    private var buyTitle: String {
        if unlocked { return "Unlocked" }
        if let price = model.fullGamePrice { return "Buy for \(price)" }
        return "Buy"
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

                Text(unlocked ? "Full game unlocked" : "Full game")
                    .font(Theme.Typography.title(32))
                    .foregroundStyle(Tokens.ink)
                    .multilineTextAlignment(.center)

                Text(unlocked
                     ? "All six tracks and all five cars are open for every child."
                     : "One purchase opens all six tracks and all five cars. Stars and trophies stay with each child.")
                    .font(Theme.Typography.body(17))
                    .foregroundStyle(Tokens.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)

                priceRow

                if model.fullGameLoadFailed && !unlocked {
                    Button {
                        Task { await model.loadFullGameProduct() }
                    } label: {
                        Text("Try again")
                            .font(Theme.Typography.heading(17))
                            .foregroundStyle(Tokens.blue)
                            .frame(minHeight: 44)
                            .padding(.horizontal, 20)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("unlock.retry")
                    .accessibilityLabel("Try loading the price again")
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
            Text("For grown-ups")
                .font(Theme.Typography.heading(15))
                .foregroundStyle(Tokens.inkSoft)
                .accessibilityIdentifier("unlock.parentLabel")

            Spacer()

            Button {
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
            .accessibilityLabel("Close")
        }
    }

    private var priceRow: some View {
        HStack(spacing: 12) {
            Text("Price")
                .font(Theme.Typography.heading(18))
                .foregroundStyle(Tokens.ink)

            Spacer()

            Text(priceText)
                .font(Theme.Typography.title(24))
                .foregroundStyle(Tokens.ink)
                .monospacedDigit()
                .accessibilityIdentifier("unlock.price")
                .accessibilityLabel("Price")
                .accessibilityValue(priceText)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 62)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Tokens.white.opacity(0.85))
        )
    }

    private var buyButton: some View {
        Button {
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
            Task { await model.restorePurchases() }
        } label: {
            Text(model.storeBusy ? "Please wait…" : "Restore Purchases")
                .font(Theme.Typography.heading(18))
                .foregroundStyle(Tokens.blue)
                .frame(minHeight: 56)
                .padding(.horizontal, 24)
                .background(Capsule().fill(Tokens.white.opacity(0.75)))
                .overlay(Capsule().stroke(Tokens.blue.opacity(0.4), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .disabled(model.storeBusy)
        .accessibilityIdentifier("unlock.restore")
        .accessibilityLabel("Restore Purchases")
    }

    private var familySharingNote: some View {
        HStack(spacing: 8) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 15, weight: .semibold))
            Text("Family Sharing: one purchase can be shared with your family.")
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
