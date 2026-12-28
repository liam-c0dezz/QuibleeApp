import SwiftUI
import QuibleeCore

/// Right after a step is checked: a picture (a rainbow when the whole plan is done, sun and
/// cloud otherwise), "k of n drops", the pips filling in, then the next drop or "Sky cleared."
/// Quib is not here: his short visit happens in the home header once this sheet has closed.
@MainActor
struct StepDonePane: View {
    let reelId: UUID
    let onClose: () -> Void
    let onNext: (UUID) -> Void
    let onProgress: () -> Void

    @Environment(AppState.self) private var app

    private static let artSize: CGFloat = 84

    var body: some View {
        if let plan = app.plan(forReel: reelId) {
            content(plan)
        } else {
            VStack(spacing: QSpace.l) {
                Text("This plan is no longer in your sky.")
                    .qText(.title)
                    .fixedSize(horizontal: false, vertical: true)
                QPillButton("Back to the sky", style: .secondary, haptic: nil, action: onClose)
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
                Text("The last drop repeats daily now. It lives in Climate as a habit.")
                    .qText(.body, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .qAppear(index: 2)
                QPillButton("See my climate", icon: .arrowRight, style: .primary, haptic: nil, action: onProgress)
                    .shineSweep()
                    .qAppear(index: 3)
            } else if let next {
                nextCard(next, plan: plan)
                    .qAppear(index: 2)
                QPillButton("Back to the sky", style: .primary, haptic: nil, action: onClose)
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
            QArtView(finished ? .rainbow : .sunCloud, size: Self.artSize)
            VStack(alignment: .leading, spacing: QSpace.xs) {
                Text("\(done) of \(plan.steps.count) drops")
                    .qText(.label, color: QColor.textSecondary)
                Text(finished ? "Sky cleared." : "Drop done.")
                    .qText(.title)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .qAppear(index: 0)
            QIconView(.checkCircle, size: 26)
                .foregroundStyle(QColor.ink)
                .qPopIn(delay: 0.35)
                .accessibilityHidden(true)
        }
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
