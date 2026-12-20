import Foundation
import Observation
import StoreKit
import QuibleeCore

/// Everything to do with buying a Quiblee pass, using StoreKit 2.
///
/// In plain logic: load the four products (Starter and Unlimited, each monthly or yearly), let
/// the person buy one, and whenever the App Store says they own something, tell `AppState`.
/// With no server configured, the App Store's word sets the pass on the phone. With a server,
/// the signed transaction is handed to the server, and only the server's answer is applied:
/// the phone never unlocks plans on its own.
@MainActor
@Observable
final class StoreService {
    private(set) var products: [Product] = []
    private(set) var isLoading = false
    /// The product id currently being bought, for a button's busy state.
    private(set) var purchasing: String?
    var message: String?

    private weak var app: AppState?
    private var backend: ReelBackend = LocalBackend()
    private var updates: Task<Void, Never>?

    var starterMonthly: Product? { product(ProductCatalog.starterMonthly) }
    var starterYearly: Product? { product(ProductCatalog.starterYearly) }
    var unlimitedMonthly: Product? { product(ProductCatalog.unlimitedMonthly) }
    var unlimitedYearly: Product? { product(ProductCatalog.unlimitedYearly) }

    /// Compatibility for screens written for the old "Plus" pass: Unlimited yearly.
    var yearly: Product? { unlimitedYearly }
    /// Compatibility for screens written for the old "Plus" pass: Unlimited monthly.
    var monthly: Product? { unlimitedMonthly }

    func product(_ id: String) -> Product? {
        products.first { $0.id == id }
    }

    /// The monthly and yearly products of one tier that loaded, yearly first.
    func passProducts(for tier: Entitlement.Tier) -> [Product] {
        products
            .filter { ProductCatalog.tier(forProduct: $0.id) == tier }
            .sorted { ProductCatalog.isYearly($0.id) && !ProductCatalog.isYearly($1.id) }
    }

    /// Call once at launch.
    func start(app: AppState, backend: ReelBackend) async {
        self.app = app
        self.backend = backend
        if updates == nil {
            updates = Task { [weak self] in
                for await result in Transaction.updates {
                    await self?.handle(result)
                }
            }
        }
        await loadProducts()
        await refreshEntitlement()
    }

    func loadProducts() async {
        guard products.isEmpty, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await Product.products(for: ProductCatalog.all)
            products = loaded.sorted { $0.price > $1.price }
        } catch {
            message = "The store is not reachable right now."
        }
    }

    /// Returns true when the purchase went through and a pass is now active.
    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        guard purchasing == nil else { return false }
        purchasing = product.id
        defer { purchasing = nil }
        do {
            switch try await product.purchase() {
            case .success(let result):
                await handle(result)
                return app?.hasActivePass ?? false
            case .pending:
                message = "Waiting for approval. Your pass starts as soon as it is approved."
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            message = "The purchase did not go through. You were not charged."
            return false
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            if app?.hasActivePass != true {
                message = "No earlier purchase was found on this Apple ID."
            }
        } catch {
            message = "Could not reach the App Store to restore."
        }
    }

    /// Reads what the App Store says is owned right now and applies it (see the type comment).
    func refreshEntitlement() async {
        guard let app else { return }
        let owned = await bestOwnedPass()
        guard app.usesServer else {
            app.applyEntitlement(owned?.entitlement ?? .free)
            return
        }
        guard let owned else {
            await app.refreshPassFromServer()
            return
        }
        do {
            let confirmed = try await backend.syncEntitlement(signedTransaction: owned.signed)
            app.applyEntitlement(confirmed)
        } catch {
            message = "Your purchase is safe. Plans unlock as soon as Quiblee confirms it. Try Restore if it takes long."
        }
    }

    /// The best pass the App Store reports: an active one over an ended one, Unlimited over
    /// Starter, then the later end date.
    private func bestOwnedPass() async -> (entitlement: Entitlement, signed: String)? {
        var best: (entitlement: Entitlement, signed: String)?
        let now = Date()
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil,
                  let tier = ProductCatalog.tier(forProduct: transaction.productID) else { continue }
            let candidate = Entitlement(tier: tier, productId: transaction.productID, expiresAt: transaction.expirationDate)
            if best.map({ Self.isBetter(candidate, than: $0.entitlement, now: now) }) ?? true {
                best = (candidate, result.jwsRepresentation)
            }
        }
        return best
    }

    private static func isBetter(_ lhs: Entitlement, than rhs: Entitlement, now: Date) -> Bool {
        let left = (lhs.isActive(now: now) ? 1 : 0, lhs.tier.rank, lhs.expiresAt ?? .distantPast)
        let right = (rhs.isActive(now: now) ? 1 : 0, rhs.tier.rank, rhs.expiresAt ?? .distantPast)
        return left > right
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else {
            message = "That purchase could not be verified."
            return
        }
        await transaction.finish()
        await refreshEntitlement()
    }

    // MARK: Price copy

    /// "$3.33" for a yearly plan shown per month.
    func monthlyEquivalent(of product: Product) -> String? {
        guard let period = product.subscription?.subscriptionPeriod, period.unit == .year else { return nil }
        let perMonth = product.price / Decimal(12 * period.value)
        return perMonth.formatted(product.priceFormatStyle)
    }

    /// Whole percent saved by paying yearly instead of twelve monthly payments, for one tier.
    func yearlySavingPercent(for tier: Entitlement.Tier) -> Int? {
        let pair: (yearly: Product?, monthly: Product?)
        switch tier {
        case .starter: pair = (starterYearly, starterMonthly)
        case .unlimited: pair = (unlimitedYearly, unlimitedMonthly)
        case .free: return nil
        }
        guard let yearly = pair.yearly, let monthly = pair.monthly, monthly.price > 0 else { return nil }
        let twelve = monthly.price * 12
        let saving = (twelve - yearly.price) / twelve
        let percent = NSDecimalNumber(decimal: saving * 100).intValue
        return percent > 0 ? percent : nil
    }

    /// Compatibility for screens written for the old "Plus" pass: the Unlimited saving.
    var yearlySavingPercent: Int? { yearlySavingPercent(for: .unlimited) }

    /// "7 days" when the product has a free trial the person is still eligible for.
    func trialLength(of product: Product) async -> String? {
        guard let subscription = product.subscription,
              let offer = subscription.introductoryOffer,
              offer.paymentMode == .freeTrial,
              await subscription.isEligibleForIntroOffer else { return nil }
        let count = offer.period.value
        switch offer.period.unit {
        case .day: return count == 1 ? "1 day" : "\(count) days"
        case .week: return count == 1 ? "7 days" : "\(count) weeks"
        case .month: return count == 1 ? "1 month" : "\(count) months"
        case .year: return count == 1 ? "1 year" : "\(count) years"
        @unknown default: return nil
        }
    }
}
