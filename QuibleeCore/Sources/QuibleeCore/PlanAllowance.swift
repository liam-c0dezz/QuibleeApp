import Foundation

/// Why a plan cannot be written right now. The raw values are the server's `reason` field.
public enum PlanLockReason: String, Codable, Equatable, Sendable {
    /// Free, or the pass has ended.
    case noPass = "no_pass"
    /// A Starter pass that has used this calendar month's plans.
    case monthlyLimit = "monthly_limit"
}

/// May this person have a plan written now, and how many are left this month?
///
/// The rule, in plain logic (the server's `_shared/allowance.ts` and the database trigger in
/// `0002_passes.sql` apply the same one, and the server is the real lock):
/// 1. Only an active paid pass writes plans. Free and ended passes are refused (`noPass`).
/// 2. Starter writes `Entitlement.Tier.starterMonthlyPlans` plans per calendar month; the count
///    starts again on the first of each month (`monthlyLimit` once used).
/// 3. Unlimited has no cap, so `remaining` is nil.
public struct PlanAllowance: Equatable, Sendable {
    /// The tier that applies now (free when the pass has ended).
    public let tier: Entitlement.Tier
    public let usedThisMonth: Int
    /// Nil for no cap.
    public let monthlyLimit: Int?
    /// Plans left this month. Nil for no cap.
    public let remaining: Int?
    public let lockReason: PlanLockReason?

    public var canGenerate: Bool { lockReason == nil }

    /// The calendar the server counts months in. Use it on the phone too so both agree.
    public static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    public static func evaluate(entitlement: Entitlement, plansThisMonth: Int, now: Date = Date()) -> PlanAllowance {
        let tier = entitlement.effectiveTier(now: now)
        let used = max(0, plansThisMonth)
        guard let limit = tier.monthlyPlanLimit else {
            return PlanAllowance(tier: tier, usedThisMonth: used, monthlyLimit: nil, remaining: nil, lockReason: nil)
        }
        let remaining = max(0, limit - used)
        let reason: PlanLockReason?
        if tier == .free {
            reason = .noPass
        } else {
            reason = remaining > 0 ? nil : .monthlyLimit
        }
        return PlanAllowance(tier: tier, usedThisMonth: used, monthlyLimit: limit, remaining: remaining, lockReason: reason)
    }

    /// Same as above, counting the plans whose creation dates fall in the month of `now`.
    public static func evaluate(
        entitlement: Entitlement, planDates: [Date], now: Date = Date(), calendar: Calendar = utcCalendar
    ) -> PlanAllowance {
        evaluate(entitlement: entitlement, plansThisMonth: count(planDates, inMonthOf: now, calendar: calendar), now: now)
    }

    /// How many of `dates` fall in the same calendar month (and year) as `now`.
    public static func count(_ dates: [Date], inMonthOf now: Date, calendar: Calendar = utcCalendar) -> Int {
        dates.filter { calendar.isDate($0, equalTo: now, toGranularity: .month) }.count
    }
}
