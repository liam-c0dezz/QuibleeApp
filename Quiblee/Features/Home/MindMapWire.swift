import SwiftUI
import QuibleeCore

/// The curved connector between two nodes: exits one node to the right and enters the next
/// from the left. This is a wire on a diagram, not an illustration.
struct MindMapWireShape: Shape {
    let from: CGPoint
    let to: CGPoint

    private static let pull: CGFloat = 60

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: from)
        path.addCurve(
            to: to,
            control1: CGPoint(x: from.x + Self.pull, y: from.y),
            control2: CGPoint(x: to.x - Self.pull, y: to.y)
        )
        return path
    }
}

/// One connector with its two end dots. It draws itself in when it appears; a finished step's
/// connector is gray-blue and carries a slow flowing dash.
@MainActor
struct MindMapWireView: View {
    let wire: MindMapLayout.Wire
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0

    private static let lineWidth: CGFloat = 3
    private static let dotSize: CGFloat = 10
    private static let flowPeriod = 1.6
    private static let dash: [CGFloat] = [4, 16]

    var body: some View {
        let shape = MindMapWireShape(from: wire.from, to: wire.to)
        let tint = wire.isHot ? QColor.blueLight : QColor.textMuted
        ZStack(alignment: .topLeading) {
            shape
                .trim(from: 0, to: drawn)
                .stroke(tint, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
            if wire.isHot && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    shape
                        .trim(from: 0, to: drawn)
                        .stroke(
                            QColor.white.opacity(0.75),
                            style: StrokeStyle(
                                lineWidth: Self.lineWidth, lineCap: .round,
                                dash: Self.dash, dashPhase: Self.phase(at: timeline.date)
                            )
                        )
                }
            }
            dot(at: wire.from, tint: tint)
            dot(at: wire.to, tint: tint)
                .opacity(drawn > 0.95 ? 1 : 0)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear(perform: draw)
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: wire.isHot)
    }

    private func dot(at point: CGPoint, tint: Color) -> some View {
        Circle()
            .fill(wire.isHot ? tint : QColor.mist)
            .frame(width: Self.dotSize, height: Self.dotSize)
            .position(point)
    }

    private func draw() {
        guard !reduceMotion else {
            drawn = 1
            return
        }
        let delay = 0.1 + Double(min(wire.order, 14)) * 0.05
        withAnimation(.easeOut(duration: 0.7).delay(delay)) { drawn = 1 }
    }

    /// The dash moves backwards along the wire, so it seems to flow from left to right.
    private static func phase(at date: Date) -> CGFloat {
        let cycle = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: flowPeriod) / flowPeriod
        let length = dash.reduce(0, +)
        return -CGFloat(cycle) * length
    }
}
