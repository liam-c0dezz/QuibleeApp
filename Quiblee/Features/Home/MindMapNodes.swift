import SwiftUI
import QuibleeCore

/// One node of the map. It pops in on arrival (in order), "lands" when it is the reel that was
/// just saved, squashes when its step is checked, and the dashed "Turn this into a plan" node
/// pulses its outline.
@MainActor
struct MindMapNodeView: View {
    let node: MindMapLayout.Node
    let areaTitle: String?
    let isLanding: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false
    @State private var lands = 0

    private static let radius: CGFloat = 18
    private static let staggerStep = 0.05
    private static let staggerCap = 14

    var body: some View {
        Button(action: action) {
            label
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(width: node.frame.width, height: node.frame.height, alignment: .topLeading)
                .background { surface }
                .contentShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.95))
        .disabled(isStart)
        .scaleEffect(arrived || reduceMotion ? 1 : 0.6)
        .opacity(arrived ? 1 : 0)
        .keyframeAnimator(initialValue: LandingPose(), trigger: lands) { view, pose in
            view
                .offset(y: pose.lift)
                .scaleEffect(x: pose.scaleX, y: pose.scaleY, anchor: .bottom)
        } keyframes: { _ in
            KeyframeTrack(\.lift) {
                CubicKeyframe(-60, duration: 0.01)
                SpringKeyframe(6, duration: 0.45, spring: .bouncy)
                SpringKeyframe(0, duration: 0.35, spring: .smooth)
            }
            KeyframeTrack(\.scaleX) {
                CubicKeyframe(0.7, duration: 0.01)
                SpringKeyframe(1.06, duration: 0.45, spring: .bouncy)
                SpringKeyframe(1, duration: 0.35, spring: .smooth)
            }
            KeyframeTrack(\.scaleY) {
                CubicKeyframe(0.7, duration: 0.01)
                SpringKeyframe(0.94, duration: 0.45, spring: .bouncy)
                SpringKeyframe(1, duration: 0.35, spring: .smooth)
            }
        }
        .qSquash(trigger: isDoneStep, intensity: 0.6)
        .position(x: node.frame.midX, y: node.frame.midY)
        .onAppear(perform: arrive)
        .onChange(of: isLanding) { _, landing in
            if landing && !reduceMotion { lands += 1 }
        }
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(accessibilityHint)
    }

    // MARK: Content

    @ViewBuilder
    private var label: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if case .locked(_, true) = node.kind {
                    QIconView(.lockClosed, size: 12)
                        .accessibilityHidden(true)
                }
                Text(kicker)
                    .lineLimit(1)
            }
            .qText(.label, color: kickerColor)
            Text(title)
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(textColor)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(detail)
                .qText(.label, color: textColor.opacity(0.65))
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    @ViewBuilder
    private var surface: some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        switch node.kind {
        case .start:
            shape.fill(QGradient.blue).shadow(color: Color.black.opacity(0.4), radius: 12, x: 0, y: 6)
        case .reel:
            shape.fill(QGradient.white).shadow(color: Color.black.opacity(0.4), radius: 12, x: 0, y: 6)
        case .step(_, _, _, let isDone):
            shape.fill(isDone ? QGradient.bright : QGradient.card)
                .shadow(color: Color.black.opacity(0.4), radius: 12, x: 0, y: 6)
        case .locked, .empty:
            shape.fill(QColor.slab.opacity(0.7))
                .overlay { DashedOutline(radius: Self.radius) }
        }
    }

    // MARK: Words

    private var isStart: Bool {
        if case .start = node.kind { return true }
        return false
    }

    private var isDoneStep: Bool {
        if case .step(_, _, _, let isDone) = node.kind { return isDone }
        return false
    }

    private var kicker: String {
        switch node.kind {
        case .start: return "Start"
        case .empty: return "Empty"
        case .reel(let reel, let planned, _, _):
            let platform = reel.platform.displayName
            guard planned, let areaTitle else { return platform }
            return "\(platform) \u{00B7} \(areaTitle)"
        case .step(_, let index, let isLast, _): return isLast ? "Habit" : "Step \(index + 1)"
        case .locked(_, let isLocked): return isLocked ? "Plan locked" : "No plan yet"
        }
    }

    private var title: String {
        switch node.kind {
        case .start: return "Reels you send"
        case .empty: return "Send a reel"
        case .reel(let reel, _, _, _): return reel.subject
        case .step(let step, _, _, _): return step.title
        case .locked: return "Turn this into a plan"
        }
    }

    private var detail: String {
        switch node.kind {
        case .start(let count): return "\(count) so far"
        case .empty: return "It lands here"
        case .reel(_, let planned, let done, let total):
            return planned ? "\(done) of \(total) done" : "Saved \u{00B7} no plan yet"
        case .step(let step, _, _, let isDone): return Self.when(step, isDone: isDone)
        case .locked(_, let isLocked): return isLocked ? "Tap to unlock" : "Tap to start"
        }
    }

    private static func when(_ step: PlanStep, isDone: Bool) -> String {
        if isDone && !step.isHabit { return "Done" }
        if step.isPostponed(on: DayKey.today()) { return "Tomorrow" }
        let time = step.startMinute.map(DayPlanner.clock) ?? step.anchor.title
        return "\(time) \u{00B7} \(DayPlanner.durationLabel(step.durationMinutes))"
    }

    private var textColor: Color {
        switch node.kind {
        case .start, .reel: return QColor.ink
        case .step(_, _, _, let isDone): return isDone ? QColor.ink : QColor.textPrimary
        case .locked, .empty: return QColor.textPrimary
        }
    }

    private var kickerColor: Color {
        switch node.kind {
        case .start: return QColor.ink.opacity(0.7)
        case .reel: return QColor.blueDeep
        case .step(_, _, _, let isDone): return isDone ? QColor.ink.opacity(0.7) : QColor.textSecondary
        case .locked: return QColor.textPrimary
        case .empty: return QColor.textSecondary
        }
    }

    private var accessibilityText: String {
        switch node.kind {
        case .step(_, _, _, let isDone): return "\(isDone ? "Done: " : "")\(kicker). \(title). \(detail)"
        default: return "\(kicker). \(title). \(detail)"
        }
    }

    private var accessibilityHint: String {
        switch node.kind {
        case .start: return ""
        case .empty: return "Adds a reel"
        case .reel: return "Opens the plan"
        case .step: return "Opens the step with a timer"
        case .locked: return "Asks for a plan"
        }
    }

    // MARK: Motion

    private func arrive() {
        if isLanding && !reduceMotion {
            arrived = true
            lands += 1
            return
        }
        let delay = Double(min(node.order, Self.staggerCap)) * Self.staggerStep
        withAnimation(QMotion.reduced(QMotion.bouncy.delay(delay), reduceMotion: reduceMotion)) {
            arrived = true
        }
    }
}

/// Values the landing keyframes move.
struct LandingPose {
    var lift: CGFloat = 0
    var scaleX: CGFloat = 1
    var scaleY: CGFloat = 1
}

/// The dashed outline of a node still waiting for something. It pulses between gray and the
/// gray-blue so the eye finds it.
private struct DashedOutline: View {
    let radius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            .foregroundStyle(QColor.textMuted)
            .phaseAnimator([false, true]) { view, lit in
                view.overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                        .foregroundStyle(QColor.blueLight)
                        .opacity(lit && !reduceMotion ? 1 : 0)
                }
            } animation: { _ in
                Animation.easeInOut(duration: 1.2)
            }
    }
}
