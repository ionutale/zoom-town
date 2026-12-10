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
        // fails, so the name is safe on a fresh simulator install. Each style
        // is relative to a system text style, so Dynamic Type still grows the
        // copy where the fixed-size layout allows it.
        private static func fredoka(
            _ size: CGFloat,
            weight: Font.Weight,
            relativeTo style: Font.TextStyle
        ) -> Font {
            .custom("Fredoka", size: size, relativeTo: style).weight(weight)
        }

        static func title(_ size: CGFloat) -> Font {
            fredoka(size, weight: .bold, relativeTo: .title)
        }

        static func heading(_ size: CGFloat) -> Font {
            fredoka(size, weight: .semibold, relativeTo: .headline)
        }

        static func body(_ size: CGFloat) -> Font {
            fredoka(size, weight: .medium, relativeTo: .body)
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

        /// Reduced motion removes the animation entirely. A shorter animation
        /// still moves, so calm mode returns `nil` and the state lands at once.
        static func fast(calm: Bool) -> Animation? {
            calm ? nil : fast
        }

        static func pop(calm: Bool) -> Animation? {
            calm ? nil : pop
        }

        static func arrive(calm: Bool) -> Animation? {
            calm ? nil : arrive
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
