import Foundation

/// Two ways to keep a step alive on a hard day: do a smaller version, or move it to tomorrow.
public extension PlanStep {
    /// Steps this long or longer shrink to two minutes; shorter ones to one.
    static let smallerThreshold = 5

    /// The same step (same id, same place in the day) cut down to one or two minutes, with the
    /// title saying so: "Just 2 minutes: Run 5k". Shrinking again goes down to one minute and
    /// then stays put.
    func smallerVersion() -> PlanStep {
        let minutes = durationMinutes >= Self.smallerThreshold ? 2 : 1
        var copy = self
        copy.durationMinutes = min(minutes, max(durationMinutes, 1))
        copy.title = Self.smallerPrefix(minutes: copy.durationMinutes) + Self.baseTitle(title)
        return copy
    }

    /// The same step, off the agenda until tomorrow.
    func postponed(from today: DayKey, calendar: Calendar = .current) -> PlanStep {
        var copy = self
        copy.snoozedUntil = today.adding(days: 1, calendar: calendar)
        return copy
    }

    /// True while the step has been moved to a later day than `day`.
    func isPostponed(on day: DayKey) -> Bool {
        guard let snoozedUntil else { return false }
        return day < snoozedUntil
    }

    private static func smallerPrefix(minutes: Int) -> String {
        minutes == 1 ? "Just 1 minute: " : "Just \(minutes) minutes: "
    }

    /// The title without an earlier "Just N minute(s): " prefix.
    private static func baseTitle(_ title: String) -> String {
        for minutes in [1, 2] {
            let prefix = smallerPrefix(minutes: minutes)
            if title.hasPrefix(prefix) { return String(title.dropFirst(prefix.count)) }
        }
        return title
    }
}
