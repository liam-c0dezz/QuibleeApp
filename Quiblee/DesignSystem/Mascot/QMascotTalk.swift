import SwiftUI

/// Where the speech bubble's small pointer sits: on the edge facing Quib.
public enum QBubbleTail: Sendable {
    /// Half-way up the leading edge, for a bubble beside him on his trailing side.
    case leading
    /// Half-way up the trailing edge.
    case trailing
    /// In the middle of the bottom edge, for a bubble above him.
    case down
    case none
}

/// A speech bubble: frosted white with ink text, so it reads on every sky. The text pops in
/// again whenever it changes (it fades with Reduce Motion).
public struct QSpeechBubble: View {
    private let text: String
    private let tail: QBubbleTail
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let radius: CGFloat = 20
    private static let pointerSize: CGFloat = 16
    private static let pointerRadius: CGFloat = 4

    public init(_ text: String, tail: QBubbleTail = .leading) {
        self.text = text
        self.tail = tail
    }

    private var isCentred: Bool { tail == .none || tail == .down }

    public var body: some View {
        Text(text)
            .qText(.bodyStrong, color: QColor.textPrimary)
            .multilineTextAlignment(isCentred ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                    .fill(QGradient.card)
                    .shadow(color: QColor.ink.opacity(0.16), radius: 14, x: 0, y: 8)
            }
            .overlay(alignment: pointerAlignment) {
                if tail != .none { pointer }
            }
            .id(text)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.86, anchor: anchor).combined(with: .opacity))
            .animation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion), value: text)
    }

    /// A small rounded square turned on its corner, half of it outside the bubble's edge.
    private var pointer: some View {
        RoundedRectangle(cornerRadius: Self.pointerRadius, style: .continuous)
            .fill(QGradient.card)
            .frame(width: Self.pointerSize, height: Self.pointerSize)
            .rotationEffect(.degrees(45))
            .alignmentGuide(.leading) { $0[HorizontalAlignment.center] }
            .alignmentGuide(.trailing) { $0[HorizontalAlignment.center] }
            .alignmentGuide(.bottom) { $0[VerticalAlignment.center] }
            .accessibilityHidden(true)
    }

    private var pointerAlignment: Alignment {
        switch tail {
        case .leading: return .leading
        case .trailing: return .trailing
        case .down, .none: return .bottom
        }
    }

    private var anchor: UnitPoint {
        switch tail {
        case .leading: return .leading
        case .trailing: return .trailing
        case .down: return .bottom
        case .none: return .top
        }
    }
}

/// Where Quib stands relative to his speech bubble.
public enum QMascotSide: Sendable {
    /// Beside the bubble, on its leading side.
    case leading
    /// Beside the bubble, on its trailing side.
    case trailing
    /// Above the bubble.
    case top
    /// Under the bubble, which points down at him.
    case bottom
}

/// Quib with a speech bubble: the way he talks during onboarding.
/// He faces the bubble (mirrored when he stands on its trailing side) and is drawn above it,
/// so a move that scales him never slips behind the bubble. Tap him to run `onTap`. To play a move on him alone, without moving the bubble, pass
/// `move` and change `moveTrigger`.
public struct QMascotTalk: View {
    private let text: String
    private let pose: QMascotPose
    private let size: CGFloat
    private let side: QMascotSide
    private let entrance: QMascotMove?
    private let move: QMascotMove?
    private let moveTrigger: Int
    private let onTap: (() -> Void)?

    private static let stackedBubbleWidth: CGFloat = 300

    public init(
        _ text: String,
        pose: QMascotPose = .idle,
        size: CGFloat = 96,
        side: QMascotSide = .leading,
        entrance: QMascotMove? = nil,
        move: QMascotMove? = nil,
        moveTrigger: Int = 0,
        onTap: (() -> Void)? = nil
    ) {
        self.text = text
        self.pose = pose
        self.size = size
        self.side = side
        self.entrance = entrance
        self.move = move
        self.moveTrigger = moveTrigger
        self.onTap = onTap
    }

    public var body: some View {
        Group {
            switch side {
            case .leading:
                HStack(alignment: .center, spacing: 16) {
                    mascot
                    QSpeechBubble(text, tail: .leading)
                    Spacer(minLength: 0)
                }
            case .trailing:
                HStack(alignment: .center, spacing: 16) {
                    Spacer(minLength: 0)
                    QSpeechBubble(text, tail: .trailing)
                    mascot
                }
            case .top:
                VStack(spacing: 14) {
                    mascot
                    QSpeechBubble(text, tail: .none)
                }
                .frame(maxWidth: .infinity)
            case .bottom:
                VStack(spacing: 22) {
                    QSpeechBubble(text, tail: .down)
                        .frame(maxWidth: Self.stackedBubbleWidth)
                    mascot
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Quib says: \(text)")
    }

    /// Quib, turned to face the bubble, and always drawn above it.
    @ViewBuilder
    private var mascot: some View {
        let facing: QMascotFacing = side == .trailing ? .leading : .trailing
        let figure = QMascot(pose: pose, size: size, entrance: entrance, facing: facing)
            .qMascotMove(move, trigger: moveTrigger, unit: size)
        if let onTap {
            Button(action: onTap) { figure }
                .buttonStyle(.plain)
                .accessibilityLabel("Quib, \(pose.accessibilityDescription)")
                .qMascotOnTop()
        } else {
            figure
                .qMascotOnTop()
        }
    }
}

/// A saved reel shown as a soft sky-toned tile with a play mark. Quiblee never shows the video.
public struct QReelTile: View {
    private let tone: Int
    private let cornerRadius: CGFloat
    private let iconSize: CGFloat

    public init(tone: Int = 0, cornerRadius: CGFloat = 16, iconSize: CGFloat = 24) {
        self.tone = tone
        self.cornerRadius = cornerRadius
        self.iconSize = iconSize
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(QGradient.tile(tone))
            .overlay {
                QIconView(.play, size: iconSize)
                    .foregroundStyle(QColor.ink.opacity(0.85))
            }
            .accessibilityHidden(true)
    }
}

/// The default screen background: a clear sky with a few drifting clouds.
public struct QGround: View {
    public init() {}

    public var body: some View {
        QSkyBackground(.clear)
    }
}
