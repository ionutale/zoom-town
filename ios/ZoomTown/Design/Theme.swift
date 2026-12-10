import SwiftUI

// Semantic layer over `Tokens`. Screens use `Theme`, never raw palette values.
enum Theme {
    enum Colors {
        static let background = Tokens.ink
        static let surface = Tokens.cream
        static let surfaceAlt = Tokens.cream2
        static let primaryText = Tokens.ink
        static let secondaryText = Tokens.inkSoft
        static let textOnDark = Tokens.cream
        static let accent = Tokens.gold
        static let locked = Tokens.inkSoft
        static let shadow = Tokens.shadow
    }

    enum Typography {
        // Fredoka ships as a variable TTF under the OFL and is registered in
        // Info.plist. Custom fonts fall back to the system font if loading
        // fails, so the name is safe on a fresh simulator install.
        private static func fredoka(_ size: CGFloat, weight: Font.Weight) -> Font {
            .custom("Fredoka", size: size).weight(weight)
        }

        static func title(_ size: CGFloat) -> Font {
            fredoka(size, weight: .bold)
        }

        static func heading(_ size: CGFloat) -> Font {
            fredoka(size, weight: .semibold)
        }

        static func body(_ size: CGFloat) -> Font {
            fredoka(size, weight: .medium)
        }
    }

    enum Layout {
        static let touchTarget: CGFloat = 64
        static let cornerRadius: CGFloat = 24
        static let cardRadius: CGFloat = 32
        static let spacing: CGFloat = 24
    }

    enum Motion {
        static var fast: Animation {
            .timingCurve(0.18, 0.85, 0.32, 1.05, duration: Tokens.Duration.fast)
        }

        static var pop: Animation {
            .timingCurve(0.2, 1.5, 0.4, 1, duration: Tokens.Duration.pop)
        }

        static var arrive: Animation {
            .timingCurve(0.34, 1.56, 0.64, 1, duration: Tokens.Duration.arrive)
        }
    }

    static var skyGradient: LinearGradient {
        LinearGradient(
            colors: [Tokens.skyTop, Tokens.sky],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
