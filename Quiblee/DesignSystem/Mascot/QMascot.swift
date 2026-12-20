import SwiftUI

/// Quib, the blue Quiblee character, drawn from one whole high-definition picture per pose.
///
/// What he does:
/// - changing `pose` crossfades to the new picture and gives a quick squash;
/// - while he waits he only floats gently up and down;
/// - `entrance` plays once when he appears; other moves play once through
///   `.qMascotMove(_:trigger:unit:)`, each time something the person did changes the trigger.
///
/// He sits above his siblings (`QMascotLayer.top`) and is hidden from VoiceOver: he is
/// decoration. Wrap him in a `Button` with its own label when he is tappable.
///
/// - `size`: his width in points. The artwork is square, so he is as tall as he is wide.
/// - `entrance`: a move he plays once when he appears.
/// - `lookAt`: a point in his own coordinate space (origin top-leading). He leans toward it.
/// - `facing`: the artwork faces the trailing side; pass `.leading` when he stands on the
///   trailing side of what he talks about, so he faces inward.
public struct QMascot: View {
    /// Height of the artwork for each point of width.
    public static let aspect: CGFloat = 1

    private let pose: QMascotPose
    private let size: CGFloat
    private let entrance: QMascotMove?
    private let lookAt: CGPoint?
    private let facing: QMascotFacing
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.qMascotNamespace) private var namespace
    @State private var entranceCount = 0
    @State private var poseChanges = 0

    private static let crossfade = 0.38
    private static let reducedCrossfade = 0.15
    private static let maxLean = 9.0

    public init(
        pose: QMascotPose = .idle,
        size: CGFloat = 160,
        entrance: QMascotMove? = nil,
        lookAt: CGPoint? = nil,
        facing: QMascotFacing = .trailing
    ) {
        self.pose = pose
        self.size = max(size, 24)
        self.entrance = entrance
        self.lookAt = lookAt
        self.facing = facing
    }

    public init(mood: QMascotMood, size: CGFloat = 160, lookAt: CGPoint? = nil) {
        self.init(pose: mood.pose, size: size, entrance: nil, lookAt: lookAt)
    }

    public var body: some View {
        art
            .qMascotMove(.squash, trigger: poseChanges, unit: size)
            .modifier(QMascotFloat(unit: size))
            .rotationEffect(.degrees(lean), anchor: UnitPoint(x: 0.5, y: 0.9))
            .animation(QMotion.reduced(QMotion.settle, reduceMotion: reduceMotion), value: lean)
            .frame(width: size, height: size * Self.aspect)
            .qMascotMove(entrance, trigger: entranceCount, unit: size)
            .modifier(QMascotFlight(namespace: namespace))
            .zIndex(QMascotLayer.top)
            .onAppear {
                if entrance != nil { entranceCount += 1 }
            }
            .onChange(of: pose.artName) { _, _ in
                poseChanges += 1
            }
            .accessibilityHidden(true)
    }

    /// The current picture. A new picture fades in over the old one.
    private var art: some View {
        ZStack {
            Image(pose.artName)
                .resizable()
                .interpolation(.high)
                .antialiased(true)
                .scaledToFit()
                .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                .id(pose.artName)
                .transition(.opacity)
        }
        .animation(
            .easeInOut(duration: reduceMotion ? Self.reducedCrossfade : Self.crossfade),
            value: pose.artName
        )
    }

    private var isMirrored: Bool {
        (facing == .leading) != (layoutDirection == .rightToLeft)
    }

    /// How far he leans toward what he is watching, in degrees.
    private var lean: Double {
        guard let lookAt, !reduceMotion else { return 0 }
        let offset = Double((lookAt.x - size / 2) / max(size, 1))
        return min(max(offset, -1), 1) * Self.maxLean
    }
}

/// The only motion Quib makes on his own: a slow, gentle float. Still with Reduce Motion.
private struct QMascotFloat: ViewModifier {
    let unit: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let period = 3.6
    private static let rise: CGFloat = 0.035

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            let height = unit * Self.rise
            content.phaseAnimator([false, true]) { view, isUp in
                view.offset(y: isUp ? -height : 0)
            } animation: { _ in
                .easeInOut(duration: Self.period / 2)
            }
        }
    }
}
