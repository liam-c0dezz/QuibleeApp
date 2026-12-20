import SwiftUI

// Entrance, press and state-change primitives. Loops live in QMotionLoops.swift,
// reactions and gestures in QMotionReactions.swift. See DESIGN.md section 5.3.

// MARK: - qAppear

private struct QAppearModifier: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible || reduceMotion ? 0 : 22)
            .scaleEffect(isVisible || reduceMotion ? 1 : 0.97, anchor: .bottom)
            .onAppear {
                withAnimation(QMotion.reduced(QMotion.stagger(index), reduceMotion: reduceMotion)) {
                    isVisible = true
                }
            }
    }
}

// MARK: - qPressable

/// Press response: the element dips and dims slightly, then springs back.
public struct QPressableStyle: ButtonStyle {
    public var haptic: QHaptic?
    public var pressedScale: CGFloat

    public init(haptic: QHaptic? = .tap, pressedScale: CGFloat = 0.96) {
        self.haptic = haptic
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        QPressableBody(configuration: configuration, haptic: haptic, pressedScale: pressedScale)
    }
}

private struct QPressableBody: View {
    let configuration: ButtonStyleConfiguration
    let haptic: QHaptic?
    let pressedScale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1)
            .offset(
                x: configuration.isPressed ? QOffset.pressed.width - 1 : 0,
                y: configuration.isPressed ? QOffset.pressed.height - 1 : 0
            )
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(QMotion.reduced(QMotion.snap, reduceMotion: reduceMotion), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed, let haptic { QHaptics.shared.play(haptic) }
            }
    }
}

// MARK: - qSlabDrop

private struct QSlabDropModifier: ViewModifier {
    let index: Int
    let haptic: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false

    private var delay: Double { Double(min(index, QMotion.staggerCap)) * 0.09 }

    func body(content: Content) -> some View {
        content
            .opacity(hasLanded ? 1 : 0)
            .offset(y: hasLanded || reduceMotion ? 0 : -70)
            .scaleEffect(x: 1, y: hasLanded || reduceMotion ? 1 : 1.08, anchor: .bottom)
            .rotationEffect(.degrees(hasLanded || reduceMotion ? 0 : -2.5), anchor: .bottomTrailing)
            .onAppear {
                let animation = QMotion.reduced(QMotion.heavy.delay(delay), reduceMotion: reduceMotion)
                withAnimation(animation) { hasLanded = true }
            }
            .task { @MainActor in
                guard haptic else { return }
                try? await Task.sleep(nanoseconds: UInt64((delay + 0.22) * 1_000_000_000))
                guard !Task.isCancelled else { return }
                QHaptics.shared.play(.slabDrop)
            }
    }
}

// MARK: - Simple entrances

private struct QPopInModifier: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isVisible || reduceMotion ? 1 : 0.55)
            .opacity(isVisible ? 1 : 0)
            .onAppear {
                withAnimation(QMotion.reduced(QMotion.bouncy.delay(delay), reduceMotion: reduceMotion)) {
                    isVisible = true
                }
            }
    }
}

private struct QBlurInModifier: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .blur(radius: isVisible || reduceMotion ? 0 : 14)
            .opacity(isVisible ? 1 : 0)
            .onAppear {
                withAnimation(QMotion.reduced(QMotion.stagger(index, base: 0.07), reduceMotion: reduceMotion)) {
                    isVisible = true
                }
            }
    }
}

private struct QRiseFromGroundModifier: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasRisen = false

    func body(content: Content) -> some View {
        content
            .offset(y: hasRisen || reduceMotion ? 0 : 60)
            .opacity(reduceMotion && !hasRisen ? 0 : 1)
            .mask { Rectangle() }
            .onAppear {
                withAnimation(QMotion.reduced(QMotion.stagger(index, base: 0.08), reduceMotion: reduceMotion)) {
                    hasRisen = true
                }
            }
    }
}

/// Horizontal shear used by `qSkewIn`.
struct QSkewEffect: GeometryEffect {
    var skew: CGFloat

    var animatableData: CGFloat {
        get { skew }
        set { skew = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let shear = CGAffineTransform(a: 1, b: 0, c: skew, d: 1, tx: -skew * size.height / 2, ty: 0)
        return ProjectionTransform(shear)
    }
}

private struct QSkewInModifier: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .modifier(QSkewEffect(skew: isVisible || reduceMotion ? 0 : -0.35))
            .offset(x: isVisible || reduceMotion ? 0 : 40)
            .opacity(isVisible ? 1 : 0)
            .onAppear {
                withAnimation(QMotion.reduced(QMotion.stagger(index), reduceMotion: reduceMotion)) {
                    isVisible = true
                }
            }
    }
}

// MARK: - State driven

private struct QRevealModifier: ViewModifier {
    let isRevealed: Bool
    let edge: Edge
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var anchor: UnitPoint {
        switch edge {
        case .leading: return .leading
        case .trailing: return .trailing
        case .top: return .top
        case .bottom: return .bottom
        }
    }

    private var isHorizontal: Bool { edge == .leading || edge == .trailing }

    func body(content: Content) -> some View {
        let hidden: CGFloat = 0.001
        let amount: CGFloat = isRevealed ? 1 : hidden
        return content
            .mask {
                Rectangle()
                    .scaleEffect(
                        x: isHorizontal ? amount : 1,
                        y: isHorizontal ? 1 : amount,
                        anchor: anchor
                    )
            }
            .opacity(reduceMotion && !isRevealed ? 0 : 1)
            .animation(QMotion.reduced(QMotion.reveal, reduceMotion: reduceMotion), value: isRevealed)
    }
}

private struct QSlideSwapModifier<Value: Hashable>: ViewModifier {
    let value: Value
    let edge: Edge
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var transition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let opposite: Edge = {
            switch edge {
            case .leading: return .trailing
            case .trailing: return .leading
            case .top: return .bottom
            case .bottom: return .top
            }
        }()
        return .asymmetric(
            insertion: .move(edge: edge).combined(with: .opacity),
            removal: .move(edge: opposite).combined(with: .opacity)
        )
    }

    func body(content: Content) -> some View {
        ZStack {
            content
                .id(value)
                .transition(transition)
        }
        .clipped()
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: value)
    }
}

// MARK: - Public API

public extension View {
    /// Staggered rise, fade and settle on first appearance. Use for at most 8 items per screen.
    func qAppear(index: Int = 0) -> some View { modifier(QAppearModifier(index: index)) }

    /// Press response for buttons. Apply to a `Button` or a container of buttons.
    func qPressable(haptic: QHaptic? = .tap) -> some View { buttonStyle(QPressableStyle(haptic: haptic)) }

    /// A card drops in from above with overshoot and a `slabDrop` haptic.
    func qSlabDrop(index: Int = 0, haptic: Bool = true) -> some View {
        modifier(QSlabDropModifier(index: index, haptic: haptic))
    }

    /// Springy scale-in from 55 percent.
    func qPopIn(delay: Double = 0) -> some View { modifier(QPopInModifier(delay: delay)) }

    /// Focus-pull entrance: blur to sharp.
    func qBlurIn(index: Int = 0) -> some View { modifier(QBlurInModifier(index: index)) }

    /// Emerges from beneath its own bottom edge, sliding up into place.
    func qRiseFromGround(index: Int = 0) -> some View { modifier(QRiseFromGroundModifier(index: index)) }

    /// Shears in from the trailing side and straightens.
    func qSkewIn(index: Int = 0) -> some View { modifier(QSkewInModifier(index: index)) }


    /// Mask wipe that reveals the view from `edge`.
    func qReveal(isRevealed: Bool, edge: Edge = .leading) -> some View {
        modifier(QRevealModifier(isRevealed: isRevealed, edge: edge))
    }

    /// Animated digit-by-digit numeric transition for `Text` showing `value`.
    func qCountUp(_ value: Double) -> some View {
        contentTransition(.numericText(value: value))
            .animation(QMotion.spring, value: value)
    }

    /// Slides the old content out and the new content in whenever `value` changes.
    func qSlideSwap<Value: Hashable>(_ value: Value, from edge: Edge = .trailing) -> some View {
        modifier(QSlideSwapModifier(value: value, edge: edge))
    }

}
