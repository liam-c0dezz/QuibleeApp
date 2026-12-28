import SwiftUI

/// Quiblee colour tokens for the sky design. Screens are light skies, cards are frosted
/// white, text is one deep ink blue, and the only strong accent is sun yellow.
/// Surfaces use the gradients in `QGradient`; these flat values are for text, icons and
/// small marks.
public enum QColor {
    public static let ground = Color(hex: 0xDCE8F7)
    public static let groundDeep = Color(hex: 0xB9CDE6)
    public static let slab = Color(hex: 0xFFFFFF)
    public static let slabRaised = Color(hex: 0xE3ECF8)
    public static let white = Color(hex: 0xFFFFFF)
    public static let ink = Color(hex: 0x14203A)
    public static let mist = Color(hex: 0x8C9BB5)

    public static let textPrimary = Color(hex: 0x14203A)
    public static let textSecondary = Color(hex: 0x14203A, opacity: 0.7)
    public static let textMuted = Color(hex: 0x14203A, opacity: 0.5)

    /// Sky blue: selections and main buttons.
    public static let blue = Color(hex: 0x8DB8F5)
    public static let blueLight = Color(hex: 0x5E8FD6)
    public static let blueDeep = Color(hex: 0x3F6FB8)

    /// Sun yellow: progress, done states and the one offer button.
    public static let bright = Color(hex: 0xFFC83D)
    public static let brightLight = Color(hex: 0xFFE08A)
    public static let brightDeep = Color(hex: 0xF2A91E)

    /// Six life-area tints in the fixed order Body, Mind, Craft, Home, People, Play.
    /// They are soft sky tones, so areas differ by name first and tint second.
    public static let areaTints: [Color] = [
        Color(hex: 0xBFD9FF), Color(hex: 0xD6E4FA), Color(hex: 0xFFE7A8),
        Color(hex: 0xE3ECF8), Color(hex: 0xC9D8F0), Color(hex: 0xF4DDE8)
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
    /// Default screen background: a clear morning sky. Screens with their own weather
    /// use `QSkyBackground(_:)` instead.
    public static let ground = LinearGradient(
        colors: [Color(hex: 0x9CC4F2), Color(hex: 0xDCE8F7), Color(hex: 0xF4F8FD)],
        startPoint: .top, endPoint: .bottom
    )
    /// Cards and rows: frosted white.
    public static let card = LinearGradient(
        colors: [Color(hex: 0xFFFFFF, opacity: 0.94), Color(hex: 0xF1F6FD, opacity: 0.86)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// Main buttons and selected choices. Put `QColor.ink` text on it.
    public static let blue = LinearGradient(
        colors: [Color(hex: 0xCFE3FF), Color(hex: 0x9CC4F2), Color(hex: 0x7FAEE8)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// Progress, done states and the one offer button. Put `QColor.ink` text on it.
    public static let bright = LinearGradient(
        colors: [Color(hex: 0xFFE08A), Color(hex: 0xFFC83D), Color(hex: 0xF2A91E)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// Plain white surfaces. Put `QColor.ink` text on it.
    public static let white = LinearGradient(
        colors: [Color(hex: 0xFFFFFF), Color(hex: 0xEEF4FC)], startPoint: .topLeading, endPoint: .bottomTrailing
    )

    /// Soft sky gradients for reel tiles, picked by `tone` so neighbouring tiles differ.
    public static func tile(_ tone: Int) -> LinearGradient {
        let pairs: [(UInt32, UInt32)] = [
            (0xFFFFFF, 0xC9D8F0), (0xE3ECF8, 0xA9C4EA), (0xFFF3D1, 0xFFD877), (0xF4F8FD, 0xB9CDE6)
        ]
        let pair = pairs[((tone % pairs.count) + pairs.count) % pairs.count]
        return LinearGradient(
            colors: [Color(hex: pair.0), Color(hex: pair.1)], startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
}

public extension Color {
    /// Creates a colour from a 24-bit RGB integer such as `0x9CC4F2`.
    init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    /// Creates a colour from a string such as "#9CC4F2" or "9CC4F2". Invalid input yields clear.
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
