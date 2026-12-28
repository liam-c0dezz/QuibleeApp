import SwiftUI
import QuibleeCore

/// The rain line between two nodes: it leaves the bottom of one and falls to the top of the
/// next. This is a connector on a map, not an illustration.
struct MindMapWireShape: Shape {
    let from: CGPoint
    let to: CGPoint

    func path(in rect: CGRect) -> Path {
        let pull = (to.y - from.y) / 2
        var path = Path()
        path.move(to: from)
        path.addCurve(
            to: to,
            control1: CGPoint(x: from.x, y: from.y + pull),
            control2: CGPoint(x: to.x, y: to.y - pull)
        )
        return path
    }
}

/// One rain line: soft, light and dashed. It draws itself in when it appears. The line into a
/// finished drop turns sun yellow, and its dashes fall slowly (still with Reduce Motion).
@MainActor
struct MindMapWireView: View {
    let wire: MindMapLayout.Wire
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.qSky) private var sky
    @State private var drawn: CGFloat = 0

    private static let lineWidth: CGFloat = 3
    private static let flowPeriod = 1.6
    private static let dash: [CGFloat] = [2, 9]

    var body: some View {
        let shape = MindMapWireShape(from: wire.from, to: wire.to)
        Group {
            if wire.isHot && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    line(shape, phase: Self.phase(at: timeline.date))
                }
            } else {
                line(shape, phase: 0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear(perform: draw)
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: wire.isHot)
    }

    private func line(_ shape: MindMapWireShape, phase: CGFloat) -> some View {
        shape
            .trim(from: 0, to: drawn)
            .stroke(
                tint,
                style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, dash: Self.dash, dashPhase: phase)
            )
    }

    /// White on a dark sky; a soft blue on a light one, where white would not show.
    private var tint: Color {
        if wire.isHot { return QColor.bright }
        return sky.isDark ? Color.white.opacity(0.75) : QColor.blueDeep.opacity(0.45)
    }

    private func draw() {
        guard !reduceMotion else {
            drawn = 1
            return
        }
        let delay = 0.1 + Double(min(wire.order, 14)) * 0.05
        withAnimation(.easeOut(duration: 0.7).delay(delay)) { drawn = 1 }
    }

    /// The dashes move along the line, so they seem to fall from the cloud.
    private static func phase(at date: Date) -> CGFloat {
        let cycle = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: flowPeriod) / flowPeriod
        let length = dash.reduce(0, +)
        return -CGFloat(cycle) * length
    }
}
