import SwiftUI
import QuibleeCore

/// One step, up close: where it sits in the plan, why it is there, a timer, Done, and three
/// small ways out ("Make it smaller", "Not today", the original reel).
@MainActor
struct StepFocusPane: View {
    let stepId: UUID
    let onClose: () -> Void
    let onDone: (UUID) -> Void

    @Environment(AppState.self) private var app
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isUp = false
    @State private var shrinks = 0

    var body: some View {
        if let context = FocusStepContext.find(stepId: stepId, in: app) {
            content(context)
        } else {
            missing
        }
    }

    private func content(_ context: FocusStepContext) -> some View {
        let isDone = FocusProgress.isDone(context.step, in: app)
        return VStack(alignment: .leading, spacing: QSpace.l) {
            HStack(alignment: .center) {
                Text(context.kicker)
                    .qText(.label, color: QColor.textSecondary)
                Spacer(minLength: QSpace.s)
                FocusCloseButton(action: onClose)
            }
            .qAppear(index: 0)
            VStack(alignment: .leading, spacing: QSpace.s) {
                Text(context.step.title)
                    .qText(.title)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                    .qSquash(trigger: shrinks, intensity: 0.5)
                    .accessibilityAddTraits(.isHeader)
                Text(context.why)
                    .qText(.body, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .qAppear(index: 1)
            FocusTimerCard(minutes: context.step.durationMinutes, isUp: $isUp)
                .id(context.step.durationMinutes)
                .qAppear(index: 2)
            doneButton(context, isDone: isDone)
                .qAppear(index: 3)
            actions(context, isDone: isDone)
                .qAppear(index: 4)
        }
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: context.step.title)
    }

    private func doneButton(_ context: FocusStepContext, isDone: Bool) -> some View {
        QPillButton(isDone ? "Done today" : "Done", icon: .check, style: .primary, haptic: nil) {
            complete(context)
        }
        .shineSweep(active: isUp && !isDone)
        .accessibilityHint(isDone ? "Already done today. Shows what is next." : "Checks this drop off")
    }

    private func actions(_ context: FocusStepContext, isDone: Bool) -> some View {
        HStack(spacing: QSpace.s) {
            if !isDone && context.step.durationMinutes > 1 {
                FocusSmallAction(title: "Make it smaller", haptic: .select) { shrink(context) }
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
            if !isDone {
                FocusSmallAction(title: "Not today", haptic: nil) { postpone(context) }
            }
            if let url = context.reel.flatMap({ URL(string: $0.url) }) {
                FocusSmallAction(title: "Reel", icon: .play, haptic: .navigate) { openURL(url) }
                    .accessibilityLabel("Open the original reel")
            }
        }
    }

    private var missing: some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            HStack {
                Spacer()
                FocusCloseButton(action: onClose)
            }
            Text("This drop is no longer in your plan.")
                .qText(.title)
                .fixedSize(horizontal: false, vertical: true)
            QPillButton("Back to the sky", style: .secondary, haptic: nil, action: onClose)
        }
    }

    // MARK: Actions

    private func complete(_ context: FocusStepContext) {
        let checked = app.completeStep(context.step)
        if checked {
            let finished = app.plan(forReel: context.plan.reelId).map { FocusProgress.isFinished($0, in: app) } ?? false
            QHaptics.shared.play(finished ? .celebrate : .stepDone)
        } else {
            QHaptics.shared.play(.navigate)
        }
        onDone(context.plan.reelId)
    }

    private func shrink(_ context: FocusStepContext) {
        qWithAnimation(QMotion.bouncy, reduceMotion: reduceMotion) {
            _ = app.shrinkStep(context.step)
            isUp = false
            shrinks += 1
        }
    }

    private func postpone(_ context: FocusStepContext) {
        app.postponeStepToTomorrow(context.step)
        app.toast = "Moved to tomorrow."
        onClose()
    }
}

/// The round close button at the top of each focus pane.
struct FocusCloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            QIconView(.xMark, size: 20)
                .foregroundStyle(QColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(QGradient.card))
                .contentShape(Circle())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.9))
        .accessibilityLabel("Close")
    }
}
