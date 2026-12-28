import SwiftUI

/// Slide 7: how rain works, on a clear sky. Under Quib three small steps drop in one after
/// another, the way a held reel rains.
@MainActor
struct OnbRainScreen: View {
    private static let quibSize: CGFloat = 190
    private static let rainbowSize: CGFloat = 72
    private static let steps = [
        "Watch it once more, keep one idea", "Do the 5 minute version today",
        "Same time tomorrow, a little longer"
    ]

    var body: some View {
        OnbSlide(
            "A cloud holds it. Rain is the plan.",
            sub: "Share a reel to Quiblee and it becomes a cloud. Tell me how heavy it is and it rains steps. "
                + "Do them and the sky clears.",
            pose: .proud, size: Self.quibSize, side: .center, art: nil, contentFirst: true
        ) {
            VStack(spacing: QSpace.s) {
                ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                    Text(step)
                        .qText(.bodyStrong, color: QColor.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, QSpace.m)
                        .padding(.vertical, QSpace.s + QSpace.xs)
                        .frame(maxWidth: .infinity)
                        .onbCard()
                        .onbDrop(index)
                }
                QArtView(.rainbow, size: Self.rainbowSize)
                    .onbDrop(Self.steps.count)
            }
            .padding(.horizontal, QSpace.xl)
        } actions: {
            OnbContinue()
        }
    }
}

/// Drops in from above on the slide's beats: 0.9 seconds, then one every 0.45 seconds.
private struct OnbDrop: ViewModifier {
    let beat: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    private static let firstAt = 0.9
    private static let gap = 0.45
    private static let fall: CGFloat = 26

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : -Self.fall)
            .onAppear {
                let delay = Self.firstAt + Self.gap * Double(max(beat, 0))
                withAnimation(QMotion.reduced(.easeOut(duration: 0.9).delay(delay), reduceMotion: reduceMotion)) {
                    isShown = true
                }
            }
    }
}

private extension View {
    func onbDrop(_ beat: Int) -> some View {
        modifier(OnbDrop(beat: beat))
    }
}
