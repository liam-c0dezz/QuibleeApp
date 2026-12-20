import SwiftUI

/// The short moment while a plan is being written. Quib thinks (the one place he appears
/// outside onboarding and the pop-ups), three lines tick in one after another, and a bar fills.
///
/// The bar is a promise of "soon", not a measurement: it eases to most of the way in 1.9 s and
/// waits there until the plan is back. With Reduce Motion on, everything is shown at once.
@MainActor
struct QuizWritingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fill = 0.0
    @State private var litLines = 0

    private static let lines = ["Reading your answers", "Sizing the steps", "Placing them in your day"]
    private static let firstLine = 0.2
    private static let lineGap = 0.55
    private static let lineRise: CGFloat = 10
    private static let fillSeconds = 1.9
    private static let fillTarget = 0.94
    private static let barSize = CGSize(width: 200, height: 10)
    private static let mascotSize: CGFloat = 150

    var body: some View {
        VStack(spacing: QSpace.l) {
            QMascot(pose: .think, size: Self.mascotSize, entrance: .loop)
                .frame(width: Self.mascotSize, height: Self.mascotSize)
                .qMascotOnTop()
            Text("writing your plan")
                .qText(.title, color: QColor.textPrimary)
            VStack(spacing: QSpace.s) {
                ForEach(Array(Self.lines.enumerated()), id: \.offset) { index, line in
                    Text(line)
                        .qText(.label, color: QColor.textSecondary)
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
            .fill(QColor.slabRaised)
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
