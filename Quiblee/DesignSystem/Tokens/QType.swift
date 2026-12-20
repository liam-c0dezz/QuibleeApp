import SwiftUI

/// Quiblee type tokens, system fonts only. See DESIGN.md section 2.2.
/// Styles built from a `Font.TextStyle` scale with Dynamic Type; `monument` and `display`
/// are fixed sizes and must be used with `qText(_:)`, which adds a minimum scale factor.
public enum QType {
    public static let monument = Font.system(size: 88, weight: .black, design: .default)
    public static let display = Font.system(size: 48, weight: .heavy, design: .default)
    public static let title = Font.system(.title, design: .default, weight: .bold)
    public static let headline = Font.system(.title3, design: .default, weight: .semibold)
    public static let body = Font.system(.callout, design: .default, weight: .regular)
    public static let bodyStrong = Font.system(.callout, design: .default, weight: .semibold)
    public static let caption = Font.system(.footnote, design: .default, weight: .medium)
    public static let label = Font.system(.caption2, design: .monospaced, weight: .semibold)
    public static let serifDisplay = Font.system(.largeTitle, design: .serif, weight: .regular)
    public static let serifItalic = Font.system(.title3, design: .serif, weight: .regular).italic()
    public static let mono = Font.system(.subheadline, design: .monospaced, weight: .medium)
    public static let mascotVoice = Font.system(.headline, design: .rounded, weight: .bold)
    public static let numeral = Font.system(size: 64, weight: .black, design: .monospaced)
}

/// A complete text treatment: font, tracking, case and line limits.
public enum QTextStyle: CaseIterable {
    case monument, display, title, headline, body, bodyStrong, caption, label
    case serifDisplay, serifItalic, mono, mascotVoice, numeral

    public var font: Font {
        switch self {
        case .monument: return QType.monument
        case .display: return QType.display
        case .title: return QType.title
        case .headline: return QType.headline
        case .body: return QType.body
        case .bodyStrong: return QType.bodyStrong
        case .caption: return QType.caption
        case .label: return QType.label
        case .serifDisplay: return QType.serifDisplay
        case .serifItalic: return QType.serifItalic
        case .mono: return QType.mono
        case .mascotVoice: return QType.mascotVoice
        case .numeral: return QType.numeral
        }
    }

    public var tracking: CGFloat {
        switch self {
        case .monument: return -3.5
        case .display: return -1.6
        case .title: return -0.8
        case .headline: return -0.3
        case .body, .bodyStrong: return -0.1
        case .caption, .mono, .mascotVoice: return 0
        case .label: return 1.4
        case .serifDisplay: return -0.6
        case .serifItalic: return -0.2
        case .numeral: return -2
        }
    }

    public var isUppercased: Bool { self == .label }

    public var lineLimit: Int? {
        switch self {
        case .monument, .display: return 3
        default: return nil
        }
    }

    public var minimumScale: CGFloat {
        switch self {
        case .monument, .display, .numeral: return 0.5
        default: return 1
        }
    }

    public var lineSpacing: CGFloat {
        switch self {
        case .body, .bodyStrong: return 3
        case .serifItalic: return 2
        default: return 0
        }
    }

    public var defaultColor: Color {
        switch self {
        case .caption, .serifItalic: return QColor.textSecondary
        case .label: return QColor.textMuted
        default: return QColor.textPrimary
        }
    }

    /// Default colour when the text sits on a light surface (white, bright or a tinted card).
    public var defaultColorOnLight: Color {
        switch self {
        case .caption, .serifItalic: return QColor.ink.opacity(0.72)
        case .label: return QColor.ink.opacity(0.55)
        default: return QColor.ink
        }
    }
}

private struct QSurfaceIsLightKey: EnvironmentKey {
    static let defaultValue = false
}

public extension EnvironmentValues {
    /// True inside light slabs; `qText` then defaults to ink instead of warm white.
    var qSurfaceIsLight: Bool {
        get { self[QSurfaceIsLightKey.self] }
        set { self[QSurfaceIsLightKey.self] = newValue }
    }
}

private struct QTextModifier: ViewModifier {
    let style: QTextStyle
    let color: Color?
    @Environment(\.qSurfaceIsLight) private var surfaceIsLight

    private var resolvedColor: Color {
        if let color { return color }
        return surfaceIsLight ? style.defaultColorOnLight : style.defaultColor
    }

    func body(content: Content) -> some View {
        content
            .font(style.font)
            .tracking(style.tracking)
            .textCase(style.isUppercased ? .uppercase : nil)
            .lineSpacing(style.lineSpacing)
            .lineLimit(style.lineLimit)
            .minimumScaleFactor(style.minimumScale)
            .foregroundStyle(resolvedColor)
    }
}

public extension View {
    /// Applies a full Quiblee text treatment. Pass `color` to override the style's default.
    func qText(_ style: QTextStyle, color: Color? = nil) -> some View {
        modifier(QTextModifier(style: style, color: color))
    }
}
