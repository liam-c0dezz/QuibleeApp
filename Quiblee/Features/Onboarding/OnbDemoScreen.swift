import SwiftUI

/// Screen 11: "Here is what I do with one reel." A staged demo: the shared reel, the three
/// quick questions, then three small steps, each arriving in turn.
@MainActor
struct OnbDemoScreen: View {
    private static let chips = ["How much it matters", "How much time", "When"]
    private static let steps = [("Step 1", "2 minutes today"), ("Step 2", "A bit longer"), ("Habit", "Daily habit")]

    var body: some View {
        OnbAskLayout("Here is what I do with one reel.", pose: .point, onTrailing: false) {
            VStack(spacing: QSpace.s) {
                reelCard.onbRise(0)
                arrow.onbRise(1)
                questionsCard.onbRise(2)
                arrow.onbRise(3)
                stepsRow.onbRise(4)
            }
            Text("One reel in, a few small steps out. The last step becomes a habit.")
                .qText(.body, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .onbRise(5)
        } actions: {
            OnbContinue()
        }
    }

    private var reelCard: some View {
        OnbDemoCard(isLight: true) {
            OnbKicker("1 · You share a reel", color: QColor.blueDeep)
            Text("Morning stretch routine").qText(.bodyStrong, color: QColor.ink)
        }
    }

    private var questionsCard: some View {
        OnbDemoCard {
            OnbKicker("2 · Three quick questions")
            HStack(spacing: QSpace.xs + QSpace.xxs) {
                ForEach(Self.chips, id: \.self) { chip in
                    Text(chip)
                        .qText(.caption, color: QColor.textPrimary)
                        .lineLimit(2)
                        .padding(.horizontal, QSpace.s)
                        .padding(.vertical, QSpace.xs + QSpace.xxs)
                        .background(Capsule(style: .continuous).fill(QColor.slabRaised))
                }
            }
        }
    }

    private var stepsRow: some View {
        HStack(spacing: QSpace.s) {
            ForEach(Self.steps, id: \.0) { step in
                OnbDemoCard {
                    OnbKicker(step.0)
                    Text(step.1).qText(.caption, color: QColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var arrow: some View {
        QIconView(.arrowDown, size: 18)
            .foregroundStyle(QColor.textMuted)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

/// One card of the demo: gray, or light for the shared reel.
@MainActor
private struct OnbDemoCard<Content: View>: View {
    private let isLight: Bool
    private let content: Content

    init(isLight: Bool = false, @ViewBuilder content: () -> Content) {
        self.isLight = isLight
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.xs + QSpace.xxs) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, QSpace.m)
        .padding(.vertical, QSpace.s + QSpace.xs)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isLight ? QGradient.white : QGradient.card)
                .shadow(color: QColor.groundDeep.opacity(0.5), radius: 10, x: 0, y: 6)
        }
        .environment(\.qSurfaceIsLight, isLight)
        .accessibilityElement(children: .combine)
    }
}

/// Rises in at the demo's beats: 0.5, 0.95, 1.25, 1.7 and 2.0 seconds.
private struct OnbRise: ViewModifier {
    let beat: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    private static let delays = [0.5, 0.95, 1.25, 1.7, 2.0, 2.3]

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : 18)
            .onAppear {
                let delay = Self.delays[min(max(beat, 0), Self.delays.count - 1)]
                withAnimation(QMotion.reduced(.easeOut(duration: 0.5).delay(delay), reduceMotion: reduceMotion)) {
                    isShown = true
                }
            }
    }
}

private extension View {
    func onbRise(_ beat: Int) -> some View {
        modifier(OnbRise(beat: beat))
    }
}
