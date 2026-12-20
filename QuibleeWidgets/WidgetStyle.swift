import SwiftUI
import WidgetKit

/// Shared pieces for the widgets. Colours come only from `QColor` and `QGradient`:
/// black, white and gray gradients and the one gray-blue.
enum WidgetStyle {
    /// Corner radius of a node card, matching the map in the app.
    static let nodeRadius: CGFloat = 14
    /// Gap between a node and the connector beside it.
    static let connectorGap: CGFloat = 3
    static let connectorLength: CGFloat = 10
    static let connectorThickness: CGFloat = 3
}

/// The small-caps label above a node or a card, such as the reel's name.
struct WidgetLabel: View {
    let text: String
    let color: Color

    init(_ text: String, color: Color = QColor.textMuted) {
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

/// A round check mark. Open: a gray-blue disc. Done: a light disc.
/// `onLight` is for light or gray-blue cards: done turns ink, open turns a faint ink disc.
struct WidgetCheck: View {
    let isDone: Bool
    let diameter: CGFloat
    var onLight = false

    var body: some View {
        Circle()
            .fill(fill)
            .frame(width: diameter, height: diameter)
            .overlay {
                QIconView(.check, size: diameter * 0.48)
                    .foregroundStyle(mark)
            }
            .accessibilityHidden(true)
    }

    private var fill: AnyShapeStyle {
        switch (isDone, onLight) {
        case (true, true): return AnyShapeStyle(QColor.ink)
        case (true, false): return AnyShapeStyle(QGradient.bright)
        case (false, true): return AnyShapeStyle(QColor.ink.opacity(0.18))
        case (false, false): return AnyShapeStyle(QGradient.blue)
        }
    }

    private var mark: Color {
        isDone && onLight ? QColor.white : QColor.ink
    }
}

/// The plain line that joins two nodes on the map.
struct WidgetConnector: View {
    let isLit: Bool

    var body: some View {
        Capsule(style: .continuous)
            .fill(isLit ? QColor.bright : QColor.slabRaised)
            .frame(width: WidgetStyle.connectorLength, height: WidgetStyle.connectorThickness)
            .padding(.horizontal, WidgetStyle.connectorGap)
            .accessibilityHidden(true)
    }
}
