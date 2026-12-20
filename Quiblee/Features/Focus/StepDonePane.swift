import SwiftUI
import QuibleeCore

/// Right after a step is checked: Quib (cheering when the whole plan is done, proud otherwise),
/// "Day N · k of n", the pips filling in, then the next step or "Plan finished."
@MainActor
struct StepDonePane: View {
    let reelId: UUID
    let onClose: () -> Void
    let onNext: (UUID) -> Void
    let onProgress: () -> Void

    @Environment(AppState.self) private var app

    private static let mascotSize: CGFloat = 96

    var body: some View {
        if let plan = app.plan(forReel: reelId) {
            content(plan)
        } else {
            VStack(spacing: QSpace.l) {
                Text("This plan is no longer on your map.")
                    .qText(.title)
                    .fixedSize(horizontal: false, vertical: true)
                QPillButton("Back to the map", style: .secondary, haptic: nil, action: onClose)
            }
        }
    }

    private func content(_ plan: Plan) -> some View {
        let done = FocusProgress.doneCount(plan, in: app)
        let finished = FocusProgress.isFinished(plan, in: app)
        let next = FocusProgress.nextStep(plan, in: app)
        return VStack(alignment: .leading, spacing: QSpace.l) {
            header(plan: plan, done: done, finished: finished)
            FocusPips(total: plan.steps.count, done: done)
                .qAppear(index: 1)
            if finished || next == nil {
                Text("The last step repeats daily now. It lives in Progress as a habit.")
                    .qText(.body, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .qAppear(index: 2)
                QPillButton("See my progress", icon: .arrowRight, style: .primary, haptic: nil, action: onProgress)
                    .shineSweep()
                    .qAppear(index: 3)
            } else if let next {
                nextCard(next, plan: plan)
                    .qAppear(index: 2)
                QPillButton("Back to the map", style: .primary, haptic: nil, action: onClose)
                    .qAppear(index: 3)
                QPillButton("Do the next one now", icon: .arrowRight, style: .quiet, haptic: .navigate) {
                    onNext(next.id)
                }
                .qAppear(index: 4)
            }
        }
    }

    private func header(plan: Plan, done: Int, finished: Bool) -> some View {
        HStack(alignment: .bottom, spacing: QSpace.m) {
            QMascot(
                pose: finished ? .cheer : .proud,
                size: Self.mascotSize,
                entrance: finished ? .spin : .hop
            )
            .qMascotOnTop()
            VStack(alignment: .leading, spacing: QSpace.xs) {
                Text("Day \(max(app.weekProgress.streak, 1)) \u{00B7} \(done) of \(plan.steps.count)")
                    .qText(.label, color: QColor.blueLight)
                Text(finished ? "Plan finished." : "Step done.")
                    .qText(.title)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .qAppear(index: 0)
            QIconView(.checkCircle, size: 26)
                .foregroundStyle(QColor.blueLight)
                .qPopIn(delay: 0.35)
                .accessibilityHidden(true)
        }
        .zIndex(QMascotLayer.top)
    }

    private func nextCard(_ step: PlanStep, plan: Plan) -> some View {
        FocusInsetCard {
            VStack(alignment: .leading, spacing: QSpace.s) {
                Text("Next \u{00B7} \(Self.whenLabel(step, in: app))")
                    .qText(.label, color: QColor.textSecondary)
                Text(step.title)
                    .qText(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private static func whenLabel(_ step: PlanStep, in app: AppState) -> String {
        if step.isHabit { return "Habit, \(step.frequency.label.lowercased())" }
        if step.isPostponed(on: app.today) { return "Tomorrow" }
        if let minute = step.startMinute { return DayPlanner.clock(minute) }
        return step.anchor.title
    }
}
