import RealityKit
import UIKit

/// The web palette from `ART-STYLE.md` / `src/lib/game/palette.ts`, converted
/// once to sRGB floats. Nothing here is fetched at runtime.
enum RenderPalette {
    static let sky = color(0x7EC8F2)
    static let skyTop = color(0x4FB3E8)
    static let cream = color(0xFFF6E3)
    static let cream2 = color(0xFFE9BD)
    static let grass = color(0x7CC242)
    static let grass2 = color(0x4E8F2A)
    static let road = color(0x6B6F76)
    static let road2 = color(0x555A62)
    static let ink = color(0x26313C)
    static let inkSoft = color(0x5B6B78)
    static let red = color(0xE8433F)
    static let yellow = color(0xF7C948)
    static let gold = color(0xFFC93C)
    static let blue = color(0x3B82D6)
    static let blueDark = color(0x2C63A5)
    static let pink = color(0xF06E9C)
    static let pinkDark = color(0xC44E78)
    static let orange = color(0xF28C28)
    static let orangeDark = color(0xC46A16)
    static let teal = color(0x2FB8A6)
    static let tealDark = color(0x228C7E)
    static let water = color(0x59C3E8)
    static let wood = color(0xB9773F)
    static let white = color(0xFFFFFF)
    static let fur = color(0x9A6636)
    static let furDark = color(0x734A25)

    static func color(_ hex: UInt32, alpha: Float = 1) -> SIMD4<Float> {
        SIMD4<Float>(
            Float((hex >> 16) & 0xFF) / 255,
            Float((hex >> 8) & 0xFF) / 255,
            Float(hex & 0xFF) / 255,
            alpha
        )
    }
}

extension SIMD4 where Scalar == Float {
    static let red = SIMD4<Float>(1, 0, 0, 1)
    static let green = SIMD4<Float>(0, 1, 0, 1)
    static let blue = SIMD4<Float>(0, 0, 1, 1)
    static let white = SIMD4<Float>(1, 1, 1, 1)

    var uiColor: UIColor {
        UIColor(
            red: CGFloat(x),
            green: CGFloat(y),
            blue: CGFloat(z),
            alpha: CGFloat(w)
        )
    }
}

/// Material recipes for the spike. The toy scene uses one high-roughness
/// `SimpleMaterial` per colour so the two directional lights give form; the sky
/// and clouds are unlit so they stay flat and bright.
enum MaterialPalette: Sendable {
    case toyTown
    case unlit

    func material(for color: SIMD4<Float>) -> RealityKit.Material {
        switch self {
        case .toyTown:
            return SimpleMaterial(color: color.uiColor, roughness: 1, isMetallic: false)
        case .unlit:
            return UnlitMaterial(color: color.uiColor)
        }
    }

    /// The palette-free convenience form from the plan interface.
    static func material(for color: SIMD4<Float>) -> RealityKit.Material {
        MaterialPalette.toyTown.material(for: color)
    }
}
