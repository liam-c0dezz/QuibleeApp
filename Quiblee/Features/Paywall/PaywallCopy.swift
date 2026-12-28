import SwiftUI
import StoreKit
import QuibleeCore

/// Legal links, in one place. Placeholders until the founder publishes the real pages.
enum PaywallLinks {
    static let terms = URL(string: "https://quiblee.app/terms")
    static let privacy = URL(string: "https://quiblee.app/privacy")
}

/// The names the two passes are shown under. Only the words on screen changed: the product
/// ids, the prices and the limits are the approved ones (`ProductCatalog`, `Entitlement.Tier`).
/// Starter (10 plans a calendar month) is shown as Drizzle; Unlimited is shown as Downpour.
enum PassName {
    static let starter = "Drizzle"
    static let unlimited = "Downpour"

    /// The shown name of a tier. The free tier has no pass, so it has no name.
    static func name(for tier: Entitlement.Tier) -> String? {
        switch tier {
        case .starter: return starter
        case .unlimited: return unlimited
        case .free: return nil
        }
    }
}

/// Headline and supporting line for why the paywall is shown.
///
/// - A Drizzle pass that has used this month's plans: says so, and points at Downpour.
/// - Otherwise: saving reels is free, a plan needs a pass. When a reel is waiting, it says the
///   reel is already saved as a cloud.
struct PaywallCopy {
    let headline: String
    let subhead: String
    /// The picture above the sheet: an umbrella by default, a rainbow once Drizzle is used up.
    let art: QArt
    let dismissTitle = "Not now"

    init(context: PaywallContext, lock: PlanLockReason?) {
        let limit = Entitlement.Tier.starterMonthlyPlans
        let savedLine: String
        switch context {
        case .allowanceReached, .waitingReel: savedLine = "Your reel is saved as a cloud. "
        case .onboarding, .settings: savedLine = ""
        }
        if lock == .monthlyLimit {
            headline = "\(PassName.starter) has rained its \(limit) plans this month."
            subhead = savedLine + "\(PassName.unlimited) has no monthly limit. "
                + "\(PassName.starter) plans come back on the 1st."
            art = .rainbow
        } else {
            headline = "Rain needs a pass."
            subhead = savedLine + "Saving reels is free: each one becomes a cloud. "
                + "A pass turns a cloud into a plan."
            art = .umbrella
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
        case .starter: return PassName.starter
        case .unlimited: return PassName.unlimited
        case .free, .none: return product.displayName
        }
    }

    /// The purchase button's words: the trial when there is one, otherwise "Start Drizzle"
    /// or "Start Downpour".
    static func buttonTitle(tier: Entitlement.Tier, trial: String?) -> String {
        if let trial { return "Start \(trial) free" }
        return PassName.name(for: tier).map { "Start \($0)" } ?? "Continue"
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
