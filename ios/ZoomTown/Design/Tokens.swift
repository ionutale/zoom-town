import SwiftUI

// Palette copied verbatim from the web tokens (`src/lib/styles/tokens.css`).
// Do not retune these values; the web UI and the 3D materials share them.
enum Tokens {
    static let sky = Color(hex: 0x7EC8F2)
    static let skyTop = Color(hex: 0x4FB3E8)
    static let cream = Color(hex: 0xFFF6E3)
    static let cream2 = Color(hex: 0xFFE9BD)
    static let grass = Color(hex: 0x7CC242)
    static let grass2 = Color(hex: 0x4E8F2A)
    static let road = Color(hex: 0x6B6F76)
    static let road2 = Color(hex: 0x555A62)
    static let ink = Color(hex: 0x26313C)
    static let inkSoft = Color(hex: 0x5B6B78)
    static let red = Color(hex: 0xE8433F)
    static let yellow = Color(hex: 0xF7C948)
    static let gold = Color(hex: 0xFFC93C)
    static let blue = Color(hex: 0x3B82D6)
    static let pink = Color(hex: 0xF06E9C)
    static let orange = Color(hex: 0xF28C28)
    static let teal = Color(hex: 0x2FB8A6)
    static let water = Color(hex: 0x59C3E8)
    static let wood = Color(hex: 0xB9773F)
    static let white = Color(hex: 0xFFFFFF)

    static let shadow = Color(hex: 0x26313C, opacity: 0.18)

    enum Duration {
        static let fast: Double = 0.12
        static let pop: Double = 0.28
        static let arrive: Double = 0.42
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
