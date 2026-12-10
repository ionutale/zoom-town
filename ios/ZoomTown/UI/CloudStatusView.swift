import SwiftUI

/// The parent-facing iCloud state on the Settings screen.
///
/// It is informational only: there is no sign-in button and no conflict
/// dialog. The game is fully playable in all three states, so the row says
/// what is happening without ever asking a child to do anything.
struct CloudStatusView: View {
    let status: CloudSaveStatus
    var lang: Lang = .it

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.key(.icloud, lang: lang))
                    .font(Theme.Typography.heading(18))
                    .foregroundStyle(Tokens.ink)
                Text(detail)
                    .font(Theme.Typography.body(13))
                    .foregroundStyle(Tokens.inkSoft)
            }

            Spacer(minLength: 8)

            Text(badge)
                .font(Theme.Typography.heading(14))
                .foregroundStyle(tint)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Tokens.ink.opacity(0.08)))
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 68)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Tokens.cream.opacity(0.9))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("settings.icloud")
        .accessibilityLabel(L10n.key(.icloud, lang: lang))
        .accessibilityValue(detail)
    }

    private var symbol: String {
        switch status {
        case .available: "icloud.fill"
        case .unavailable: "icloud.slash.fill"
        case .off: "icloud"
        }
    }

    private var tint: Color {
        switch status {
        case .available: Tokens.teal
        case .unavailable: Tokens.orange
        case .off: Tokens.inkSoft
        }
    }

    private var badge: String {
        switch status {
        case .available: L10n.key(.onState, lang: lang)
        case .unavailable: L10n.key(.paused, lang: lang)
        case .off: L10n.key(.offState, lang: lang)
        }
    }

    private var detail: String {
        switch status {
        case .available: L10n.key(.cloudSaved, lang: lang)
        case .unavailable: L10n.key(.cloudUnavailable, lang: lang)
        case .off: L10n.key(.cloudLocalOnly, lang: lang)
        }
    }
}
