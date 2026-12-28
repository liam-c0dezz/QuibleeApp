import SwiftUI

// Quib is one persistent character across the whole flow. Each screen only marks where he
// stands (`OnbQuibSpot`); the flow draws him once, in an overlay above everything, and flies
// him from the old spot to the new one, changing pose and playing the spot's entrance.

/// How Quib stands on one screen.
struct OnbQuibLook: Equatable {
    let pose: QMascotPose
    let size: CGFloat
    let entrance: QMascotMove?
    var facing: QMascotFacing = .trailing
}

/// A spot reported by a screen: its look, the screen it belongs to and where it is.
struct OnbQuibMark {
    let screen: OnbScreen
    let look: OnbQuibLook
    let bounds: Anchor<CGRect>
}

struct OnbQuibMarkKey: PreferenceKey {
    static let defaultValue: [OnbQuibMark] = []

    static func reduce(value: inout [OnbQuibMark], nextValue: () -> [OnbQuibMark]) {
        value.append(contentsOf: nextValue())
    }
}

private struct OnbScreenKey: EnvironmentKey {
    static let defaultValue: OnbScreen = .splash
}

extension EnvironmentValues {
    /// The screen a view belongs to. Set by the flow, so a screen sliding out keeps its own.
    var onbScreen: OnbScreen {
        get { self[OnbScreenKey.self] }
        set { self[OnbScreenKey.self] = newValue }
    }
}

/// An empty square where Quib will stand. Takes up his room in the layout.
struct OnbQuibSpot: View {
    private let look: OnbQuibLook
    @Environment(\.onbScreen) private var screen

    init(_ pose: QMascotPose, size: CGFloat, entrance: QMascotMove? = nil, facing: QMascotFacing = .trailing) {
        look = OnbQuibLook(pose: pose, size: size, entrance: entrance, facing: facing)
    }

    var body: some View {
        Color.clear
            .frame(width: look.size, height: look.size * QMascot.aspect)
            .anchorPreference(key: OnbQuibMarkKey.self, value: .bounds) { bounds in
                [OnbQuibMark(screen: screen, look: look, bounds: bounds)]
            }
            .accessibilityHidden(true)
    }
}

/// Quib himself, drawn at the current screen's spot. Lives in the flow's overlay, so nothing
/// on any screen can cover him. During the intro he stays unseen until the glass starts to
/// open, then fades and sharpens in front of it.
@MainActor
struct OnbQuibStage: View {
    let marks: [OnbQuibMark]
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var move: QMascotMove?
    @State private var plays = 0

    /// How long he takes to come into focus when the intro lets him through.
    private static let unveilSeconds = 1.8
    private static let veilBlur: CGFloat = 12

    var body: some View {
        GeometryReader { proxy in
            if let mark = marks.last(where: { $0.screen == model.screen }) {
                let rect = proxy[mark.bounds]
                figure(mark.look)
                    .position(x: rect.midX, y: rect.midY)
                    .animation(QMotion.reduced(QMotion.settle, reduceMotion: reduceMotion), value: rect)
                    .onChange(of: mark.screen, initial: true) { _, _ in
                        play(mark.look.entrance)
                    }
            }
        }
        .allowsHitTesting(false)
        .zIndex(QMascotLayer.top)
        .onChange(of: model.reactionCount) { _, _ in
            play(model.reaction)
        }
        .accessibilityHidden(true)
    }

    private func figure(_ look: OnbQuibLook) -> some View {
        QMascot(pose: look.pose, size: look.size, facing: look.facing)
            .qMascotMove(move, trigger: plays, unit: look.size)
            .blur(radius: model.isQuibVeiled ? Self.veilBlur : 0)
            .opacity(model.isQuibVeiled ? 0 : 1)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: Self.unveilSeconds), value: model.isQuibVeiled
            )
    }

    private func play(_ next: QMascotMove?) {
        guard let next, !reduceMotion else { return }
        move = next
        plays += 1
    }
}
