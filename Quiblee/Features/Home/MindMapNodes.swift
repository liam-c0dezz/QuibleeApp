import SwiftUI
import QuibleeCore

/// One node of the sky map: a cloud (a saved reel), a drop (one step of its plan), or the
/// "Make it rain" button under a cloud that is still holding.
///
/// It pops in on arrival (in order), "lands" when it is the reel that was just saved, and
/// squashes when its step is checked. Clouds bob gently; everything is still with Reduce Motion.
@MainActor
struct MindMapNodeView: View {
    let node: MindMapLayout.Node
    let areaTitle: String?
    let isLanding: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false
    @State private var lands = 0

    private static let staggerStep = 0.05
    private static let staggerCap = 14

    var body: some View {
        Button(action: action) {
            face
                .frame(width: node.frame.width, height: node.frame.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.95))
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

    // MARK: Faces

    @ViewBuilder
    private var face: some View {
        switch node.kind {
        case .empty:
            SkyCloudFace(title: "No clouds yet", detail: "Add a reel", isHolding: true, showsLock: false, seed: 0)
        case .reel(let reel, let planned, let done, let total):
            SkyCloudFace(
                title: reel.subject,
                detail: planned ? "\(reel.platform.displayName) \u{00B7} \(done)/\(total)"
                    : "\(reel.platform.displayName), holding",
                isHolding: !planned, showsLock: !planned, seed: node.order
            )
        case .step(let step, _, _, let isDone, let isNext):
            SkyDropFace(
                title: step.title, detail: Self.when(step, isDone: isDone),
                isDone: isDone, isLater: !isDone && !isNext
            )
        case .locked(_, let isLocked):
            SkyRainFace(isLocked: isLocked)
        }
    }

    // MARK: Words

    private var isDoneStep: Bool {
        if case .step(_, _, _, let isDone, _) = node.kind { return isDone }
        return false
    }

    private static func when(_ step: PlanStep, isDone: Bool) -> String {
        if isDone && !step.isHabit { return "Done" }
        if step.isPostponed(on: DayKey.today()) { return "Tomorrow" }
        let time = step.startMinute.map(DayPlanner.clock) ?? step.anchor.title
        return "\(time) \u{00B7} \(DayPlanner.durationLabel(step.durationMinutes))"
    }

    private var accessibilityText: String {
        switch node.kind {
        case .empty:
            return "No clouds yet. Add a reel and it gathers here."
        case .reel(let reel, let planned, let done, let total):
            let names: [String?] = [reel.platform.displayName, planned ? areaTitle : nil]
            let place = names.compactMap { $0 }.joined(separator: ", ")
            let state = planned ? "\(done) of \(total) drops done" : "Holding. No plan yet"
            return "Cloud: \(reel.subject). \(place). \(state)"
        case .step(let step, let index, let isLast, let isDone, _):
            let place = isLast ? "Habit" : "Drop \(index + 1)"
            return "\(isDone ? "Done: " : "")\(place). \(step.title). \(Self.when(step, isDone: isDone))"
        case .locked(_, let isLocked):
            return isLocked ? "Make it rain. Needs a pass" : "Make it rain"
        }
    }

    private var accessibilityHint: String {
        switch node.kind {
        case .empty: return "Adds a reel"
        case .reel: return "Opens this cloud"
        case .step: return "Opens the drop with a timer"
        case .locked: return "Turns this cloud into a plan"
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
