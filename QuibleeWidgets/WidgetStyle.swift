import SwiftUI
import WidgetKit

/// Shared pieces for the widgets: a sky behind, one frosted white panel on it, ink text, and
/// sun yellow for what is done.
///
/// The widget target compiles only `Quiblee/DesignSystem/Tokens` (see project.yml), so it has
/// `QColor`, `QGradient` and the icons but not `QSky`, and none of the picture catalogs. The
/// two sky tones below repeat the clear and rain colours of `QSky`; no picture is used here.
enum WidgetStyle {
    /// Corner radius of a node card.
    static let nodeRadius: CGFloat = 14
    /// Gap between a node and the connector beside it.
    static let connectorGap: CGFloat = 3
    static let connectorLength: CGFloat = 10
    static let connectorThickness: CGFloat = 3
    /// The frosted panel: its distance from the widget's edge, its padding and its corners.
    static let panelInset: CGFloat = 8
    static let panelPadding: CGFloat = 10
    static let panelRadius: CGFloat = 16
}

/// The sky behind a widget. Clear by default; the rain tone while a step is still due today
/// (a plan is rain, so rain means there is something to do).
enum WidgetSky {
    case clear
    case rain

    static func current(for entry: QuibleeEntry) -> WidgetSky {
        entry.next == nil ? .clear : .rain
    }

    /// The same top-to-bottom colours as `QSky.clear` and `QSky.rain` in the app.
    private var colors: [Color] {
        switch self {
        case .clear: return [Color(hex: 0x7FB6F5), Color(hex: 0xBFD9FF), Color(hex: 0xF4F8FD)]
        case .rain: return [Color(hex: 0x3F5F8F), Color(hex: 0x6F8FBD), Color(hex: 0xA9BEDD)]
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }
}

extension View {
    /// Puts the widget's content on one frosted white panel, inset from the widget's edge so
    /// the sky shows around it. Everything on the panel is ink, whichever sky is behind.
    func widgetPanel() -> some View {
        padding(WidgetStyle.panelPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                QGradient.card,
                in: RoundedRectangle(cornerRadius: WidgetStyle.panelRadius, style: .continuous)
            )
            .padding(WidgetStyle.panelInset)
    }
}

/// The small-caps label above a node or a card, such as the reel's name.
struct WidgetLabel: View {
    let text: String
    let color: Color

    init(_ text: String, color: Color = QColor.textSecondary) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .font(.system(.caption2, design: .default, weight: .semibold).smallCaps())
            .tracking(0.6)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

/// A round check mark. The mark is always ink, so it reads on every disc.
/// Done: a sun-yellow disc. Open: a sky-blue disc, or a white disc when the card under it is
/// itself sky blue (`onBlue`). `isFaint` is for steps that are not up yet.
struct WidgetCheck: View {
    let isDone: Bool
    let diameter: CGFloat
    var onBlue = false
    var isFaint = false

    var body: some View {
        Circle()
            .fill(fill)
            .frame(width: diameter, height: diameter)
            .overlay {
                QIconView(.check, size: diameter * 0.48)
                    .foregroundStyle(QColor.ink.opacity(isFaint && !isDone ? 0.45 : 1))
            }
            .accessibilityHidden(true)
    }

    private var fill: AnyShapeStyle {
        if isDone { return AnyShapeStyle(QGradient.bright) }
        if isFaint { return AnyShapeStyle(QColor.ink.opacity(0.1)) }
        return onBlue ? AnyShapeStyle(QColor.white) : AnyShapeStyle(QGradient.blue)
    }
}

/// The plain line that joins two nodes. Sun yellow once the step after it is reached.
struct WidgetConnector: View {
    let isLit: Bool

    var body: some View {
        Capsule(style: .continuous)
            .fill(isLit ? QColor.bright : QColor.groundDeep)
            .frame(width: WidgetStyle.connectorLength, height: WidgetStyle.connectorThickness)
            .padding(.horizontal, WidgetStyle.connectorGap)
            .accessibilityHidden(true)
    }
}
