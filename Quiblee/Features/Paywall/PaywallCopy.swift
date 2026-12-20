import Foundation
import StoreKit
import QuibleeCore

/// Legal links, in one place. Placeholders until the founder publishes the real pages.
enum PaywallLinks {
    static let terms = URL(string: "https://quiblee.app/terms")
    static let privacy = URL(string: "https://quiblee.app/privacy")
}

/// Headline and supporting line for why the paywall is shown.
///
/// - A Starter pass that has used this month's plans: says so, and points at Unlimited.
/// - Otherwise: saving reels is free, a plan needs a pass. When a reel is waiting, it says the
///   reel is already saved on the map.
struct PaywallCopy {
    let headline: String
    let subhead: String
    let dismissTitle = "Not now"

    init(context: PaywallContext, lock: PlanLockReason?) {
        let limit = Entitlement.Tier.starterMonthlyPlans
        let savedLine: String
        switch context {
        case .allowanceReached, .waitingReel: savedLine = "Your reel is saved on the map. "
        case .onboarding, .settings: savedLine = ""
        }
        if lock == .monthlyLimit {
            headline = "You have used this month's \(limit) plans."
            subhead = savedLine + "Unlimited turns every reel into a plan. Starter plans come back on the 1st."
        } else {
            headline = "Turn reels into plans."
            subhead = savedLine + "Sending reels is free. A plan needs a pass."
        }
    }
}

/// Words and numbers derived from real StoreKit products. No price is ever written by hand.
enum PaywallPricing {
    /// "year", "month", "3 months". Nil for products that do not renew.
    static func periodWord(_ product: Product) -> String? {
        guard let period = product.subscription?.subscriptionPeriod else { return nil }
        let value = period.value
        let unit: String
        switch period.unit {
        case .day: unit = "day"
        case .week: unit = "week"
        case .month: unit = "month"
        case .year: unit = "year"
        @unknown default: return nil
        }
        return value == 1 ? unit : "\(value) \(unit)s"
    }

    /// "a month", "a year", "every 3 months": the small line under a price.
    static func perLine(_ product: Product) -> String {
        guard let period = periodWord(product) else { return "once" }
        return period.contains(" ") ? "every \(period)" : "a \(period)"
    }

    /// The pass's name for a product.
    static func passName(_ product: Product) -> String {
        switch ProductCatalog.tier(forProduct: product.id) {
        case .starter: return "Starter"
        case .unlimited: return "Unlimited"
        case .free, .none: return product.displayName
        }
    }

    /// The purchase button's words: the trial when there is one, otherwise "Continue".
    static func buttonTitle(trial: String?) -> String {
        trial.map { "Start \($0) free" } ?? "Continue"
    }

    /// The auto-renew statement required next to the purchase button.
    static func terms(for product: Product, trial: String?) -> String {
        let period = periodWord(product) ?? "period"
        let name = passName(product)
        let price = "\(product.displayPrice) per \(period)"
        let start = trial.map { "After the \($0) free trial, \(name) costs \(price)." } ?? "\(name) costs \(price)."
        return start
            + " Payment is charged to your Apple ID account. The subscription renews automatically"
            + " unless it is cancelled at least 24 hours before the end of the current period."
            + " Manage or cancel any time in your Apple ID settings."
    }
}
