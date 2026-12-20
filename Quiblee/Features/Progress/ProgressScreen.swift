import SwiftUI
import QuibleeCore

/// Progress: what the last seven days really looked like. No mascot.
///
/// In plain logic, every number comes from `AppState.weekProgress` or the person's own plans,
/// and nothing is padded or made up:
/// 1. The day streak, counting up.
/// 2. Steps done, minutes, and reels saved in the last 7 days.
/// 3. "Saved versus done": the person's own estimate from onboarding (only when they gave one,
///    and labelled as theirs) next to the real share of this week's saved reels with at least
///    one finished step.
/// 4. The last 7 days as bars, one per day, rising in.
/// 5. Habits: plans whose one-off steps are all done; their repeating step gets "Did it today".
/// With nothing saved or done yet, the numbers are replaced by one plain empty state.
@MainActor
struct ProgressScreen: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let week = app.weekProgress
        ScrollView {
            VStack(alignment: .leading, spacing: QSpace.l) {
                topRow
                if hasData(week) {
                    streakRow(week.streak)
                        .qAppear(index: 1)
                    statsRow(week)
                } else {
                    emptyState
                }
                SavedVersusDoneCard(estimate: app.motivationRead?.actedPercent, week: week)
                    .qAppear(index: 4)
                if hasData(week) {
                    WeekBarsCard(days: week.days, today: app.today, calendar: app.calendar)
                        .qAppear(index: 5)
                }
                HabitsCard(habits: habits)
                    .qAppear(index: 6)
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, QSpace.l)
            .padding(.bottom, QSpace.xxl)
        }
        .scrollIndicators(.hidden)
        .background(QGround())
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(QRadius.card)
        .presentationBackground(QGradient.ground)
    }

    private func hasData(_ week: WeekProgress) -> Bool {
        week.stepsDone > 0 || week.reelsSaved > 0 || week.streak > 0
    }

    private var topRow: some View {
        HStack {
            Text("Progress").qText(.label, color: QColor.textSecondary)
            Spacer()
            ScreenCircleButton(icon: .xMark, label: "Close") { dismiss() }
        }
    }

    private func streakRow(_ streak: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: QSpace.m) {
            CountUpNumber(target: streak, style: .numeral, color: QColor.bright)
            Text(streak == 1 ? "day in a row" : "days in a row")
                .qText(.bodyStrong, color: QColor.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(streak == 1 ? "1 day in a row" : "\(streak) days in a row")
    }

    private func statsRow(_ week: WeekProgress) -> some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            Text("Last 7 days").qText(.label, color: QColor.textMuted)
            HStack(spacing: 10) {
                ProgressStatTile(value: week.stepsDone, label: "steps done", index: 0)
                ProgressStatTile(value: week.minutesDone, label: "minutes", index: 1)
                ProgressStatTile(value: week.reelsSaved, label: "reels saved", index: 2)
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            Text("Nothing to count yet.")
                .qText(.headline, color: QColor.textPrimary)
            Text("Save a reel and finish one of its steps. Your streak, minutes and days show up here.")
                .qText(.body, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(QSpace.plinth)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab)
        .qAppear(index: 1)
    }

    // MARK: Habits

    /// Plans of active reels whose one-off steps were all done at least once. The habit is the
    /// step marked as one, or else the plan's last step.
    private var habits: [ProgressHabit] {
        let planned = app.visibleReels.filter { $0.status == .planned }
        return planned.compactMap { reel -> ProgressHabit? in
            guard let plan = app.plan(forReel: reel.id) else { return nil }
            let steps = plan.steps.sorted { $0.sort < $1.sort }
            guard let habit = steps.last(where: { $0.isHabit }) ?? steps.last else { return nil }
            let others = steps.filter { $0.id != habit.id && !$0.isHabit }
            guard !others.isEmpty, others.allSatisfy({ !app.doneDays(for: $0).isEmpty }) else { return nil }
            let area = app.area(id: reel.areaId)?.title ?? reel.platform.displayName
            let time = habit.startMinute.map(DayPlanner.clock) ?? habit.anchor.title
            return ProgressHabit(step: habit, detail: "\(area) \u{00B7} \(time)", isDoneToday: app.isDone(habit))
        }
    }
}
