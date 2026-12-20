import Foundation

/// How a habit is going, described without ever showing a shameful zero.
public struct HabitMomentum: Equatable, Sendable {
    /// Done days in the current run. Forgiven misses neither add to it nor end it.
    public let run: Int
    /// Done days in the current calendar month.
    public let showedUpThisMonth: Int
    /// 0...1. Recent days weigh more. Falls gently after a miss and climbs back quickly.
    public let momentum: Double
    public let doneToday: Bool
    /// Scheduled days in the current run that were missed and forgiven.
    public let restDaysUsed: Int

    public init(run: Int, showedUpThisMonth: Int, momentum: Double, doneToday: Bool, restDaysUsed: Int) {
        self.run = run
        self.showedUpThisMonth = showedUpThisMonth
        self.momentum = momentum
        self.doneToday = doneToday
        self.restDaysUsed = restDaysUsed
    }

    public static let empty = HabitMomentum(
        run: 0, showedUpThisMonth: 0, momentum: 0, doneToday: false, restDaysUsed: 0
    )
}

/// The streak rules, in plain logic:
/// 1. A day counts when the habit was done on it.
/// 2. Today never counts against you while it is still today.
/// 3. A missed scheduled day is forgiven as a rest day.
/// 4. A run ends only after more missed scheduled days in a row than the habit forgives.
/// 5. Momentum looks at the last 14 scheduled days, weighing recent ones more.
public enum StreakEngine {
    public static let lookbackDays = 120
    public static let momentumWindow = 14
    public static let momentumDecay = 0.85

    public static func summary(
        done: Set<DayKey>, frequency: HabitFrequency, today: DayKey, calendar: Calendar = .current
    ) -> HabitMomentum {
        let doneToday = done.contains(today)
        let run = currentRun(done: done, frequency: frequency, today: today, calendar: calendar)
        let monthCount = done.filter { $0.year == today.year && $0.month == today.month }.count
        let momentum = momentum(done: done, frequency: frequency, today: today, calendar: calendar)
        return HabitMomentum(
            run: run.count, showedUpThisMonth: monthCount, momentum: momentum,
            doneToday: doneToday, restDaysUsed: run.rests
        )
    }

    static func currentRun(
        done: Set<DayKey>, frequency: HabitFrequency, today: DayKey, calendar: Calendar
    ) -> (count: Int, rests: Int) {
        var count = 0
        var rests = 0
        var pendingMisses = 0
        var cursor = today

        for offset in 0..<lookbackDays {
            let isToday = offset == 0
            if done.contains(cursor) {
                count += 1
                rests += pendingMisses
                pendingMisses = 0
            } else if !isToday && frequency.isScheduled(weekday: cursor.weekday(calendar: calendar)) {
                pendingMisses += 1
                if pendingMisses > frequency.forgivenMisses { break }
            }
            cursor = cursor.adding(days: -1, calendar: calendar)
        }
        return (count, rests)
    }

    static func momentum(
        done: Set<DayKey>, frequency: HabitFrequency, today: DayKey, calendar: Calendar
    ) -> Double {
        var weightedDone = 0.0
        var weightTotal = 0.0
        var considered = 0
        var cursor = today
        var offset = 0

        while considered < momentumWindow && offset < lookbackDays {
            let isDone = done.contains(cursor)
            let isScheduled = frequency.isScheduled(weekday: cursor.weekday(calendar: calendar))
            let skipOpenToday = offset == 0 && !isDone
            if (isScheduled || isDone) && !skipOpenToday {
                let weight = pow(momentumDecay, Double(considered))
                weightTotal += weight
                if isDone { weightedDone += weight }
                considered += 1
            }
            cursor = cursor.adding(days: -1, calendar: calendar)
            offset += 1
        }
        guard weightTotal > 0 else { return 0 }
        return min(1, max(0, weightedDone / weightTotal))
    }
}
