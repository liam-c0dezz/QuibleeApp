import SwiftUI

/// The short moment while a plan is being written, on a rain sky: the cloud picture, three
/// lines that tick in one after another, and a sun-yellow bar that fills. The rain is the
/// sky's own; the cloud is the `QuibCloud` picture, not a drawing and not the animated mascot.
/// Text sits straight on the dark sky, so it takes the sky's own text colour (white).
///
/// The bar is a promise of "soon", not a measurement: it eases to most of the way in 1.9 s and
/// waits there until the plan is back. With Reduce Motion on, everything is shown at once.
@MainActor
struct QuizWritingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.qSky) private var sky
    @State private var fill = 0.0
    @State private var litLines = 0

    private static let lines = ["Reading your answers", "Sizing the steps", "Placing them in your day"]
    private static let firstLine = 0.2
    private static let lineGap = 0.55
    private static let lineRise: CGFloat = 10
    private static let fillSeconds = 1.9
    private static let fillTarget = 0.94
    private static let barSize = CGSize(width: 200, height: 10)
    private static let cloudWidth: CGFloat = 180

    var body: some View {
        VStack(spacing: QSpace.l) {
            Image("QuibCloud")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: Self.cloudWidth)
                .shadow(color: QColor.ink.opacity(0.25), radius: 14, x: 0, y: 12)
                .accessibilityHidden(true)
            Text("Writing your plan")
                .qText(.title, color: sky.onSky)
            VStack(spacing: QSpace.s) {
                ForEach(Array(Self.lines.enumerated()), id: \.offset) { index, line in
                    Text(line)
                        .qText(.label, color: sky.onSky.opacity(0.85))
                        .opacity(index < litLines ? 1 : 0)
                        .offset(y: index < litLines || reduceMotion ? 0 : Self.lineRise)
                }
            }
            bar
        }
        .padding(.horizontal, QSpace.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Writing your plan")
        .task { await play() }
    }

    private var bar: some View {
        Capsule(style: .continuous)
            .fill(Color.white.opacity(0.35))
            .frame(width: Self.barSize.width, height: Self.barSize.height)
            .overlay(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(QGradient.bright)
                    .frame(width: Self.barSize.width * fill, height: Self.barSize.height)
            }
            .clipShape(Capsule(style: .continuous))
    }

    /// Starts the bar, then lights the three lines on their beats.
    private func play() async {
        guard !reduceMotion else {
            fill = Self.fillTarget
            litLines = Self.lines.count
            return
        }
        withAnimation(.easeOut(duration: Self.fillSeconds)) { fill = Self.fillTarget }
        var waited = 0.0
        for index in Self.lines.indices {
            let due = Self.firstLine + Double(index) * Self.lineGap
            try? await Task.sleep(nanoseconds: UInt64((due - waited) * 1_000_000_000))
            waited = due
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.5)) { litLines = index + 1 }
        }
    }
}
