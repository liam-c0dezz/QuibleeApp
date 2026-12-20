import Foundation

/// Places plan steps into a day.
///
/// In plain logic: each step has a preferred part of the day (its anchor). The planner takes
/// the steps in order and gives each one the first free quarter-hour slot at or after the
/// start of its anchor window, so two steps never sit on top of each other.
public enum DayPlanner {
    public static let grid = 15
    public static let lastStartMinute = 23 * 60 + 30

    public static func place(_ steps: [PlanStep], busy: [Range<Int>] = []) -> [PlanStep] {
        var occupied = busy
        var placed: [PlanStep] = []

        for step in steps.sorted(by: { $0.sort < $1.sort }) {
            let duration = max(step.durationMinutes, 5)
            let desired = step.startMinute ?? step.anchor.window.lowerBound
            let start = firstFreeStart(from: desired, duration: duration, occupied: occupied)
            occupied.append(start..<(start + duration))

            var copy = step
            copy.startMinute = start
            placed.append(copy)
        }
        return placed
    }

    /// Steps that belong to the given day, earliest first. Steps with no time go last.
    public static func agenda(steps: [PlanStep], on day: DayKey, calendar: Calendar = .current) -> [PlanStep] {
        let weekday = day.weekday(calendar: calendar)
        return steps
            .filter { !$0.isHabit || $0.frequency.isScheduled(weekday: weekday) }
            .filter { !$0.isPostponed(on: day) }
            .sorted { lhs, rhs in
                (lhs.startMinute ?? Int.max, lhs.sort) < (rhs.startMinute ?? Int.max, rhs.sort)
            }
    }

    public static func clock(_ minute: Int) -> String {
        let clamped = min(max(minute, 0), 24 * 60 - 1)
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }

    public static func durationLabel(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }

    static func firstFreeStart(from desired: Int, duration: Int, occupied: [Range<Int>]) -> Int {
        var start = roundUp(max(desired, 0))
        var guardCount = 0
        while guardCount < 200 {
            guardCount += 1
            let candidate = start..<(start + duration)
            guard let clash = occupied.first(where: { $0.overlaps(candidate) }) else { break }
            start = roundUp(clash.upperBound)
        }
        return start > lastStartMinute ? roundUp(max(desired, 0)) : start
    }

    /// Nearest quarter hour, used when a step is dragged to a new time.
    public static func roundToGrid(_ minute: Int) -> Int {
        Int((Double(minute) / Double(grid)).rounded()) * grid
    }

    static func roundUp(_ minute: Int) -> Int {
        let remainder = minute % grid
        return remainder == 0 ? minute : minute + (grid - remainder)
    }
}
