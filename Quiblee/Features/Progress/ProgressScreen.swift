import SwiftUI
import QuibleeCore

/// Climate: what the last seven days of sky really looked like. No mascot, and no streak.
///
/// In plain logic, every number comes from `AppState.weekProgress` or the person's own plans,
/// and nothing is padded or made up:
/// 1. "Your week of skies.": one small sky per day. Clear for a day with a step done, rain
///    for today while drops are still due, fog for a day with no record. A foggy day resets
///    nothing; the count under the headline is simply how many of the 7 days were clear.
/// 2. Drops done, minutes, and clouds (reels) saved in the last 7 days.
/// 3. "Saved versus done": the person's own estimate from onboarding (only when they gave one,
///    and labelled as theirs) next to the real share of this week's saved reels with at least
///    one finished step.
/// 4. Habits: plans whose one-off steps are all done; their repeating step gets "Did it today".
/// With nothing saved or done yet, the numbers are replaced by one plain empty state.
/// The screen sits on a dusk sky, so text placed straight on it is white.
@MainActor
struct ProgressScreen: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    private static let sky = QSky.dusk

    var body: some View {
        let week = app.weekProgress
        ScrollView {
            VStack(alignment: .leading, spacing: QSpace.l) {
                topRow
                headline(week)
                    .qAppear(index: 1)
                if hasData(week) {
                    WeekSkiesCard(
                        days: week.days, today: app.today, calendar: app.calendar,
                        dropsDueToday: app.agenda.filter { !$0.isDone }.count
                    )
                    .qAppear(index: 2)
                    statsRow(week)
                } else {
                    emptyState
                }
                SavedVersusDoneCard(estimate: app.motivationRead?.actedPercent, week: week)
                    .qAppear(index: 5)
                HabitsCard(habits: habits)
                    .qAppear(index: 6)
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, QSpace.l)
            .padding(.bottom, QSpace.xxl)
        }
        .scrollIndicators(.hidden)
        .qSky(Self.sky, clouds: 3)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(QRadius.card)
        .presentationBackground(Self.sky.gradient)
    }

    private func hasData(_ week: WeekProgress) -> Bool {
        week.stepsDone > 0 || week.reelsSaved > 0 || week.streak > 0
    }

    private var topRow: some View {
        HStack {
            Text("Climate").qText(.label, color: Self.sky.onSky.opacity(0.85))
            Spacer()
            ScreenCircleButton(icon: .xMark, label: "Close") { dismiss() }
        }
    }

    /// The headline and, under it, how many of the last 7 days had a step done.
    private func headline(_ week: WeekProgress) -> some View {
        let clearDays = week.days.filter(\.showedUp).count
        return VStack(alignment: .leading, spacing: QSpace.xs) {
            Text("Your week of skies.")
                .qText(.title, color: Self.sky.onSky)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if hasData(week) {
                Text(clearDays == 1 ? "1 clear day in the last 7." : "\(clearDays) clear days in the last 7.")
                    .qText(.bodyStrong, color: Self.sky.onSky.opacity(0.85))
            }
        }
    }

    private func statsRow(_ week: WeekProgress) -> some View {
        HStack(spacing: 10) {
            ProgressStatTile(value: week.stepsDone, label: "drops done", index: 0)
            ProgressStatTile(value: week.minutesDone, label: "minutes", index: 1)
            ProgressStatTile(value: week.reelsSaved, label: "clouds saved", index: 2)
        }
    }

    private var emptyState: some View {
        VStack(spacing: QSpace.m) {
            QArtView(.sunCloud, size: 110)
            Text("No weather yet.")
                .qText(.headline, color: QColor.textPrimary)
            Text("Save a reel and finish one of its drops. Your clear days and minutes show up here.")
                .qText(.body, color: QColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(QSpace.plinth)
        .frame(maxWidth: .infinity)
        .qSlabBackground(.slab)
        .qAppear(index: 2)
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
