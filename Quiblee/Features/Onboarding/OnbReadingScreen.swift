import SwiftUI

/// Screen 9: "Reading your answers". Three lines tick in, a bar fills, and after about 2.8
/// seconds the read appears with a success haptic. Going back skips this screen.
@MainActor
struct OnbReadingScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRunning = false

    private static let lines = ["Counting what you save", "Finding where it stalls", "Sizing a first step for you"]
    private static let quibSize: CGFloat = 130
    private static let holdNanoseconds: UInt64 = 2_800_000_000
    private static let fillSeconds = 2.6

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: OnbLayout.headerHeight)
            Spacer(minLength: QSpace.m)
            VStack(spacing: QSpace.l) {
                OnbQuibSpot(.think, size: Self.quibSize, entrance: .loop)
                OnbHeading("Reading your answers")
                    .multilineTextAlignment(.center)
                VStack(spacing: QSpace.m) {
                    ForEach(Array(Self.lines.enumerated()), id: \.offset) { index, line in
                        OnbTickRow(text: line, index: index, isRunning: isRunning)
                    }
                }
            }
            .padding(.horizontal, QSpace.margin)
            Spacer(minLength: QSpace.m)
            OnbFillBar(value: isRunning ? 1 : 0)
                .animation(.linear(duration: reduceMotion ? 0 : Self.fillSeconds), value: isRunning)
                .padding(.horizontal, QSpace.margin)
                .padding(.bottom, QSpace.l)
                .accessibilityLabel("Reading")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { isRunning = true }
        .task { await hold() }
    }

    private func hold() async {
        do {
            try await Task.sleep(nanoseconds: Self.holdNanoseconds)
        } catch {
            // The person went back, which ends this screen and cancels the wait.
            return
        }
        if model.finishReading() {
            QHaptics.shared.play(.success)
        }
    }
}

/// One line on the reading screen: the card rises in, then its check mark pops.
@MainActor
private struct OnbTickRow: View {
    let text: String
    let index: Int
    let isRunning: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let gap = 0.7
    private static let tickSize: CGFloat = 28

    var body: some View {
        HStack(spacing: QSpace.m) {
            Circle()
                .fill(QGradient.blue)
                .frame(width: Self.tickSize, height: Self.tickSize)
                .overlay {
                    QIconView(.check, size: 16).foregroundStyle(QColor.ink)
                }
                .scaleEffect(isRunning || reduceMotion ? 1 : 0.3)
                .opacity(isRunning ? 1 : 0.2)
                .animation(animation(QMotion.bouncy, at: 0.7), value: isRunning)
                .accessibilityHidden(true)
            Text(text)
                .qText(.bodyStrong)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, QSpace.m)
        .frame(maxWidth: .infinity, minHeight: OnbLayout.rowHeight)
        .background {
            RoundedRectangle(cornerRadius: OnbLayout.cardRadius, style: .continuous)
                .fill(QGradient.card)
        }
        .opacity(isRunning ? 1 : 0)
        .offset(y: isRunning || reduceMotion ? 0 : 10)
        .animation(animation(.easeOut(duration: 0.5), at: 0.3), value: isRunning)
        .accessibilityElement(children: .combine)
    }

    private func animation(_ base: Animation, at start: Double) -> Animation {
        QMotion.reduced(base.delay(start + Self.gap * Double(index)), reduceMotion: reduceMotion)
    }
}
