import SwiftUI

/// The button treatments. `primary` is the ink main action with white text, `accent` the
/// one sun-yellow offer button, `secondary` a frosted white button, `quiet` plain text.
public enum QPillStyle {
    case primary
    case accent
    case secondary
    case quiet

    var fill: AnyShapeStyle {
        switch self {
        case .primary: return AnyShapeStyle(QColor.ink)
        case .accent: return AnyShapeStyle(QGradient.bright)
        case .secondary: return AnyShapeStyle(QGradient.card)
        case .quiet: return AnyShapeStyle(Color.clear)
        }
    }

    var text: Color {
        switch self {
        case .primary: return .white
        case .accent: return QColor.ink
        case .secondary: return QColor.textPrimary
        case .quiet: return QColor.textSecondary
        }
    }
}

/// Pill button that dips slightly when pressed.
public struct QPillButtonStyle: ButtonStyle {
    let style: QPillStyle
    let haptic: QHaptic?
    let isFullWidth: Bool

    public init(style: QPillStyle = .primary, haptic: QHaptic? = .tap, isFullWidth: Bool = true) {
        self.style = style
        self.haptic = haptic
        self.isFullWidth = isFullWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        QPillButtonBody(configuration: configuration, style: style, haptic: haptic, isFullWidth: isFullWidth)
    }
}

private struct QPillButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let style: QPillStyle
    let haptic: QHaptic?
    let isFullWidth: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pressed = configuration.isPressed
        configuration.label
            .qText(.headline, color: style.text)
            .padding(.horizontal, style == .quiet ? QSpace.s : QSpace.l)
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .frame(minHeight: 58)
            .background {
                Capsule(style: .continuous)
                    .fill(style.fill)
                    .shadow(color: QColor.ink.opacity(style == .quiet ? 0 : 0.2), radius: 12, x: 0, y: 6)
            }
            .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .saturation(isEnabled ? 1 : 0)
            .animation(QMotion.reduced(QMotion.snap, reduceMotion: reduceMotion), value: pressed)
            .onChange(of: pressed) { _, isPressed in
                if isPressed, let haptic { QHaptics.shared.play(haptic) }
            }
            .contentShape(Capsule())
    }
}

/// The action button: a gradient pill with an optional trailing icon.
public struct QPillButton: View {
    private let title: String
    private let icon: QIcon?
    private let style: QPillStyle
    private let haptic: QHaptic?
    private let isFullWidth: Bool
    private let action: () -> Void

    public init(
        _ title: String,
        icon: QIcon? = nil,
        style: QPillStyle = .primary,
        haptic: QHaptic? = .tap,
        fullWidth: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.style = style
        self.haptic = haptic
        self.isFullWidth = fullWidth
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: QSpace.s) {
                Text(title)
                if let icon {
                    QIconView(icon, size: 20)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(QPillButtonStyle(style: style, haptic: haptic, isFullWidth: isFullWidth))
        .accessibilityLabel(title)
    }
}

/// A round 44 point icon button on a frosted white disc: close, back and small steppers.
public struct QCircleButton: View {
    private let icon: QIcon
    private let label: String
    private let haptic: QHaptic?
    private let action: () -> Void

    public init(_ icon: QIcon, label: String, haptic: QHaptic? = .navigate, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.haptic = haptic
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            QIconView(icon, size: 20)
                .foregroundStyle(QColor.ink)
                .frame(width: 44, height: 44)
                .background {
                    Circle()
                        .fill(QGradient.white)
                        .shadow(color: QColor.ink.opacity(0.16), radius: 8, x: 0, y: 4)
                }
                .contentShape(Circle())
        }
        .buttonStyle(QPressableStyle(haptic: haptic, pressedScale: 0.9))
        .accessibilityLabel(label)
    }
}
