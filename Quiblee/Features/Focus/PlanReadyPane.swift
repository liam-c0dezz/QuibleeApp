import SwiftUI
import QuibleeCore

/// The first plan has just been written: "It is on your map.", the first step and why, a daily
/// nudge that asks for notification permission only when switched on, and a way to start.
@MainActor
struct PlanReadyPane: View {
    let reelId: UUID
    let onClose: () -> Void
    let onStart: (UUID) -> Void

    @Environment(AppState.self) private var app
    @State private var reminders = ReminderService()
    @State private var nudgeOn = false
    @State private var nudgeNote: String?

    private static let mascotSize: CGFloat = 96

    var body: some View {
        Group {
            if let plan = app.plan(forReel: reelId), let first = plan.steps.sorted(by: { $0.sort < $1.sort }).first {
                content(plan: plan, first: first)
            } else {
                VStack(spacing: QSpace.l) {
                    Text("This plan is no longer on your map.")
                        .qText(.title)
                        .fixedSize(horizontal: false, vertical: true)
                    QPillButton("See the map", style: .secondary, haptic: nil, action: onClose)
                }
            }
        }
        .task { await prepare() }
    }

    private func content(plan: Plan, first: PlanStep) -> some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            HStack(alignment: .bottom, spacing: QSpace.m) {
                VStack(alignment: .leading, spacing: QSpace.xs) {
                    Text("Plan ready \u{00B7} \(plan.steps.count) steps")
                        .qText(.label, color: QColor.blueLight)
                    Text("It is on your map.")
                        .qText(.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .qAppear(index: 0)
                QMascot(pose: .cheer, size: Self.mascotSize, entrance: .spin, facing: .leading)
                    .qMascotOnTop()
            }
            .zIndex(QMascotLayer.top)
            firstStepCard(first)
                .qAppear(index: 1)
            nudgeRow
                .qAppear(index: 2)
            QPillButton("Start step 1 now", icon: .arrowRight, style: .primary, haptic: .navigate) {
                onStart(first.id)
            }
            .shineSweep()
            .qAppear(index: 3)
            QPillButton("See the map", style: .quiet, haptic: nil, action: onClose)
                .qAppear(index: 4)
        }
    }

    private func firstStepCard(_ step: PlanStep) -> some View {
        FocusInsetCard {
            VStack(alignment: .leading, spacing: QSpace.s) {
                Text("First step \u{00B7} \(DayPlanner.durationLabel(step.durationMinutes))")
                    .qText(.label, color: QColor.textSecondary)
                Text(step.title)
                    .qText(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(FocusWhy.line(at: 0))
                    .qText(.caption, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var nudgeRow: some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            Toggle(isOn: nudgeBinding) {
                VStack(alignment: .leading, spacing: QSpace.xxs) {
                    Text("Nudge me daily at \(DayPlanner.clock(nudgeMinute))")
                        .qText(.bodyStrong)
                    Text("One reminder, for the next step only")
                        .qText(.caption, color: QColor.textSecondary)
                }
            }
            .toggleStyle(QToggleStyle())
            .accessibilityLabel("Daily nudge at \(DayPlanner.clock(nudgeMinute))")
            if let nudgeNote {
                Text(nudgeNote)
                    .qText(.caption, color: QColor.bright)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .padding(QSpace.plinthCompact)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(QGradient.card)
                .shadow(color: Color.black.opacity(0.35), radius: 12, x: 0, y: 6)
        }
    }

    /// The person's chosen time of day when onboarding asked for one, otherwise the saved time.
    private var nudgeMinute: Int {
        app.preferredAnchor?.window.lowerBound ?? reminders.dailyMinute
    }

    private var nudgeBinding: Binding<Bool> {
        Binding(
            get: { nudgeOn },
            set: { isOn in
                nudgeOn = isOn
                Task { await setNudge(isOn) }
            }
        )
    }

    // MARK: Work

    private func prepare() async {
        await reminders.refreshPermission()
        nudgeOn = reminders.isDailyOn && reminders.permission == .allowed
    }

    /// Permission is asked here, the first time the switch is turned on, and never before.
    private func setNudge(_ isOn: Bool) async {
        let steps = app.agenda.count
        if isOn, reminders.dailyMinute != nudgeMinute {
            await reminders.setDailyMinute(nudgeMinute, stepsToday: steps)
        }
        await reminders.setDaily(isOn, stepsToday: steps)
        if isOn && !reminders.isDailyOn {
            nudgeOn = false
            nudgeNote = "Notifications are off for Quiblee. Turn them on in the iPhone Settings app."
            QHaptics.shared.play(.warning)
        } else {
            nudgeNote = nil
        }
    }
}
