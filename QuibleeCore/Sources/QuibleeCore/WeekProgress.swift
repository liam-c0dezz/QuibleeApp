import Foundation

/// One day of the week view.
public struct DayProgress: Equatable, Sendable {
    public let day: DayKey
    /// At least one step was done on this day.
    public let showedUp: Bool
    public let stepsDone: Int
    public let minutesDone: Int
}

/// What the last seven days looked like, today included.
///
/// In plain logic:
/// 1. Each day counts the steps checked off on it and their minutes.
/// 2. Reels saved in the window are compared with how many of them had at least one step
///    done: the real "acted on" percent, next to the onboarding estimate.
/// 3. The streak is the run of days with anything done, by the same forgiving rules as
///    every habit (`StreakEngine`, daily).
public struct WeekProgress: Equatable, Sendable {
    public static let length = 7

    /// Oldest first; the last entry is today.
    public let days: [DayProgress]
    public let stepsDone: Int
    public let minutesDone: Int
    public let reelsSaved: Int
    public let reelsActedOn: Int
    /// 0...100, or nil when no reel was saved this week.
    public let actedPercent: Int?
    public let streak: Int

    public static func make(
        reels: [Reel], plans: [Plan], logs: [HabitLog], today: DayKey, calendar: Calendar = .current
    ) -> WeekProgress {
        let window = (0..<length).map { today.adding(days: $0 - (length - 1), calendar: calendar) }
        let firstDay = window.first ?? today
        let minutesByStep = Dictionary(
            plans.flatMap(\.steps).map { ($0.id, $0.durationMinutes) }, uniquingKeysWith: { first, _ in first }
        )
        let days = window.map { day -> DayProgress in
            let done = logs.filter { $0.logDate == day }
            let minutes = done.reduce(0) { $0 + (minutesByStep[$1.stepId] ?? 0) }
            return DayProgress(day: day, showedUp: !done.isEmpty, stepsDone: done.count, minutesDone: minutes)
        }

        let saved = reels.filter { reel in
            let day = DayKey(date: reel.createdAt, calendar: calendar)
            return day >= firstDay && day <= today
        }
        let actedOn = saved.filter { reel in
            let stepIds = Set(plans.filter { $0.reelId == reel.id }.flatMap { $0.steps.map(\.id) })
            return logs.contains { stepIds.contains($0.stepId) && $0.logDate <= today }
        }
        let percent = saved.isEmpty ? nil : Int((Double(actedOn.count) * 100 / Double(saved.count)).rounded())
        let showedUpDays = Set(logs.map(\.logDate).filter { $0 <= today })
        let streak = StreakEngine.summary(done: showedUpDays, frequency: .daily, today: today, calendar: calendar).run

        return WeekProgress(
            days: days,
            stepsDone: days.reduce(0) { $0 + $1.stepsDone },
            minutesDone: days.reduce(0) { $0 + $1.minutesDone },
            reelsSaved: saved.count,
            reelsActedOn: actedOn.count,
            actedPercent: percent,
            streak: streak
        )
    }
}

public extension AppSnapshot {
    /// The week view for this snapshot. Pass the onboarding demo reel in `excludingReelIds`
    /// so the example does not count as a saved reel; steps done on it still count.
    func weekProgress(today: DayKey, calendar: Calendar = .current, excludingReelIds: Set<UUID> = []) -> WeekProgress {
        WeekProgress.make(
            reels: reels.filter { !excludingReelIds.contains($0.id) },
            plans: plans, logs: logs, today: today, calendar: calendar
        )
    }
}
