import XCTest
@testable import QuibleeCore

final class PlanAllowanceTests: XCTestCase {
    private let utc = PlanAllowance.utcCalendar

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        var parts = DateComponents()
        parts.year = year
        parts.month = month
        parts.day = day
        parts.hour = hour
        return utc.date(from: parts) ?? Date(timeIntervalSince1970: 0)
    }

    private func pass(_ tier: Entitlement.Tier, expires: Date?) -> Entitlement {
        Entitlement(tier: tier, productId: nil, expiresAt: expires)
    }

    func test_free_refuses_with_no_pass() {
        let now = date(2026, 12, 18)
        let allowance = PlanAllowance.evaluate(entitlement: .free, plansThisMonth: 0, now: now)
        XCTAssertFalse(allowance.canGenerate)
        XCTAssertEqual(allowance.lockReason, .noPass)
        XCTAssertEqual(allowance.remaining, 0)
        XCTAssertEqual(allowance.monthlyLimit, 0)
    }

    func test_starter_allows_ten_then_refuses() {
        let now = date(2026, 12, 18)
        let starter = pass(.starter, expires: date(2027, 1, 18))
        for used in 0..<10 {
            let allowance = PlanAllowance.evaluate(entitlement: starter, plansThisMonth: used, now: now)
            XCTAssertTrue(allowance.canGenerate, "used \(used)")
            XCTAssertEqual(allowance.remaining, 10 - used)
        }
        let full = PlanAllowance.evaluate(entitlement: starter, plansThisMonth: 10, now: now)
        XCTAssertFalse(full.canGenerate)
        XCTAssertEqual(full.lockReason, .monthlyLimit)
        XCTAssertEqual(full.remaining, 0)
        XCTAssertEqual(PlanAllowance.evaluate(entitlement: starter, plansThisMonth: 99, now: now).remaining, 0)
    }

    func test_month_rollover_resets_the_count() {
        let starter = pass(.starter, expires: date(2027, 6, 1))
        let november = (1...10).map { date(2026, 11, $0) }
        let lastOfNovember = date(2026, 11, 30, hour: 23)
        let firstOfDecember = date(2026, 12, 1, hour: 0)

        let before = PlanAllowance.evaluate(entitlement: starter, planDates: november, now: lastOfNovember, calendar: utc)
        XCTAssertEqual(before.usedThisMonth, 10)
        XCTAssertEqual(before.lockReason, .monthlyLimit)

        let after = PlanAllowance.evaluate(entitlement: starter, planDates: november, now: firstOfDecember, calendar: utc)
        XCTAssertEqual(after.usedThisMonth, 0)
        XCTAssertTrue(after.canGenerate)
        XCTAssertEqual(after.remaining, 10)
    }

    func test_counts_only_the_current_month_of_the_same_year() {
        let dates = [date(2025, 12, 5), date(2026, 12, 1), date(2026, 12, 17), date(2027, 1, 1)]
        XCTAssertEqual(PlanAllowance.count(dates, inMonthOf: date(2026, 12, 18), calendar: utc), 2)
    }

    func test_unlimited_always_allows() {
        let now = date(2026, 12, 18)
        let unlimited = pass(.unlimited, expires: date(2027, 12, 18))
        let allowance = PlanAllowance.evaluate(entitlement: unlimited, plansThisMonth: 5_000, now: now)
        XCTAssertTrue(allowance.canGenerate)
        XCTAssertNil(allowance.remaining)
        XCTAssertNil(allowance.monthlyLimit)
        XCTAssertNil(allowance.lockReason)
    }

    func test_expired_or_undated_pass_refuses() {
        let now = date(2026, 12, 18)
        let expired = pass(.unlimited, expires: date(2026, 12, 17))
        XCTAssertEqual(PlanAllowance.evaluate(entitlement: expired, plansThisMonth: 0, now: now).lockReason, .noPass)
        let expiredStarter = pass(.starter, expires: now)
        XCTAssertEqual(PlanAllowance.evaluate(entitlement: expiredStarter, plansThisMonth: 0, now: now).lockReason, .noPass)
        let undated = pass(.unlimited, expires: nil)
        XCTAssertFalse(PlanAllowance.evaluate(entitlement: undated, plansThisMonth: 0, now: now).canGenerate)
    }

    func test_lock_reason_wire_values_match_the_server() {
        XCTAssertEqual(PlanLockReason.noPass.rawValue, "no_pass")
        XCTAssertEqual(PlanLockReason.monthlyLimit.rawValue, "monthly_limit")
    }
}

final class ProductCatalogTests: XCTestCase {
    func test_four_products_map_to_tiers() {
        XCTAssertEqual(ProductCatalog.all.count, 4)
        XCTAssertEqual(Set(ProductCatalog.all).count, 4)
        XCTAssertEqual(ProductCatalog.tier(forProduct: ProductCatalog.starterMonthly), .starter)
        XCTAssertEqual(ProductCatalog.tier(forProduct: ProductCatalog.starterYearly), .starter)
        XCTAssertEqual(ProductCatalog.tier(forProduct: ProductCatalog.unlimitedMonthly), .unlimited)
        XCTAssertEqual(ProductCatalog.tier(forProduct: ProductCatalog.unlimitedYearly), .unlimited)
        XCTAssertNil(ProductCatalog.tier(forProduct: "quiblee_plus_lifetime"))
        XCTAssertTrue(ProductCatalog.isYearly(ProductCatalog.unlimitedYearly))
        XCTAssertFalse(ProductCatalog.isYearly(ProductCatalog.starterMonthly))
    }

    func test_tier_limits_and_old_plus_value_decodes_as_unlimited() throws {
        XCTAssertEqual(Entitlement.Tier.free.monthlyPlanLimit, 0)
        XCTAssertEqual(Entitlement.Tier.starter.monthlyPlanLimit, 10)
        XCTAssertNil(Entitlement.Tier.unlimited.monthlyPlanLimit)
        let old = Data(#"{"tier":"plus","product_id":"quiblee_plus_yearly","expires_at":"2027-01-01T00:00:00Z"}"#.utf8)
        let decoded = try QuibleeJSON.decoder().decode(Entitlement.self, from: old)
        XCTAssertEqual(decoded.tier, .unlimited)
        let unknown = Data(#"{"tier":"gold"}"#.utf8)
        XCTAssertEqual(try QuibleeJSON.decoder().decode(Entitlement.self, from: unknown).tier, .free)
    }
}

final class PastedLinkTests: XCTestCase {
    func test_accepts_supported_reel_links() throws {
        let link = try PastedLink.validate("  https://www.instagram.com/reel/Cabc/?igsh=1 ").get()
        XCTAssertEqual(link.platform, .instagram)
        XCTAssertEqual(link.url, "https://www.instagram.com/reel/Cabc/")
        XCTAssertEqual(try PastedLink.validate("tiktok.com/@a/video/123").get().platform, .tiktok)
    }

    func test_refuses_empty_plain_text_unsupported_and_oversized() {
        XCTAssertEqual(PastedLink.validate("   ").failure, .empty)
        XCTAssertEqual(PastedLink.validate("just words").failure, .notALink)
        XCTAssertEqual(PastedLink.validate("https://example.com/video").failure, .unsupportedPlatform)
        XCTAssertEqual(PastedLink.validate("https://instagram.com.evil.example/reel/x").failure, .unsupportedPlatform)
        let long = "https://youtu.be/" + String(repeating: "a", count: PastedLink.maxLength)
        XCTAssertEqual(PastedLink.validate(long).failure, .tooLong)
    }

    func test_note_is_one_trimmed_line_or_nil() {
        XCTAssertEqual(PastedLink.cleanNote("  stretch daily \n second line"), "stretch daily")
        XCTAssertNil(PastedLink.cleanNote("  \n "))
        let long = String(repeating: "x", count: PastedLink.maxNoteLength + 20)
        XCTAssertEqual(PastedLink.cleanNote(long)?.count, PastedLink.maxNoteLength)
    }

    func test_every_error_has_a_message() {
        for error in [PastedLinkError.empty, .notALink, .unsupportedPlatform, .tooLong] {
            XCTAssertFalse(error.message.isEmpty)
        }
    }
}

private extension Result {
    var failure: Failure? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
