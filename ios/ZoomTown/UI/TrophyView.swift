import SwiftUI

/// The one-time three-star trophy. `RaceResult.trophy` is only true on the race
/// that first earns it under the Full unlock, and `trophySeen` is persisted, so
/// this card appears once per profile.
struct TrophyView: View {
    let onClose: () -> Void

    @State private var arrived = false

    var body: some View {
        ZStack {
            Tokens.ink.opacity(0.62)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 104, weight: .bold))
                    .foregroundStyle(Tokens.gold)
                    .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 7)
                    .scaleEffect(arrived ? 1 : 0.4)
                    .rotationEffect(.degrees(arrived ? 0 : -16))

                Text("Trophy!")
                    .font(Theme.Typography.title(38))
                    .foregroundStyle(Tokens.ink)

                Text("Three stars. Zoom Town is proud of you.")
                    .font(Theme.Typography.body(17))
                    .foregroundStyle(Tokens.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 250)

                Button(action: onClose) {
                    Text("Hooray")
                        .font(Theme.Typography.heading(21))
                        .foregroundStyle(Tokens.cream)
                        .padding(.horizontal, 34)
                        .frame(height: 64)
                        .background(
                            Capsule()
                                .fill(Tokens.blue)
                                .shadow(color: Theme.Colors.shadow, radius: 0, x: 0, y: 5)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trophy.close")
                .accessibilityLabel("Close trophy")
            }
            .padding(26)
            .frame(maxWidth: 330)
            .background(
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(Tokens.cream)
                    .shadow(color: Theme.Colors.shadow, radius: 16, x: 0, y: 10)
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("trophy.root")
        .onAppear {
            withAnimation(Theme.Motion.arrive) {
                arrived = true
            }
        }
    }
}
