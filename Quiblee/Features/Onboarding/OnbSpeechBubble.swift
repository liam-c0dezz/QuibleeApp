import SwiftUI

/// One piece of a word: plain or bold text, or the number that counts up.
private enum OnbWordPiece: Hashable {
    case text(String, bold: Bool)
    case count
}

/// Quib's speech bubble for onboarding. Its words pop in one after another, and the whole
/// bubble pops again whenever the line changes.
///
/// Write `**...**` around words to set them bold, and `{n}` where `count` should count up.
@MainActor
struct OnbSpeechBubble: View {
    private let text: String
    private let tail: QBubbleTail
    private let delay: Double
    private let count: Int?

    private static let radius: CGFloat = 20
    private static let pointerSize: CGFloat = 16
    private static let maxWidth: CGFloat = 290

    /// `delay` is when the first word appears, in seconds.
    init(_ text: String, tail: QBubbleTail, delay: Double = 0.52, count: Int? = nil) {
        self.text = text
        self.tail = tail
        self.delay = delay
        self.count = count
    }

    private var isCentred: Bool { tail == .down || tail == .none }

    var body: some View {
        OnbWordsReveal(text: text, centred: isCentred, delay: delay, count: count)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                    .fill(QGradient.card)
                    .shadow(color: QColor.groundDeep.opacity(0.5), radius: 14, x: 0, y: 8)
            }
            .overlay(alignment: pointerAlignment) {
                if tail != .none { pointer }
            }
            .frame(maxWidth: Self.maxWidth, alignment: isCentred ? .center : .leading)
            .qPopIn(delay: isCentred ? 0.4 : 0)
            .id(text)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Quib says: \(spoken)")
    }

    /// The line as VoiceOver reads it.
    private var spoken: String {
        let plain = text.replacingOccurrences(of: "**", with: "")
        return plain.replacingOccurrences(of: "{n}", with: count.map(String.init) ?? "")
    }

    private var pointer: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(QGradient.card)
            .frame(width: Self.pointerSize, height: Self.pointerSize)
            .rotationEffect(.degrees(45))
            .alignmentGuide(.leading) { $0[HorizontalAlignment.center] }
            .alignmentGuide(.trailing) { $0[HorizontalAlignment.center] }
            .alignmentGuide(.bottom) { $0[VerticalAlignment.center] }
    }

    private var pointerAlignment: Alignment {
        switch tail {
        case .leading: return .leading
        case .trailing: return .trailing
        case .down, .none: return .bottom
        }
    }
}

/// The words of a line, laid out like a paragraph, each rising in on its own beat.
@MainActor
private struct OnbWordsReveal: View {
    let text: String
    let centred: Bool
    let delay: Double
    let count: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    private static let beat = 0.045
    private static let wordGap: CGFloat = 5
    private static let lineGap: CGFloat = 3

    private var words: [[OnbWordPiece]] { Self.parse(text) }

    var body: some View {
        OnbWordFlow(centred: centred, wordGap: Self.wordGap, lineGap: Self.lineGap) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, pieces in
                word(pieces)
                    .opacity(isShown ? 1 : 0)
                    .offset(y: isShown || reduceMotion ? 0 : 8)
                    .scaleEffect(isShown || reduceMotion ? 1 : 0.9)
                    .animation(wordAnimation(index), value: isShown)
            }
        }
        .onAppear { isShown = true }
    }

    private func wordAnimation(_ index: Int) -> Animation {
        let spring = Animation.spring(response: 0.34, dampingFraction: 0.62)
        return QMotion.reduced(spring.delay(delay + Self.beat * Double(index)), reduceMotion: reduceMotion)
    }

    private func word(_ pieces: [OnbWordPiece]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                switch piece {
                case let .text(value, bold):
                    Text(value).fontWeight(bold ? .heavy : .semibold)
                case .count:
                    OnbCountUp(count ?? 0).fontWeight(.heavy)
                }
            }
        }
        .qText(.bodyStrong, color: QColor.textPrimary)
        .fixedSize()
    }

    /// Splits a line into words, each a list of pieces. `**` toggles bold; `{n}` is the number.
    private static func parse(_ text: String) -> [[OnbWordPiece]] {
        var bold = false
        return text.split(separator: " ").map { raw in
            var pieces: [OnbWordPiece] = []
            for (index, chunk) in raw.components(separatedBy: "**").enumerated() {
                if index > 0 { bold.toggle() }
                pieces.append(contentsOf: Self.split(chunk, bold: bold))
            }
            return pieces
        }
    }

    private static func split(_ chunk: String, bold: Bool) -> [OnbWordPiece] {
        let parts = chunk.components(separatedBy: "{n}")
        var result: [OnbWordPiece] = []
        for (index, part) in parts.enumerated() {
            if index > 0 { result.append(.count) }
            if !part.isEmpty { result.append(.text(part, bold: bold)) }
        }
        return result
    }
}

/// Lays words out in lines that wrap at the available width, centred or leading.
private struct OnbWordFlow: Layout {
    let centred: Bool
    let wordGap: CGFloat
    let lineGap: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = arrange(subviews, width: proposal.width ?? .infinity)
        let width = lines.map(\.width).max() ?? 0
        let height = lines.map(\.height).reduce(0, +) + lineGap * CGFloat(max(lines.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in arrange(subviews, width: bounds.width) {
            var x = centred ? bounds.minX + (bounds.width - line.width) / 2 : bounds.minX
            for index in line.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (line.height - size.height) / 2), proposal: ProposedViewSize(size)
                )
                x += size.width + wordGap
            }
            y += line.height + lineGap
        }
    }

    private struct Line {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Line] {
        var lines: [Line] = []
        var current = Line()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let added = current.indices.isEmpty ? size.width : current.width + wordGap + size.width
            if added > width, !current.indices.isEmpty {
                lines.append(current)
                current = Line()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + wordGap + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { lines.append(current) }
        return lines
    }
}
