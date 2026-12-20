import SwiftUI

/// One step of a move. Offsets are in mascot widths, so a move looks the same at any size.
struct QMascotMovePhase: Equatable {
    var scaleX: CGFloat = 1
    var scaleY: CGFloat = 1
    var rotation: Double = 0
    var x: CGFloat = 0
    var y: CGFloat = 0
    var opacity: Double = 1
    /// Seconds to reach this step from the one before.
    var duration: Double = 0.3
    var bounce: Double = 0

    static let rest = QMascotMovePhase()
}

/// A short one-off move: how Quib arrives on a screen, or a little antic while he waits.
public enum QMascotMove: String, CaseIterable, Sendable {
    /// Spins in from a dot.
    case zoom
    /// Falls from above and squashes on landing.
    case drop
    /// One full turn.
    case spin
    /// Leans in from the leading edge, pauses, then steps in.
    case peekLeading
    /// Leans in from the trailing edge, pauses, then steps in.
    case peekTrailing
    /// Comes right up close, then steps back.
    case near
    /// Flips over in the air.
    case flip
    /// Arrives tiny, then pops to full size.
    case tiny
    /// Flies a small loop over his spot.
    case loop
    /// A single hop.
    case hop
    /// Looks one way, then the other.
    case look
    /// Puffs up and settles.
    case puff
    /// A quick squash and stretch. `QMascot` plays it by itself when his pose changes.
    case squash
    /// Two small dips: "yes, got it". For a confirmed answer or a saved choice.
    case nod
    /// Leans toward the leading side and holds a moment, as if pointing at something there.
    case leanLeading
    /// Leans toward the trailing side and holds a moment.
    case leanTrailing
    /// A bigger burst: crouch, jump up with a wiggle, land. For a finished plan or day.
    case celebrate
    /// A small wobble as he comes to rest, after a landing or a drag.
    case settle

    /// Moves he may make without being asked. Empty on purpose: he never loops a move on his
    /// own. Every move is an entrance or an answer to something the person did. Kept so
    /// existing callers still compile; `randomElement()` on it returns nil.
    public static let antics: [QMascotMove] = []

    /// The steps, starting and ending at rest. The first step after rest is where the move
    /// begins, so it is reached almost instantly.
    var phases: [QMascotMovePhase] {
        let jump = 0.001
        let settle = QMascotMovePhase(duration: 0.46, bounce: 0.2)
        switch self {
        case .zoom:
            return [
                settle,
                QMascotMovePhase(scaleX: 0.05, scaleY: 0.05, rotation: -40, opacity: 0, duration: jump),
                QMascotMovePhase(scaleX: 1.099, scaleY: 1.099, rotation: 4.8, duration: 0.69, bounce: 0.2)
            ]
        case .drop:
            return [
                settle,
                QMascotMovePhase(scaleX: 0.89, scaleY: 1.137, y: -2.6, duration: jump),
                QMascotMovePhase(scaleX: 1.137, scaleY: 0.846, duration: 0.517),
                QMascotMovePhase(scaleX: 0.967, scaleY: 1.044, y: -0.14, duration: 0.24)
            ]
        case .spin:
            return [
                QMascotMovePhase(duration: 0.862, bounce: 0.2),
                QMascotMovePhase(scaleX: 0.78, scaleY: 0.78, rotation: -360, duration: jump)
            ]
        case .peekLeading:
            return [
                settle,
                QMascotMovePhase(rotation: -24, x: -1.9, duration: jump),
                QMascotMovePhase(rotation: 10.8, x: -0.5, duration: 0.46, bounce: 0.2),
                QMascotMovePhase(rotation: 10.8, x: -0.5, duration: 0.287)
            ]
        case .peekTrailing:
            return [
                settle,
                QMascotMovePhase(rotation: 24, x: 1.9, duration: jump),
                QMascotMovePhase(rotation: -10.8, x: 0.5, duration: 0.46, bounce: 0.2),
                QMascotMovePhase(rotation: -10.8, x: 0.5, duration: 0.287)
            ]
        case .near:
            return [
                QMascotMovePhase(duration: 0.517, bounce: 0.2),
                QMascotMovePhase(scaleX: 0.3, scaleY: 0.3, duration: jump),
                QMascotMovePhase(scaleX: 1.5, scaleY: 1.5, y: 0.098, duration: 0.517, bounce: 0.2),
                QMascotMovePhase(scaleX: 1.5, scaleY: 1.5, rotation: -3.6, y: 0.098, duration: 0.345)
            ]
        case .flip:
            return [
                settle,
                QMascotMovePhase(scaleX: -1, y: -0.175, duration: jump),
                QMascotMovePhase(scaleX: 0.1, y: -0.294, duration: 0.345)
            ]
        case .tiny:
            return [
                settle,
                QMascotMovePhase(scaleX: 0.2, scaleY: 0.2, y: -1.2, duration: jump),
                QMascotMovePhase(scaleX: 0.2, scaleY: 0.2, duration: 0.517),
                QMascotMovePhase(scaleX: 1.11, scaleY: 1.11, duration: 0.345, bounce: 0.2)
            ]
        case .loop:
            return [
                QMascotMovePhase(duration: 0.46, bounce: 0.2),
                QMascotMovePhase(scaleX: 0.89, scaleY: 0.89, rotation: -10.8, x: -0.4, y: -0.175, duration: 0.345),
                QMascotMovePhase(scaleX: 0.807, scaleY: 0.807, y: -0.385, duration: 0.402),
                QMascotMovePhase(scaleX: 0.89, scaleY: 0.89, rotation: 10.8, x: 0.4, y: -0.175, duration: 0.402)
            ]
        case .hop:
            return [
                QMascotMovePhase(duration: 0.345, bounce: 0.2),
                QMascotMovePhase(scaleX: 1.066, scaleY: 0.923, y: 0.028, duration: 0.24),
                QMascotMovePhase(scaleX: 0.967, scaleY: 1.055, y: -0.154, duration: 0.253)
            ]
        case .look:
            return [
                QMascotMovePhase(duration: 0.345),
                QMascotMovePhase(rotation: -8.4, x: -0.06, duration: 0.345),
                QMascotMovePhase(rotation: -8.4, x: -0.06, duration: 0.287),
                QMascotMovePhase(rotation: 8.4, x: 0.06, duration: 0.402),
                QMascotMovePhase(rotation: 8.4, x: 0.06, duration: 0.287)
            ]
        case .puff:
            return [
                QMascotMovePhase(duration: 0.46, bounce: 0.2),
                QMascotMovePhase(scaleX: 1.193, scaleY: 1.193, duration: 0.402, bounce: 0.2),
                QMascotMovePhase(scaleX: 1.193, scaleY: 1.193, duration: 0.24)
            ]
        case .squash, .nod, .leanLeading, .leanTrailing, .celebrate, .settle:
            return QMascotMove.gesturePhases(for: self)
        }
    }

    /// The newer, smaller moves: each one is only scale, tilt and a short shift of the whole
    /// picture, so they read as one body moving.
    private static func gesturePhases(for move: QMascotMove) -> [QMascotMovePhase] {
        switch move {
        case .squash:
            return [
                QMascotMovePhase(duration: 0.402, bounce: 0.2),
                QMascotMovePhase(scaleX: 1.055, scaleY: 0.945, duration: 0.24),
                QMascotMovePhase(scaleX: 0.978, scaleY: 1.028, duration: 0.24)
            ]
        case .nod:
            return [
                QMascotMovePhase(duration: 0.345, bounce: 0.2),
                QMascotMovePhase(scaleX: 1.022, scaleY: 0.967, y: 0.021, duration: 0.24),
                QMascotMovePhase(duration: 0.24),
                QMascotMovePhase(scaleX: 1.022, scaleY: 0.967, y: 0.021, duration: 0.24)
            ]
        case .leanLeading, .leanTrailing:
            let side: Double = move == .leanLeading ? -1 : 1
            return [
                QMascotMovePhase(duration: 0.517, bounce: 0.2),
                QMascotMovePhase(rotation: 10 * side, x: 0.08 * side, duration: 0.345, bounce: 0.2),
                QMascotMovePhase(rotation: 10 * side, x: 0.08 * side, duration: 0.69)
            ]
        case .celebrate:
            return [
                QMascotMovePhase(duration: 0.517, bounce: 0.2),
                QMascotMovePhase(scaleX: 1.066, scaleY: 0.923, y: 0.021, duration: 0.24),
                QMascotMovePhase(scaleX: 1.088, scaleY: 1.088, rotation: -4.8, y: -0.126, duration: 0.24),
                QMascotMovePhase(scaleX: 1.088, scaleY: 1.088, rotation: 4.8, y: -0.126, duration: 0.24),
                QMascotMovePhase(scaleX: 1.033, scaleY: 1.033, duration: 0.24)
            ]
        default:
            return [
                QMascotMovePhase(duration: 0.46, bounce: 0.2),
                QMascotMovePhase(scaleX: 1.066, scaleY: 0.934, duration: 0.24),
                QMascotMovePhase(scaleX: 0.984, scaleY: 1.022, rotation: -1.2, duration: 0.24),
                QMascotMovePhase(scaleX: 1.011, scaleY: 0.994, rotation: 0.9, duration: 0.24)
            ]
        }
    }
}

/// Plays a move each time `trigger` changes. With Reduce Motion on it does nothing.
private struct QMascotMoveModifier<Trigger: Equatable>: ViewModifier {
    let move: QMascotMove?
    let trigger: Trigger
    let unit: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let phases = reduceMotion ? [QMascotMovePhase.rest] : (move?.phases ?? [QMascotMovePhase.rest])
        let width = unit
        return content.phaseAnimator(phases, trigger: trigger) { view, phase in
            view
                .scaleEffect(x: phase.scaleX, y: phase.scaleY, anchor: .bottom)
                .rotationEffect(.degrees(phase.rotation), anchor: UnitPoint(x: 0.5, y: 0.85))
                .offset(x: phase.x * width, y: phase.y * width)
                .opacity(phase.opacity)
        } animation: { phase in
            Animation.spring(duration: phase.duration, bounce: phase.bounce)
        }
    }
}

public extension View {
    /// Plays `move` on this view each time `trigger` changes. `unit` is the mascot's width.
    func qMascotMove<Trigger: Equatable>(_ move: QMascotMove?, trigger: Trigger, unit: CGFloat) -> some View {
        modifier(QMascotMoveModifier(move: move, trigger: trigger, unit: unit))
    }
}

private struct QMascotNamespaceKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

public extension EnvironmentValues {
    /// When a flow sets this, every `QMascot` inside it is treated as the same character, so
    /// he flies from his spot on one screen to his spot on the next.
    var qMascotNamespace: Namespace.ID? {
        get { self[QMascotNamespaceKey.self] }
        set { self[QMascotNamespaceKey.self] = newValue }
    }
}

struct QMascotFlight: ViewModifier {
    let namespace: Namespace.ID?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let namespace {
            content.matchedGeometryEffect(id: "quib", in: namespace)
        } else {
            content
        }
    }
}
