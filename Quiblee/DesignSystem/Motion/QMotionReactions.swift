import SwiftUI

// Trigger-driven reactions and gesture-driven physics. See DESIGN.md section 5.3.

// MARK: - Keyframe reactions

private struct QWobbleModifier<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    let angle: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let a = reduceMotion ? 0 : angle
        return content.keyframeAnimator(initialValue: 0.0, trigger: trigger) { view, degrees in
            view.rotationEffect(.degrees(degrees), anchor: .bottom)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-a, duration: 0.08)
                CubicKeyframe(a * 0.8, duration: 0.12)
                CubicKeyframe(-a * 0.5, duration: 0.12)
                SpringKeyframe(0, duration: 0.35, spring: .bouncy)
            }
        }
    }
}

struct QShakeValue {
    var x: CGFloat = 0
    var opacity: Double = 1
}

private struct QShakeModifier<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    let distance: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let d = reduceMotion ? 0 : distance
        let dip = reduceMotion ? 0.45 : 1.0
        return content.keyframeAnimator(initialValue: QShakeValue(), trigger: trigger) { view, value in
            view.offset(x: value.x).opacity(value.opacity)
        } keyframes: { _ in
            KeyframeTrack(\.x) {
                LinearKeyframe(-d, duration: 0.05)
                LinearKeyframe(d, duration: 0.08)
                LinearKeyframe(-d * 0.7, duration: 0.08)
                LinearKeyframe(d * 0.4, duration: 0.07)
                SpringKeyframe(0, duration: 0.2, spring: .snappy)
            }
            KeyframeTrack(\.opacity) {
                LinearKeyframe(dip, duration: 0.1)
                LinearKeyframe(1, duration: 0.25)
            }
        }
    }
}

struct QScaleXY {
    var x: CGFloat = 1
    var y: CGFloat = 1
}

private struct QSquashModifier<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    let intensity: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let k = reduceMotion ? 0 : intensity
        return content.keyframeAnimator(initialValue: QScaleXY(), trigger: trigger) { view, value in
            view.scaleEffect(x: value.x, y: value.y, anchor: .bottom)
        } keyframes: { _ in
            KeyframeTrack(\.x) {
                CubicKeyframe(1 + 0.2 * k, duration: 0.09)
                CubicKeyframe(1 - 0.08 * k, duration: 0.12)
                SpringKeyframe(1, duration: 0.4, spring: .bouncy)
            }
            KeyframeTrack(\.y) {
                CubicKeyframe(1 - 0.2 * k, duration: 0.09)
                CubicKeyframe(1 + 0.1 * k, duration: 0.12)
                SpringKeyframe(1, duration: 0.4, spring: .bouncy)
            }
        }
    }
}

private struct QJellyModifier<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let k: CGFloat = reduceMotion ? 0 : 1
        return content.keyframeAnimator(initialValue: QScaleXY(), trigger: trigger) { view, value in
            view.scaleEffect(x: value.x, y: value.y)
        } keyframes: { _ in
            KeyframeTrack(\.x) {
                CubicKeyframe(1 + 0.12 * k, duration: 0.1)
                CubicKeyframe(1 - 0.08 * k, duration: 0.1)
                CubicKeyframe(1 + 0.05 * k, duration: 0.1)
                CubicKeyframe(1 - 0.02 * k, duration: 0.1)
                SpringKeyframe(1, duration: 0.3)
            }
            KeyframeTrack(\.y) {
                CubicKeyframe(1 - 0.12 * k, duration: 0.1)
                CubicKeyframe(1 + 0.08 * k, duration: 0.1)
                CubicKeyframe(1 - 0.05 * k, duration: 0.1)
                CubicKeyframe(1 + 0.02 * k, duration: 0.1)
                SpringKeyframe(1, duration: 0.3)
            }
        }
    }
}

struct QStampValue {
    var scale: CGFloat = 1
    var rotation: Double = 0
    var opacity: Double = 1
}

private struct QStampInModifier<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    let haptic: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let startScale: CGFloat = reduceMotion ? 1 : 1.7
        let startRotation: Double = reduceMotion ? 0 : -7
        return content
            .keyframeAnimator(initialValue: QStampValue(), trigger: trigger) { view, value in
                view
                    .scaleEffect(value.scale)
                    .rotationEffect(.degrees(value.rotation))
                    .opacity(value.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    MoveKeyframe(startScale)
                    CubicKeyframe(0.92, duration: 0.14)
                    SpringKeyframe(1, duration: 0.3, spring: .bouncy)
                }
                KeyframeTrack(\.rotation) {
                    MoveKeyframe(startRotation)
                    CubicKeyframe(1.5, duration: 0.14)
                    SpringKeyframe(0, duration: 0.3)
                }
                KeyframeTrack(\.opacity) {
                    MoveKeyframe(0)
                    LinearKeyframe(1, duration: 0.1)
                }
            }
            .onChange(of: trigger) { _, _ in
                guard haptic else { return }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 130_000_000)
                    QHaptics.shared.play(.rigid)
                }
            }
    }
}

private struct QFlipTurnModifier<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let turn: Double = reduceMotion ? 0 : 360
        return content.keyframeAnimator(initialValue: 0.0, trigger: trigger) { view, degrees in
            view.rotation3DEffect(.degrees(degrees), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        } keyframes: { _ in
            KeyframeTrack {
                MoveKeyframe(0)
                SpringKeyframe(turn, duration: 0.7, spring: .smooth)
                MoveKeyframe(0)
            }
        }
    }
}

// MARK: - Two-faced flip

private struct QFlipFace: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool
    let reduceMotion: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let showsBack = angle >= 90
        let rotation = reduceMotion ? 0 : (isBack ? angle - 180 : angle)
        return content
            .rotation3DEffect(.degrees(rotation), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .opacity(isBack == showsBack ? 1 : 0)
    }
}

/// A card with two faces that turns over on the Y axis when `isFlipped` changes.
public struct QFlipCard<Front: View, Back: View>: View {
    private let isFlipped: Bool
    private let front: Front
    private let back: Back
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(isFlipped: Bool, @ViewBuilder front: () -> Front, @ViewBuilder back: () -> Back) {
        self.isFlipped = isFlipped
        self.front = front()
        self.back = back()
    }

    public var body: some View {
        let angle: Double = isFlipped ? 180 : 0
        ZStack {
            front
                .modifier(QFlipFace(angle: angle, isBack: false, reduceMotion: reduceMotion))
                .accessibilityHidden(isFlipped)
            back
                .modifier(QFlipFace(angle: angle, isBack: true, reduceMotion: reduceMotion))
                .accessibilityHidden(!isFlipped)
        }
        .animation(QMotion.reduced(QMotion.heavy, reduceMotion: reduceMotion), value: isFlipped)
    }
}

// MARK: - Gesture physics

private struct QTiltModifier: ViewModifier {
    let maxDegrees: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGSize = .zero

    func body(content: Content) -> some View {
        let limit: CGFloat = 140
        let nx = Double(max(-limit, min(limit, drag.width)) / limit)
        let ny = Double(max(-limit, min(limit, drag.height)) / limit)
        return content
            .rotation3DEffect(.degrees(-ny * maxDegrees), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees(nx * maxDegrees), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .simultaneousGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        guard !reduceMotion else { return }
                        withAnimation(QMotion.snap) { drag = value.translation }
                    }
                    .onEnded { _ in
                        withAnimation(QMotion.bouncy) { drag = .zero }
                    }
            )
    }
}

/// Logarithmic resistance used by rubber-band and magnetic drags.
func qRubberBanded(_ offset: CGFloat, limit: CGFloat) -> CGFloat {
    guard limit > 0 else { return 0 }
    let magnitude = abs(offset)
    let resisted = (1 - 1 / (magnitude * 0.55 / limit + 1)) * limit
    return offset < 0 ? -resisted : resisted
}

private struct QMagneticModifier: ViewModifier {
    let limit: CGFloat
    let axis: Axis?
    let haptic: QHaptic?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset: CGSize = .zero

    func body(content: Content) -> some View {
        content
            .offset(offset)
            .simultaneousGesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        guard !reduceMotion else { return }
                        offset = resisted(value.translation)
                    }
                    .onEnded { _ in
                        guard offset != .zero else { return }
                        withAnimation(QMotion.bouncy) { offset = .zero }
                        if let haptic { QHaptics.shared.play(haptic) }
                    }
            )
    }

    private func resisted(_ translation: CGSize) -> CGSize {
        let x = axis == .vertical ? 0 : qRubberBanded(translation.width, limit: limit)
        let y = axis == .horizontal ? 0 : qRubberBanded(translation.height, limit: limit)
        return CGSize(width: x, height: y)
    }
}

private struct QParallaxModifier: ViewModifier {
    let offset: CGFloat
    let depth: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.offset(y: reduceMotion ? 0 : offset * depth)
    }
}

// MARK: - Public API

public extension View {
    /// Rocking wobble from the base whenever `trigger` changes.
    func qWobble<T: Equatable>(trigger: T, angle: Double = 8) -> some View {
        modifier(QWobbleModifier(trigger: trigger, angle: angle))
    }

    /// Horizontal "no" shake. Under Reduce Motion becomes a brief opacity blink.
    func qShake<T: Equatable>(trigger: T, distance: CGFloat = 12) -> some View {
        modifier(QShakeModifier(trigger: trigger, distance: distance))
    }

    /// Squash and stretch from the bottom, for landings and picks.
    func qSquash<T: Equatable>(trigger: T, intensity: CGFloat = 1) -> some View {
        modifier(QSquashModifier(trigger: trigger, intensity: intensity))
    }

    /// Decaying jelly wobble in both axes.
    func qJelly<T: Equatable>(trigger: T) -> some View {
        modifier(QJellyModifier(trigger: trigger))
    }

    /// Rubber-stamp entrance: oversized and rotated, then slammed down with a rigid haptic.
    func qStampIn<T: Equatable>(trigger: T, haptic: Bool = true) -> some View {
        modifier(QStampInModifier(trigger: trigger, haptic: haptic))
    }

    /// A full turn on the Y axis whenever `trigger` changes; swap content mid-turn for "becomes".
    func qFlip<T: Equatable>(trigger: T) -> some View {
        modifier(QFlipTurnModifier(trigger: trigger))
    }

    /// Drag-driven 3D tilt that springs back on release.
    func qTilt(maxDegrees: Double = 12) -> some View {
        modifier(QTiltModifier(maxDegrees: maxDegrees))
    }

    /// Can be pulled a little in any direction (or one `axis`) and snaps home with a spring.
    func qMagnetic(limit: CGFloat = 40, axis: Axis? = nil, haptic: QHaptic? = .soft) -> some View {
        modifier(QMagneticModifier(limit: limit, axis: axis, haptic: haptic))
    }

    /// Vertical rubber-band drag with strong resistance.
    func qRubberBand(limit: CGFloat = 60) -> some View {
        modifier(QMagneticModifier(limit: limit, axis: .vertical, haptic: nil))
    }

    /// Moves at `depth` times a scroll `offset` supplied by the caller.
    func qParallax(offset: CGFloat, depth: CGFloat = 0.3) -> some View {
        modifier(QParallaxModifier(offset: offset, depth: depth))
    }
}

// MARK: - Typewriter

/// Text that types itself on appear. Layout is reserved for the full string from the start.
public struct QTypewriter: View {
    private let text: String
    private let style: QTextStyle
    private let color: Color?
    private let characterDelay: Double
    private let startDelay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visibleCount = 0

    public init(
        _ text: String,
        style: QTextStyle = .serifItalic,
        color: Color? = nil,
        characterDelay: Double = 0.034,
        startDelay: Double = 0
    ) {
        self.text = text
        self.style = style
        self.color = color
        self.characterDelay = characterDelay
        self.startDelay = startDelay
    }

    public var body: some View {
        let shown = String(text.prefix(visibleCount))
        let hidden = String(text.dropFirst(visibleCount))
        (Text(shown) + Text(hidden).foregroundStyle(Color.clear))
            .qText(style, color: color)
            .accessibilityLabel(text)
            .task(id: text) { @MainActor in
                await type()
            }
    }

    @MainActor
    private func type() async {
        guard !reduceMotion, !text.isEmpty else {
            visibleCount = text.count
            return
        }
        visibleCount = 0
        try? await Task.sleep(nanoseconds: UInt64(max(startDelay, 0) * 1_000_000_000))
        for count in 1...text.count {
            guard !Task.isCancelled else { return }
            visibleCount = count
            try? await Task.sleep(nanoseconds: UInt64(max(characterDelay, 0.005) * 1_000_000_000))
        }
    }
}
