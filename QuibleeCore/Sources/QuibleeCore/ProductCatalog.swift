import Foundation

/// App Store product identifiers, in one place. They must match App Store Connect exactly,
/// and `supabase/functions/_shared/allowance.ts` must list the same four.
///
/// Prices are never written in code: StoreKit supplies them. The intended App Store prices are
/// Starter $3.99 a month or $29.99 a year (10 plans per calendar month), and Unlimited $7.99 a
/// month or $39.99 a year with a 7-day free trial on the yearly (no cap). The trial is an
/// introductory offer configured in App Store Connect, not here.
public enum ProductCatalog {
    public static let starterMonthly = "quiblee_starter_monthly"
    public static let starterYearly = "quiblee_starter_yearly"
    public static let unlimitedMonthly = "quiblee_unlimited_monthly"
    public static let unlimitedYearly = "quiblee_unlimited_yearly"

    public static let all = [starterMonthly, starterYearly, unlimitedMonthly, unlimitedYearly]

    /// The tier a product unlocks, or nil for a product that is not ours.
    public static func tier(forProduct productId: String) -> Entitlement.Tier? {
        switch productId {
        case starterMonthly, starterYearly: return .starter
        case unlimitedMonthly, unlimitedYearly: return .unlimited
        default: return nil
        }
    }

    public static func isYearly(_ productId: String) -> Bool {
        productId == starterYearly || productId == unlimitedYearly
    }

    /// Compatibility for screens written for the old single "Plus" pass.
    @available(*, deprecated, renamed: "unlimitedYearly")
    public static let yearly = unlimitedYearly
    /// Compatibility for screens written for the old single "Plus" pass.
    @available(*, deprecated, renamed: "unlimitedMonthly")
    public static let monthly = unlimitedMonthly
}

/// Compatibility for screens written for the old "3 free plans" rule. Free now has no plans.
@available(*, deprecated, message: "Free has no plans. Use PlanAllowance.")
public enum FreeAllowance {
    public static let plans = 0
}
