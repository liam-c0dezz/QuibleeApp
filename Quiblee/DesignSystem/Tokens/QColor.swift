import SwiftUI

/// Quiblee colour tokens. The whole palette is black, white and gray, one gray-blue and one
/// a bright white-to-gray accent. Surfaces use the gradients in `QGradient`; these flat values are for text,
/// icons and small marks.
public enum QColor {
    public static let ground = Color(hex: 0x17181C)
    public static let groundDeep = Color(hex: 0x0B0C0F)
    public static let slab = Color(hex: 0x202227)
    public static let slabRaised = Color(hex: 0x31343B)
    public static let white = Color(hex: 0xF5F5F3)
    public static let ink = Color(hex: 0x0B0D11)
    public static let mist = Color(hex: 0x8A8E97)

    public static let textPrimary = Color(hex: 0xF5F5F3)
    public static let textSecondary = Color(hex: 0xA6A9B0)
    public static let textMuted = Color(hex: 0x6F727A)

    public static let blue = Color(hex: 0x7C93B4)
    public static let blueLight = Color(hex: 0xB3C4DB)
    public static let blueDeep = Color(hex: 0x5E779B)

    public static let bright = Color(hex: 0xF5F5F3)
    public static let brightLight = Color(hex: 0xFFFFFF)
    public static let brightDeep = Color(hex: 0xA6A9B0)

    /// Six life-area tints in the fixed order Body, Mind, Craft, Home, People, Play.
    /// They are steps of gray and gray-blue, so areas differ by name first and tint second.
    public static let areaTints: [Color] = [
        Color(hex: 0xB3C4DB), Color(hex: 0x9FB1CB), Color(hex: 0xC9CCD2),
        Color(hex: 0x8A8E97), Color(hex: 0x7C93B4), Color(hex: 0xA6A9B0)
    ]

    public static let areaNames: [String] = ["Body", "Mind", "Craft", "Home", "People", "Play"]

    /// Stable tint for a life-area index. Wraps modulo 6; negative indices are made positive.
    public static func area(_ index: Int) -> Color {
        areaTints[wrappedAreaIndex(index)]
    }

    /// Human-readable name for a life-area index, wrapped the same way as `area(_:)`.
    public static func areaName(_ index: Int) -> String {
        areaNames[wrappedAreaIndex(index)]
    }

    /// Text colour that reads on top of a filled area tint.
    public static func onArea(_ index: Int) -> Color {
        ink
    }

    private static func wrappedAreaIndex(_ index: Int) -> Int {
        let count = areaTints.count
        return ((index % count) + count) % count
    }
}

/// The surface gradients. Every filled surface in the app uses one of these.
public enum QGradient {
    /// Screen background, lighter at the top.
    public static let ground = LinearGradient(
        colors: [Color(hex: 0x1E2025), Color(hex: 0x0B0C0F)], startPoint: .top, endPoint: .bottom
    )
    /// Cards and rows.
    public static let card = LinearGradient(
        colors: [Color(hex: 0x31343B), Color(hex: 0x202227)], startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// Main buttons and selected choices. Put `QColor.ink` text on it.
    public static let blue = LinearGradient(
        colors: [Color(hex: 0xB3C4DB), Color(hex: 0x7C93B4), Color(hex: 0x5E779B)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// Progress, done states and the one offer button. Put `QColor.ink` text on it.
    public static let bright = LinearGradient(
        colors: [Color(hex: 0xFFFFFF), Color(hex: 0xD9DBDF), Color(hex: 0xA6A9B0)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// Light surfaces. Put `QColor.ink` text on it.
    public static let white = LinearGradient(
        colors: [Color(hex: 0xFFFFFF), Color(hex: 0xD9DBDF)], startPoint: .topLeading, endPoint: .bottomTrailing
    )

    /// Gray reel-tile gradients, picked by `tone` so neighbouring tiles differ.
    public static func tile(_ tone: Int) -> LinearGradient {
        let pairs: [(UInt32, UInt32)] = [
            (0x8A8E97, 0x3A3D45), (0x5A5E67, 0x25272C), (0xC9CCD2, 0x6F727A), (0x464950, 0x17181C)
        ]
        let pair = pairs[((tone % pairs.count) + pairs.count) % pairs.count]
        return LinearGradient(
            colors: [Color(hex: pair.0), Color(hex: pair.1)], startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
}

public extension Color {
    /// Creates a colour from a 24-bit RGB integer such as `0x7C93B4`.
    init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    /// Creates a colour from a string such as "#7C93B4" or "7C93B4". Invalid input yields clear.
    init(hex string: String, opacity: Double = 1) {
        let cleaned = string.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            self = .clear
            return
        }
        self.init(hex: value, opacity: opacity)
    }
}
