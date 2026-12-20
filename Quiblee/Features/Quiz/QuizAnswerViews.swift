import SwiftUI

// The two ways to answer a quiz question. Each takes one tap.
//
// Motion, as in the approved preview: when a question appears its answers slide up one after
// another (the first after 0.22 s, then every 0.06 s); a picked answer gives a short pop
// (down to 95 percent, up to 103, then rest).

/// A 1-to-5 scale as five buttons. The picked number is bright and lifts a little; the numbers
/// below it are gray-blue.
struct QuizScale: View {
    let value: Int
    let range: ClosedRange<Int>
    let low: String
    let high: String
    let onPick: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let height: CGFloat = 64
    private static let radius: CGFloat = 18
    private static let lift: CGFloat = -6

    var body: some View {
        VStack(spacing: QSpace.m) {
            HStack(spacing: 10) {
                ForEach(Array(range), id: \.self) { level in
                    button(level)
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(low)
                Spacer(minLength: QSpace.m)
                Text(high)
            }
            .qText(.caption, color: QColor.textSecondary)
            .accessibilityHidden(true)
        }
    }

    private func button(_ level: Int) -> some View {
        let isPicked = level == value
        let isBelow = level < value
        return Button {
            onPick(level)
        } label: {
            Text("\(level)")
                .qText(.mono, color: isPicked || isBelow ? QColor.ink : QColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: Self.height)
                .background {
                    RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                        .fill(fill(isPicked: isPicked, isBelow: isBelow))
                        .shadow(color: Color.black.opacity(0.35), radius: 10, x: 0, y: 6)
                }
                .offset(y: isPicked && !reduceMotion ? Self.lift : 0)
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.94))
        .qAnimation(QMotion.bouncy, value: value, reduceMotion: reduceMotion)
        .modifier(QuizOptionMotion(index: level - range.lowerBound, isPicked: isPicked))
        .accessibilityLabel("\(level) of \(range.upperBound)")
        .accessibilityHint(level == range.lowerBound ? low : (level == range.upperBound ? high : ""))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func fill(isPicked: Bool, isBelow: Bool) -> LinearGradient {
        if isPicked { return QGradient.bright }
        return isBelow ? QGradient.blue : QGradient.card
    }
}

/// A set of labelled choices, one tap to pick. The picked one takes the gray-blue gradient.
/// One column by default; life areas and longer lists use two.
struct QuizOptions: View {
    let options: [String]
    let selectedIndex: Int
    var columns = 1
    let onPick: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let height: CGFloat = 56
    private static let radius: CGFloat = 18

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: max(columns, 1)),
            spacing: 10
        ) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                button(option, index: index)
            }
        }
    }

    private func button(_ option: String, index: Int) -> some View {
        let isPicked = index == selectedIndex
        return Button {
            onPick(index)
        } label: {
            Text(option)
                .qText(.headline, color: isPicked ? QColor.ink : QColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, QSpace.m)
                .frame(maxWidth: .infinity)
                .frame(height: Self.height)
                .background {
                    RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                        .fill(isPicked ? QGradient.blue : QGradient.card)
                        .shadow(color: Color.black.opacity(0.35), radius: 10, x: 0, y: 6)
                }
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.96))
        .qAnimation(QMotion.snap, value: selectedIndex, reduceMotion: reduceMotion)
        .modifier(QuizOptionMotion(index: index, isPicked: isPicked))
        .accessibilityLabel(option)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

/// The staggered entrance of an answer and its pop when it becomes the picked one.
/// With Reduce Motion on, answers fade in and there is no pop.
private struct QuizOptionMotion: ViewModifier {
    let index: Int
    let isPicked: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var pops = 0

    private static let firstDelay = 0.22
    private static let gap = 0.06
    private static let rise: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: 1.0, trigger: pops) { view, scale in
                view.scaleEffect(scale)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(0.95, duration: 0.07)
                    SpringKeyframe(1.03, duration: 0.13)
                    SpringKeyframe(1.0, duration: 0.12)
                }
            }
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : Self.rise)
            .scaleEffect(shown || reduceMotion ? 1 : 0.96)
            .onAppear(perform: enter)
            .onChange(of: isPicked) { _, picked in
                if picked && !reduceMotion { pops += 1 }
            }
    }

    private func enter() {
        let delay = Self.firstDelay + Double(min(index, QMotion.staggerCap)) * Self.gap
        withAnimation(QMotion.reduced(QMotion.bouncy.delay(delay), reduceMotion: reduceMotion)) {
            shown = true
        }
    }
}
