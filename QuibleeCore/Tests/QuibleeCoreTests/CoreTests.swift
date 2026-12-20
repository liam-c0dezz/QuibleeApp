import XCTest
@testable import QuibleeCore

final class ReelURLParserTests: XCTestCase {
    func test_parses_instagram_reel_and_strips_tracking() {
        let link = ReelURLParser.parse("https://www.instagram.com/reel/Cabc123_x/?igsh=abc&utm_source=ig")
        XCTAssertEqual(link?.platform, .instagram)
        XCTAssertEqual(link?.externalId, "Cabc123_x")
        XCTAssertEqual(link?.url, "https://www.instagram.com/reel/Cabc123_x/")
    }

    func test_finds_link_inside_shared_text() {
        let link = ReelURLParser.parse("look at this https://vm.tiktok.com/ZMabc12/ so good")
        XCTAssertEqual(link?.platform, .tiktok)
        XCTAssertEqual(link?.externalId, "ZMabc12")
    }

    func test_parses_tiktok_video_id() {
        let link = ReelURLParser.parse("https://www.tiktok.com/@someone/video/7312345678901234567?is_from_webapp=1")
        XCTAssertEqual(link?.externalId, "7312345678901234567")
        XCTAssertEqual(link?.url, "https://www.tiktok.com/@someone/video/7312345678901234567")
    }

    func test_parses_youtube_shorts_watch_and_short_host() {
        XCTAssertEqual(ReelURLParser.parse("https://youtube.com/shorts/AbCdEf12345?si=zzz")?.externalId, "AbCdEf12345")
        XCTAssertEqual(ReelURLParser.parse("https://www.youtube.com/watch?v=AbCdEf12345&feature=share")?.externalId, "AbCdEf12345")
        XCTAssertEqual(ReelURLParser.parse("https://youtu.be/AbCdEf12345")?.platform, .youtube)
    }

    func test_accepts_bare_known_host_and_upgrades_scheme() {
        let link = ReelURLParser.parse("instagram.com/p/XyZ/")
        XCTAssertEqual(link?.url, "https://instagram.com/p/XyZ/")
    }

    func test_unknown_host_is_other_and_plain_text_is_nil() {
        XCTAssertEqual(ReelURLParser.parse("https://example.com/a")?.platform, .other)
        XCTAssertNil(ReelURLParser.parse("no link here"))
    }

    func test_lookalike_host_is_not_treated_as_instagram() {
        XCTAssertEqual(ReelURLParser.parse("https://instagram.com.evil.example/reel/x")?.platform, .other)
    }
}

final class DayKeyTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    func test_round_trips_through_string() {
        let key = DayKey(year: 2026, month: 3, day: 9)
        XCTAssertEqual(key.string, "2026-03-09")
        XCTAssertEqual(DayKey(string: "2026-03-09"), key)
        XCTAssertNil(DayKey(string: "2026-13-01"))
    }

    func test_adds_days_across_month_and_reports_monday_first_weekday() {
        let key = DayKey(year: 2026, month: 12, day: 31)
        XCTAssertEqual(key.adding(days: 1, calendar: calendar), DayKey(year: 2027, month: 1, day: 1))
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 14).weekday(calendar: calendar), 1)
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 20).weekday(calendar: calendar), 7)
    }

    func test_decodes_postgres_timestamps_with_microseconds() throws {
        XCTAssertNotNil(QuibleeJSON.date(fromISO: "2026-12-15T10:00:00.123456+00:00"))
        XCTAssertNotNil(QuibleeJSON.date(fromISO: "2026-12-15T10:00:00Z"))
        let json = Data(#"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","step_id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","log_date":"2026-12-15","done_at":"2026-12-15T09:30:00.5+00:00"}"#.utf8)
        let log = try QuibleeJSON.decoder().decode(HabitLog.self, from: json)
        XCTAssertEqual(log.logDate, DayKey(year: 2026, month: 12, day: 15))
    }
}

final class StreakEngineTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }
    private let today = DayKey(year: 2026, month: 12, day: 15)

    private func days(_ offsets: [Int]) -> Set<DayKey> {
        Set(offsets.map { today.adding(days: -$0, calendar: calendar) })
    }

    func test_open_today_does_not_break_the_run() {
        let summary = StreakEngine.summary(done: days([1, 2, 3]), frequency: .daily, today: today, calendar: calendar)
        XCTAssertEqual(summary.run, 3)
        XCTAssertFalse(summary.doneToday)
    }

    func test_one_missed_day_is_forgiven_as_rest() {
        let summary = StreakEngine.summary(done: days([0, 1, 3, 4]), frequency: .daily, today: today, calendar: calendar)
        XCTAssertEqual(summary.run, 4)
        XCTAssertEqual(summary.restDaysUsed, 1)
    }

    func test_two_missed_days_in_a_row_end_the_run() {
        let summary = StreakEngine.summary(done: days([0, 1, 4, 5]), frequency: .daily, today: today, calendar: calendar)
        XCTAssertEqual(summary.run, 2)
    }

    func test_unscheduled_days_never_count_as_misses() {
        let weekdaysOnly = HabitFrequency.weekdays([1, 2, 3, 4, 5])
        // Today is Tuesday. Done Monday, and the Friday and Thursday before the weekend.
        let summary = StreakEngine.summary(done: days([1, 4, 5]), frequency: weekdaysOnly, today: today, calendar: calendar)
        XCTAssertEqual(summary.run, 3)
        XCTAssertEqual(summary.restDaysUsed, 0)
    }

    func test_momentum_is_full_when_everything_done_and_dips_after_a_miss() {
        let full = StreakEngine.summary(done: days(Array(0..<14)), frequency: .daily, today: today, calendar: calendar)
        XCTAssertEqual(full.momentum, 1, accuracy: 0.0001)
        let dipped = StreakEngine.summary(done: days(Array(2..<14)), frequency: .daily, today: today, calendar: calendar)
        XCTAssertLessThan(dipped.momentum, 1)
        XCTAssertGreaterThan(dipped.momentum, 0.5)
        XCTAssertEqual(StreakEngine.summary(done: [], frequency: .daily, today: today, calendar: calendar).momentum, 0)
    }
}

final class DayPlannerTests: XCTestCase {
    func test_steps_never_overlap_and_respect_anchor() {
        let planId = UUID()
        let steps = [
            PlanStep(planId: planId, sort: 0, title: "a", anchor: .morning, durationMinutes: 20),
            PlanStep(planId: planId, sort: 1, title: "b", anchor: .morning, durationMinutes: 30),
            PlanStep(planId: planId, sort: 2, title: "c", anchor: .evening, durationMinutes: 10)
        ]
        let placed = DayPlanner.place(steps)
        XCTAssertEqual(placed[0].startMinute, 420)
        XCTAssertEqual(placed[1].startMinute, 450)
        XCTAssertEqual(placed[2].startMinute, 1080)
    }

    func test_busy_time_pushes_step_later() {
        let step = PlanStep(planId: UUID(), sort: 0, title: "a", anchor: .morning, durationMinutes: 30)
        let placed = DayPlanner.place([step], busy: [420..<500])
        XCTAssertEqual(placed.first?.startMinute, 510)
    }

    func test_agenda_filters_by_weekday_and_formats_clock() {
        let sundayOnly = PlanStep(planId: UUID(), sort: 0, title: "a", isHabit: true, frequency: .weekdays([7]))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let tuesday = DayKey(year: 2026, month: 12, day: 15)
        XCTAssertTrue(DayPlanner.agenda(steps: [sundayOnly], on: tuesday, calendar: calendar).isEmpty)
        XCTAssertEqual(DayPlanner.clock(545), "9:05")
        XCTAssertEqual(DayPlanner.durationLabel(75), "1h 15m")
    }
}

final class LocalPlanAndInboxTests: XCTestCase {
    func test_plan_size_follows_intensity_and_steps_are_placed() {
        let reel = Reel(url: "https://youtu.be/x", platform: .youtube, userNote: "10 minute mobility flow")
        let area = LifeArea(key: "body", title: "Body", colorIndex: 0, sort: 0)
        let light = LocalPlanGenerator.makePlan(for: reel, area: area, intensity: .light)
        let full = LocalPlanGenerator.makePlan(for: reel, area: area, intensity: .full)
        XCTAssertEqual(light.steps.count, 2)
        XCTAssertEqual(full.steps.count, 5)
        XCTAssertEqual(full.title, "10 minute mobility flow")
        XCTAssertTrue(full.steps.allSatisfy { $0.startMinute != nil && $0.planId == full.id })
        XCTAssertEqual(full.steps.first { $0.isHabit }?.anchor, .morning)
    }

    func test_plan_summary_names_the_area_or_the_day() {
        let area = LifeArea(key: "body", title: "Body", colorIndex: 0, sort: 0)
        XCTAssertEqual(
            LocalPlanGenerator.summary(area: area, intensity: .light), "A small first try for your Body area."
        )
        XCTAssertEqual(
            LocalPlanGenerator.summary(area: nil, intensity: .full),
            "A full routine built up over the week for your day."
        )
    }

    func test_inbox_round_trip() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let queue = InboxQueue(directory: folder)
        XCTAssertEqual(try queue.pending().count, 0)

        let item = try XCTUnwrap(InboxItem(sharedText: "https://www.instagram.com/reel/AAA/?igsh=1", importanceHint: 70))
        try queue.enqueue(item)
        let pending = try queue.pending()
        XCTAssertEqual(pending.count, 1)
        XCTAssertEqual(pending.first?.externalId, "AAA")
        XCTAssertEqual(pending.first?.importanceHint, 70)

        try queue.remove(id: item.id)
        XCTAssertEqual(queue.count, 0)
        XCTAssertNil(InboxItem(sharedText: "nothing to see"))
    }

    func test_local_backend_has_no_server_data_so_deleting_the_account_succeeds() async throws {
        let backend: ReelBackend = LocalBackend()
        try await backend.deleteAccount()
        // Safe to repeat: a second erase must not fail either.
        try await backend.deleteAccount()
    }

    func test_entitlement_expiry() {
        let now = Date()
        XCTAssertFalse(Entitlement.free.isActive(now: now))
        XCTAssertTrue(Entitlement(tier: .starter, expiresAt: now.addingTimeInterval(60)).isActive(now: now))
        XCTAssertFalse(Entitlement(tier: .unlimited, expiresAt: now.addingTimeInterval(-60)).isActive(now: now))
        XCTAssertEqual(Entitlement(tier: .unlimited, expiresAt: now.addingTimeInterval(-60)).effectiveTier(now: now), .free)
    }

    func test_local_backend_is_local() {
        XCTAssertTrue(LocalBackend().isLocal)
    }
}

final class QuizScoringTests: XCTestCase {
    func test_matches_the_server_formula() {
        let top = QuizScoring.score(["q_pull": 5, "q_fit": 5, "q_area": 1, "q_when": 4, "q_time": 4, "q_slot": 0])
        XCTAssertEqual(top.importance, 100)
        XCTAssertEqual(top.intensity, .full)
        XCTAssertEqual(top.areaKey, "mind")
        XCTAssertEqual(top.anchor, .morning)
        XCTAssertEqual(top.minutesPerDay, 45)

        let mid = QuizScoring.score(["q_pull": 3, "q_fit": 4, "q_area": 0, "q_when": 3, "q_time": 2, "q_slot": 5])
        XCTAssertEqual(mid.importance, 60)
        XCTAssertEqual(mid.intensity, .steady)
        XCTAssertEqual(mid.anchor, .morning)
    }

    func test_two_minutes_a_day_is_always_light_and_gaps_use_fallbacks() {
        let tiny = QuizScoring.score(["q_pull": 5, "q_fit": 5, "q_area": 5, "q_when": 4, "q_time": 1, "q_slot": 3])
        XCTAssertEqual(tiny.intensity, .light)
        XCTAssertEqual(tiny.anchor, .evening)
        let empty = QuizScoring.score([:])
        XCTAssertEqual(empty.areaKey, "body")
        XCTAssertFalse(QuizScoring.isComplete([:]))
        XCTAssertEqual(QuizScoring.normalized(["q_pull": 99])["q_pull"], 5)
    }

    func test_local_backend_respects_time_cap_and_anchor() async throws {
        let reel = Reel(url: "https://youtu.be/x", platform: .youtube, userNote: "cold plunge")
        let quiz = ["q_pull": 5, "q_fit": 5, "q_area": 0, "q_when": 4, "q_time": 2, "q_slot": 4]
        let plan = try await LocalBackend().generatePlan(for: reel, area: nil, quiz: quiz, busy: [])
        XCTAssertTrue(plan.steps.allSatisfy { $0.durationMinutes <= 10 })
        XCTAssertEqual(plan.steps.first { $0.isHabit }?.anchor, .night)
    }
}
