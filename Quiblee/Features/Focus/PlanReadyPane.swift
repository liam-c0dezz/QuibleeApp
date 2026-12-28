import SwiftUI
import QuibleeCore

/// The first plan has just been written: "It is raining.", the first drop and why, a daily
/// nudge that asks for notification permission only when switched on, and a way to start.
/// The picture is the umbrella; Quib is not on this sheet.
@MainActor
struct PlanReadyPane: View {
    let reelId: UUID
    let onClose: () -> Void
    let onStart: (UUID) -> Void

    @Environment(AppState.self) private var app
    @State private var reminders = ReminderService()
    @State private var nudgeOn = false
    @State private var nudgeNote: String?

    private static let artSize: CGFloat = 84

    var body: some View {
        Group {
            if let plan = app.plan(forReel: reelId), let first = plan.steps.sorted(by: { $0.sort < $1.sort }).first {
                content(plan: plan, first: first)
            } else {
                VStack(spacing: QSpace.l) {
                    Text("This plan is no longer in your sky.")
                        .qText(.title)
                        .fixedSize(horizontal: false, vertical: true)
                    QPillButton("See the sky", style: .secondary, haptic: nil, action: onClose)
                }
            }
        }
        .task { await prepare() }
    }

    private func content(plan: Plan, first: PlanStep) -> some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            HStack(alignment: .bottom, spacing: QSpace.m) {
                VStack(alignment: .leading, spacing: QSpace.xs) {
                    Text("Plan ready \u{00B7} \(plan.steps.count) drops")
                        .qText(.label, color: QColor.textSecondary)
                    Text("It is raining.")
                        .qText(.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .qAppear(index: 0)
                QArtView(.umbrella, size: Self.artSize)
            }
            firstStepCard(first)
                .qAppear(index: 1)
            nudgeRow
                .qAppear(index: 2)
            QPillButton("Start drop 1 now", icon: .arrowRight, style: .primary, haptic: .navigate) {
                onStart(first.id)
            }
            .shineSweep()
            .qAppear(index: 3)
            QPillButton("See the sky", style: .quiet, haptic: nil, action: onClose)
                .qAppear(index: 4)
        }
    }

    private func firstStepCard(_ step: PlanStep) -> some View {
        FocusInsetCard {
            VStack(alignment: .leading, spacing: QSpace.s) {
                Text("First drop \u{00B7} \(DayPlanner.durationLabel(step.durationMinutes))")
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
                    Text("One forecast a day, for the next drop only")
                        .qText(.caption, color: QColor.textSecondary)
                }
            }
            .toggleStyle(QToggleStyle())
            .accessibilityLabel("Daily nudge at \(DayPlanner.clock(nudgeMinute))")
            if let nudgeNote {
                Text(nudgeNote)
                    .qText(.caption, color: QColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .padding(QSpace.plinthCompact)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(QGradient.card)
                .shadow(color: QColor.ink.opacity(0.16), radius: 12, x: 0, y: 6)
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
