import SwiftUI
import QuibleeCore

/// One habit row on the Progress screen.
struct ProgressHabit: Identifiable {
    let step: PlanStep
    let detail: String
    let isDoneToday: Bool

    var id: UUID { step.id }
}

/// A small card with one number that counts up, and what it counts.
struct ProgressStatTile: View {
    let value: Int
    let label: String
    let index: Int

    private static let countDelay = 0.08

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.xs) {
            CountUpNumber(
                target: value, style: .title, color: QColor.textPrimary, delay: Double(index) * Self.countDelay
            )
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Text(label)
                .qText(.caption, color: QColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(QSpace.plinthCompact)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab)
        .qAppear(index: index + 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label), last 7 days")
    }
}

/// The person's own estimate from onboarding next to the real share of reels acted on.
/// The estimate row only appears when they answered the onboarding questions.
struct SavedVersusDoneCard: View {
    let estimate: Int?
    let week: WeekProgress

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            Text("Saved versus done").qText(.label, color: QColor.textSecondary)
            if let estimate {
                ProgressPercentRow(title: "You said you act on", percent: estimate, tint: QColor.blue)
            }
            if let real = week.actedPercent {
                ProgressPercentRow(title: "In Quiblee, last 7 days", percent: real, tint: QColor.bright)
            }
            Text(sentence)
                .qText(.caption, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(QSpace.plinth)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab)
    }

    private var sentence: String {
        let note = estimate == nil ? "" : " The first number is your own estimate from setup."
        guard week.actedPercent != nil else {
            return "No reels saved in the last 7 days, so there is nothing to compare yet." + note
        }
        return "\(week.reelsActedOn) of \(week.reelsSaved) saved reels have at least one finished step." + note
    }
}

/// A label, a percent, and a bar that fills to it when it appears.
struct ProgressPercentRow: View {
    let title: String
    let percent: Int
    let tint: Color

    @State private var shown = 0.0

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.xs) {
            HStack {
                Text(title).qText(.caption, color: QColor.textSecondary)
                Spacer(minLength: QSpace.s)
                CountUpNumber(target: percent, style: .bodyStrong, color: QColor.textPrimary, suffix: "%")
            }
            QProgressBar(value: shown, tint: tint, height: 10)
        }
        .onAppear { shown = Double(percent) / 100 }
        .onChange(of: percent) { _, value in shown = Double(value) / 100 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(percent) percent")
    }
}

/// Seven bars, oldest day first, each as tall as that day's finished steps (a third of the bar
/// per step, full at three or more). They rise from the bottom one after another.
struct WeekBarsCard: View {
    let days: [DayProgress]
    let today: DayKey
    let calendar: Calendar

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = false

    private static let barHeight: CGFloat = 54
    private static let stepShare = 0.34
    private static let gap = 0.06

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            Text("Last 7 days").qText(.label, color: QColor.textSecondary)
            HStack(alignment: .bottom, spacing: QSpace.s) {
                ForEach(Array(days.enumerated()), id: \.element.day) { index, day in
                    column(day, index: index)
                }
            }
        }
        .padding(QSpace.plinth)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab)
        .onAppear { risen = true }
    }

    private func column(_ day: DayProgress, index: Int) -> some View {
        let share = min(1, Double(day.stepsDone) * Self.stepShare)
        let date = day.day.date(calendar: calendar)
        return VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(QColor.slabRaised)
                .frame(height: Self.barHeight)
                .overlay(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(QGradient.bright)
                        .frame(height: Self.barHeight * share)
                        .scaleEffect(x: 1, y: risen ? 1 : 0.001, anchor: .bottom)
                        .animation(
                            QMotion.reduced(QMotion.bouncy.delay(Double(index) * Self.gap), reduceMotion: reduceMotion),
                            value: risen
                        )
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(date.formatted(.dateTime.weekday(.narrow)))
                .qText(.label, color: day.day == today ? QColor.textPrimary : QColor.textMuted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide)))
        .accessibilityValue(day.stepsDone == 1 ? "1 step done" : "\(day.stepsDone) steps done")
    }
}

/// Plans whose one-off steps are all done, each with its repeating step and "Did it today".
struct HabitsCard: View {
    let habits: [ProgressHabit]

    @Environment(AppState.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            Text("Habits").qText(.label, color: QColor.textSecondary)
            if habits.isEmpty {
                Text("Finish the steps of a plan and its last step moves here as a daily habit.")
                    .qText(.caption, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(habits) { habit in
                    row(habit)
                }
            }
        }
        .padding(QSpace.plinth)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab)
    }

    private func row(_ habit: ProgressHabit) -> some View {
        HStack(spacing: QSpace.m) {
            VStack(alignment: .leading, spacing: QSpace.xxs) {
                Text(habit.step.title)
                    .qText(.bodyStrong, color: QColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(habit.detail).qText(.caption, color: QColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HabitDoneButton(isDone: habit.isDoneToday) { toggle(habit) }
        }
    }

    private func toggle(_ habit: ProgressHabit) {
        let nowDone = app.toggle(habit.step)
        QHaptics.shared.play(nowDone ? .stepDone : .tap)
    }
}

/// "Did it today" as a capsule; once done it turns bright and reads "Done today".
private struct HabitDoneButton: View {
    let isDone: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Text(isDone ? "Done today" : "Did it today")
                .qText(.caption, color: isDone ? QColor.ink : QColor.textPrimary)
                .padding(.horizontal, QSpace.m)
                .frame(minHeight: 44)
                .background(Capsule(style: .continuous).fill(isDone ? QGradient.bright : QGradient.card))
                .contentShape(Capsule())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.93))
        .qSquash(trigger: isDone, intensity: 0.6)
        .qAnimation(QMotion.bouncy, value: isDone, reduceMotion: reduceMotion)
        .accessibilityAddTraits(isDone ? .isSelected : [])
        .accessibilityHint(isDone ? "Marks it not done today" : "Marks it done today")
    }
}
