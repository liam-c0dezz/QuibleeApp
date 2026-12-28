import SwiftUI

/// A slide's headline, set straight on the sky. Its words rise in one after another, and
/// again whenever the line changes.
@MainActor
struct OnbHeadline: View {
    private let text: String
    private let centred: Bool
    @Environment(\.qSky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    private static let firstWordAt = 0.15
    private static let beat = 0.07
    private static let wordGap: CGFloat = 8
    private static let lineGap: CGFloat = 0

    init(_ text: String, centred: Bool = false) {
        self.text = text
        self.centred = centred
    }

    private var words: [String] { text.split(separator: " ").map(String.init) }

    var body: some View {
        OnbWordFlow(centred: centred, wordGap: Self.wordGap, lineGap: Self.lineGap) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                Text(word)
                    .font(OnbLayout.headlineFont)
                    .qText(.title, color: sky.onSky)
                    .fixedSize()
                    .opacity(isShown ? 1 : 0)
                    .offset(y: isShown || reduceMotion ? 0 : 14)
                    .animation(wordAnimation(index), value: isShown)
            }
        }
        .frame(maxWidth: .infinity, alignment: centred ? .center : .leading)
        .onAppear { isShown = true }
        .id(text)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }

    private func wordAnimation(_ index: Int) -> Animation {
        let rise = Animation.easeOut(duration: 0.6).delay(Self.firstWordAt + Self.beat * Double(index))
        return QMotion.reduced(rise, reduceMotion: reduceMotion)
    }
}

/// The smaller line under a headline, also straight on the sky.
@MainActor
struct OnbSub: View {
    private let text: String
    private let centred: Bool
    @Environment(\.qSky) private var sky

    init(_ text: String, centred: Bool = false) {
        self.text = text
        self.centred = centred
    }

    var body: some View {
        Text(text)
            .qText(.body, color: sky.onSky.opacity(0.78))
            .lineLimit(nil)
            .multilineTextAlignment(centred ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: OnbLayout.subWidth, alignment: centred ? .center : .leading)
            .frame(maxWidth: .infinity, alignment: centred ? .center : .leading)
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
