import XCTest
@testable import QuibleeCore

final class MotivationReadTests: XCTestCase {
    func test_heavy_saver_who_never_acts_is_a_collector() {
        let read = MotivationAnswers(q1: 0, q2: 2, q3: 0, q4: 2).read
        XCTAssertEqual(read.weekSaved, 56)
        XCTAssertEqual(read.actedPercent, 5)
        XCTAssertEqual(read.lostPerWeek, 53) // 56 x 0.95 = 53.2
        XCTAssertEqual(read.fit, 6)
        XCTAssertEqual(read.kind, .collector)
        XCTAssertEqual(read.kind.line, "You save plenty. The step after saving is what is missing.")
    }

    func test_not_really_scales_the_count_down_and_rounds_like_the_preview() {
        // 28 x 0.3 = 8.4 -> 8 saved; lost uses the unrounded 8.4 x 0.75 = 6.3 -> 6
        let read = MotivationAnswers(q1: 2, q2: 1, q3: 1, q4: 1).read
        XCTAssertEqual(read.weekSaved, 8)
        XCTAssertEqual(read.actedPercent, 25)
        XCTAssertEqual(read.lostPerWeek, 6)
        XCTAssertEqual(read.fit, 2)
        XCTAssertEqual(read.kind, .sometimesDoer)
        XCTAssertEqual(read.kind.line, "You act on some. A plan would catch the rest.")
    }

    func test_doer_who_knows_the_next_step_is_a_finisher() {
        // 90 x 0.3 = 27 saved; 27 x 0.3 = 8.1 -> 8 lost
        let read = MotivationAnswers(q1: 2, q2: 3, q3: 2, q4: 0).read
        XCTAssertEqual(read.weekSaved, 27)
        XCTAssertEqual(read.actedPercent, 70)
        XCTAssertEqual(read.lostPerWeek, 8)
        XCTAssertEqual(read.fit, 0)
        XCTAssertEqual(read.kind, .finisher)
        XCTAssertEqual(read.kind.line, "You may not need me much. Have a look anyway.")
    }

    func test_boundaries_of_the_kind_and_out_of_range_answers_are_clamped() {
        XCTAssertEqual(MotivationAnswers(q1: 1, q2: 0, q3: 1, q4: 1).read.kind, .sometimesDoer) // fit 3
        XCTAssertEqual(MotivationAnswers(q1: 0, q2: 0, q3: 2, q4: 1).read.kind, .sometimesDoer) // fit 3
        XCTAssertEqual(MotivationAnswers(q1: 0, q2: 0, q3: 1, q4: 1).read.kind, .collector) // fit 4
        XCTAssertEqual(MotivationAnswers(q1: 1, q2: 0, q3: 2, q4: 0).read.kind, .finisher) // fit 1
        let wild = MotivationAnswers(q1: -4, q2: 99, q3: 7, q4: -1)
        XCTAssertEqual(wild.q2, 3)
        XCTAssertEqual(wild.read.weekSaved, 90)
        XCTAssertEqual(MotivationAnswers.questions.map(\.options.count), [3, 4, 3, 3])
    }

    func test_decoded_out_of_range_answers_never_crash_the_read() throws {
        let json = Data(#"{"q1":9,"q2":-3,"q3":5,"q4":12}"#.utf8)
        let answers = try JSONDecoder().decode(MotivationAnswers.self, from: json)
        XCTAssertEqual(answers.read.weekSaved, 3) // q1 -> 2 (x0.3), q2 -> 0 (10)
    }
}

final class SnapshotCompatibilityTests: XCTestCase {
    func test_old_snapshot_without_new_fields_still_decodes() throws {
        let old = """
        {"areas":[],"reels":[],"plans":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF",
        "reel_id":"6F9619FF-8B86-D011-B42D-00C04FC964F0","title":"T","summary":"S",
        "created_at":"2026-11-02T10:00:00Z","steps":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964F1",
        "plan_id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","sort":0,"title":"Do it","detail":"",
        "anchor":"morning","duration_minutes":10,"is_habit":true,"frequency":{"kind":"daily"}}]}],
        "logs":[],"entitlement":{"tier":"plus","expires_at":"2027-01-01T00:00:00Z"},
        "onboarding_done":true,"display_name":"Sam","plans_written":2}
        """
        let snapshot = try QuibleeJSON.decoder().decode(AppSnapshot.self, from: Data(old.utf8))
        XCTAssertEqual(snapshot.displayName, "Sam")
        XCTAssertEqual(snapshot.entitlement.tier, .unlimited)
        XCTAssertNil(snapshot.onboardingAnswers)
        XCTAssertNil(snapshot.startingAreaId)
        XCTAssertNil(snapshot.preferredAnchor)
        XCTAssertNil(snapshot.plans.first?.steps.first?.snoozedUntil)
    }

    func test_new_fields_round_trip() throws {
        let areaId = UUID()
        let snapshot = AppSnapshot(
            onboardingAnswers: MotivationAnswers(q1: 0, q2: 1, q3: 2, q4: 1),
            startingAreaId: areaId, preferredAnchor: .evening
        )
        let data = try QuibleeJSON.encoder().encode(snapshot)
        let back = try QuibleeJSON.decoder().decode(AppSnapshot.self, from: data)
        XCTAssertEqual(back, snapshot)
        XCTAssertEqual(back.onboardingAnswers?.q3, 2)
    }
}

final class WeekProgressTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    private let today = DayKey(year: 2026, month: 12, day: 18)

    func test_week_counts_days_steps_minutes_reels_and_streak() {
        let cal = calendar
        let acted = Reel(url: "https://youtu.be/a", platform: .youtube, createdAt: today.adding(days: -3, calendar: cal).date(calendar: cal))
        let idle = Reel(url: "https://youtu.be/b", platform: .youtube, createdAt: today.adding(days: -1, calendar: cal).date(calendar: cal))
        let old = Reel(url: "https://youtu.be/c", platform: .youtube, createdAt: today.adding(days: -30, calendar: cal).date(calendar: cal))
        let planId = UUID()
        let stepA = PlanStep(planId: planId, sort: 0, title: "A", durationMinutes: 10, isHabit: true)
        let stepB = PlanStep(planId: planId, sort: 1, title: "B", durationMinutes: 5)
        let plan = Plan(id: planId, reelId: acted.id, title: "P", summary: "", steps: [stepA, stepB])
        let logs = [
            HabitLog(stepId: stepA.id, logDate: today),
            HabitLog(stepId: stepB.id, logDate: today),
            HabitLog(stepId: stepA.id, logDate: today.adding(days: -1, calendar: cal)),
            HabitLog(stepId: stepA.id, logDate: today.adding(days: -2, calendar: cal)),
            HabitLog(stepId: stepA.id, logDate: today.adding(days: -9, calendar: cal))
        ]

        let week = WeekProgress.make(reels: [acted, idle, old], plans: [plan], logs: logs, today: today, calendar: cal)

        XCTAssertEqual(week.days.count, 7)
        XCTAssertEqual(week.days.first?.day, today.adding(days: -6, calendar: cal))
        XCTAssertEqual(week.days.last?.day, today)
        XCTAssertEqual(week.days.map(\.showedUp), [false, false, false, false, true, true, true])
        XCTAssertEqual(week.days.last?.stepsDone, 2)
        XCTAssertEqual(week.days.last?.minutesDone, 15)
        XCTAssertEqual(week.stepsDone, 4)
        XCTAssertEqual(week.minutesDone, 35)
        XCTAssertEqual(week.reelsSaved, 2)
        XCTAssertEqual(week.reelsActedOn, 1)
        XCTAssertEqual(week.actedPercent, 50)
        XCTAssertEqual(week.streak, 3)
    }

    func test_empty_week_has_no_percent_and_no_streak() {
        let week = WeekProgress.make(reels: [], plans: [], logs: [], today: today, calendar: calendar)
        XCTAssertEqual(week.days.filter(\.showedUp).count, 0)
        XCTAssertNil(week.actedPercent)
        XCTAssertEqual(week.streak, 0)
    }

    func test_excluded_reels_are_left_out() {
        let cal = calendar
        let demo = Reel(url: "https://quiblee.app/demo", platform: .other, createdAt: today.date(calendar: cal))
        let snapshot = AppSnapshot(reels: [demo])
        let week = snapshot.weekProgress(today: today, calendar: cal, excludingReelIds: [demo.id])
        XCTAssertEqual(week.reelsSaved, 0)
    }
}

final class StepAdjustTests: XCTestCase {
    private let planId = UUID()

    func test_smaller_version_keeps_the_step_and_shrinks_minutes() {
        let step = PlanStep(planId: planId, sort: 0, title: "Run 5k", durationMinutes: 30)
        let smaller = step.smallerVersion()
        XCTAssertEqual(smaller.id, step.id)
        XCTAssertEqual(smaller.durationMinutes, 2)
        XCTAssertEqual(smaller.title, "Just 2 minutes: Run 5k")

        let smallest = smaller.smallerVersion()
        XCTAssertEqual(smallest.durationMinutes, 1)
        XCTAssertEqual(smallest.title, "Just 1 minute: Run 5k")
        XCTAssertEqual(smallest.smallerVersion(), smallest)
    }

    func test_short_steps_become_one_minute() {
        let step = PlanStep(planId: planId, sort: 0, title: "Breathe", durationMinutes: 4)
        XCTAssertEqual(step.smallerVersion().durationMinutes, 1)
    }

    func test_postponed_step_leaves_today_and_returns_tomorrow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let today = DayKey(year: 2026, month: 12, day: 31)
        let step = PlanStep(planId: planId, sort: 0, title: "Call mum").postponed(from: today, calendar: calendar)
        XCTAssertEqual(step.snoozedUntil, DayKey(year: 2027, month: 1, day: 1))
        XCTAssertTrue(step.isPostponed(on: today))
        XCTAssertFalse(step.isPostponed(on: DayKey(year: 2027, month: 1, day: 1)))
        XCTAssertTrue(DayPlanner.agenda(steps: [step], on: today, calendar: calendar).isEmpty)
        XCTAssertEqual(DayPlanner.agenda(steps: [step], on: DayKey(year: 2027, month: 1, day: 1), calendar: calendar).count, 1)
    }
}
