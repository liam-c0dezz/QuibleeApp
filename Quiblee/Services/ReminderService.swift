import Foundation
import Observation
import UserNotifications
import QuibleeCore

/// Gentle local reminders. Nothing is asked until the person turns reminders on.
///
/// In plain logic:
/// 1. Permission is requested only from an explicit action (the Settings toggle or onboarding's
///    priming screen), never at launch.
/// 2. One daily nudge at a chosen time ("N small steps waiting today").
/// 3. Optional per-step reminders for habits that have a time, repeating on their scheduled days.
/// 4. iOS keeps at most 64 pending reminders per app, so step reminders are capped below that.
@MainActor
@Observable
final class ReminderService {
    enum Permission: Equatable { case unknown, allowed, denied }

    private(set) var permission: Permission = .unknown
    private(set) var isDailyOn: Bool
    /// Minutes after local midnight.
    private(set) var dailyMinute: Int

    private let center: UNUserNotificationCenter
    private let defaults: UserDefaults

    private static let dailyId = "quiblee.daily"
    private static let stepPrefix = "quiblee.step."
    private static let maxStepReminders = 56
    private static let onKey = "reminders.daily.on"
    private static let minuteKey = "reminders.daily.minute"
    static let defaultMinute = 8 * 60 + 30

    init(center: UNUserNotificationCenter = .current(), defaults: UserDefaults = .standard) {
        self.center = center
        self.defaults = defaults
        self.isDailyOn = defaults.bool(forKey: Self.onKey)
        let stored = defaults.object(forKey: Self.minuteKey) as? Int
        self.dailyMinute = min(max(stored ?? Self.defaultMinute, 0), 1439)
    }

    /// Reads the current permission without asking.
    func refreshPermission() async {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: permission = .allowed
        case .denied: permission = .denied
        case .notDetermined: permission = .unknown
        @unknown default: permission = .unknown
        }
    }

    /// Shows the system prompt if it has never been shown. Returns true when reminders may be sent.
    @discardableResult
    func requestPermission() async -> Bool {
        await refreshPermission()
        guard permission == .unknown else { return permission == .allowed }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        permission = granted ? .allowed : .denied
        return granted
    }

    /// Turns the daily nudge on or off. Turning it on asks for permission the first time.
    func setDaily(_ on: Bool, stepsToday: Int) async {
        if on, !(await requestPermission()) {
            isDailyOn = false
            defaults.set(false, forKey: Self.onKey)
            return
        }
        isDailyOn = on
        defaults.set(on, forKey: Self.onKey)
        if on {
            await scheduleDaily(stepsToday: stepsToday)
        } else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.dailyId])
        }
    }

    func setDailyMinute(_ minute: Int, stepsToday: Int) async {
        dailyMinute = min(max(DayPlanner.roundToGrid(minute), 0), 1439)
        defaults.set(dailyMinute, forKey: Self.minuteKey)
        if isDailyOn { await scheduleDaily(stepsToday: stepsToday) }
    }

    func scheduleDaily(stepsToday: Int) async {
        center.removePendingNotificationRequests(withIdentifiers: [Self.dailyId])
        let content = UNMutableNotificationContent()
        content.title = "Your day"
        content.body = stepsToday == 0
            ? "Nothing planned today. Share a reel you want to try."
            : "\(stepsToday) small \(stepsToday == 1 ? "step" : "steps") waiting today."
        content.sound = .default
        var time = DateComponents()
        time.hour = dailyMinute / 60
        time.minute = dailyMinute % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: Self.dailyId, content: content, trigger: trigger))
    }

    /// Replaces every step reminder with one per scheduled weekday of each timed habit.
    func scheduleSteps(_ steps: [PlanStep]) async {
        await cancelSteps()
        guard permission == .allowed else { return }
        var count = 0
        for step in steps where step.isHabit {
            guard let minute = step.startMinute else { continue }
            for weekday in 1...7 where step.frequency.isScheduled(weekday: weekday) {
                guard count < Self.maxStepReminders else { return }
                let content = UNMutableNotificationContent()
                content.title = step.title
                content.body = "\(DayPlanner.durationLabel(step.durationMinutes)). Small counts."
                content.sound = .default
                var time = DateComponents()
                // Calendar weekdays start on Sunday = 1; ours start on Monday = 1.
                time.weekday = weekday == 7 ? 1 : weekday + 1
                time.hour = minute / 60
                time.minute = minute % 60
                let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
                let id = "\(Self.stepPrefix)\(step.id.uuidString).\(weekday)"
                try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                count += 1
            }
        }
    }

    func cancelSteps() async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(Self.stepPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
        isDailyOn = false
        defaults.set(false, forKey: Self.onKey)
    }
}
