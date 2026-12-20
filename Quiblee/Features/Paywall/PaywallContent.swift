import SwiftUI
import StoreKit
import QuibleeCore

/// The paywall itself, used by the sheet over the map (`PaywallView`) and by onboarding.
///
/// Top to bottom: "Turn reels into plans." with Quib in the corner, the line "Sending reels is
/// free. A plan needs a pass.", a Monthly/Yearly switch, the Starter and Unlimited cards, one
/// bright button, "Not now", and the small print with Restore, Terms and Privacy.
///
/// In plain logic:
/// - Every price comes from StoreKit (`displayPrice`); none is written here.
/// - "7 days free" is shown only when the yearly Unlimited product really carries a free-trial
///   introductory offer the person can still use (`StoreService.trialLength(of:)`).
/// - A Starter pass that has used this month's plans sees that said plainly, with Unlimited
///   picked and its own Starter card marked "Your pass".
/// - Buying goes through `StoreService.purchase`; once plans can be written, `onUnlocked` runs.
@MainActor
struct PaywallContent: View {
    @Environment(AppState.self) private var app
    @Environment(StoreService.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let context: PaywallContext
    private let topInset: CGFloat
    private let onDismiss: () -> Void
    private let onUnlocked: () -> Void
    @State private var billing = 1
    @State private var tier: Entitlement.Tier = .unlimited
    @State private var trial: String?
    @State private var isRestoring = false
    @State private var didUnlock = false

    private static let mascotSize: CGFloat = 92

    init(
        context: PaywallContext,
        topInset: CGFloat = QSpace.l,
        onDismiss: @escaping () -> Void,
        onUnlocked: @escaping () -> Void
    ) {
        self.context = context
        self.topInset = topInset
        self.onDismiss = onDismiss
        self.onUnlocked = onUnlocked
    }

    private var lock: PlanLockReason? { app.lastPlanLock ?? app.planAllowance.lockReason }
    private var copy: PaywallCopy { PaywallCopy(context: context, lock: lock) }
    private var isYearly: Bool { billing == 1 }
    private var hasProducts: Bool { !store.products.isEmpty }
    private var selected: Product? { product(for: tier) }
    /// The trial only belongs to yearly Unlimited.
    private var selectedTrial: String? { tier == .unlimited && isYearly ? trial : nil }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: QSpace.l) {
                header
                if hasProducts {
                    billingSwitch
                        .qAppear(index: 2)
                    tierCards
                } else if store.isLoading {
                    PaywallLoadingState()
                        .transition(.opacity)
                } else {
                    PaywallUnavailableState(message: store.message ?? "The App Store did not answer. Check your connection.") {
                        store.message = nil
                        Task { await store.loadProducts() }
                    }
                }
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, topInset)
            .padding(.bottom, QSpace.l)
            .animation(QMotion.reduced(QMotion.settle, reduceMotion: reduceMotion), value: hasProducts)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .qMascotOverlay(alignment: .topTrailing) {
            QMascot(pose: .proud, size: Self.mascotSize, entrance: .peekTrailing, facing: .leading)
                .padding(.trailing, QSpace.m)
                .padding(.top, topInset - QSpace.s)
        }
        .task { await prepare() }
        .task(id: store.unlimitedYearly?.id) { await loadTrial() }
        .onChange(of: app.canGeneratePlan) { _, canGenerate in
            if canGenerate { unlock() }
        }
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            Text(copy.headline)
                .qText(.title)
                .fixedSize(horizontal: false, vertical: true)
                .qAppear(index: 0)
            Text(copy.subhead)
                .qText(.body, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .qAppear(index: 1)
        }
        .padding(.trailing, Self.mascotSize)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var billingSwitch: some View {
        QSegmented(["Monthly", yearlyLabel], selection: $billing)
            .accessibilityLabel("Billing")
    }

    private var yearlyLabel: String {
        guard let percent = store.yearlySavingPercent(for: tier) else { return "Yearly" }
        return "Yearly \u{00B7} save \(percent)%"
    }

    private var tierCards: some View {
        VStack(spacing: 12) {
            PaywallTierCard(
                name: "Starter",
                detail: "\(Entitlement.Tier.starterMonthlyPlans) plans a month",
                product: product(for: .starter),
                isSelected: tier == .starter,
                isCurrent: app.passTier == .starter,
                action: { pick(.starter) }
            )
            .qAppear(index: 3)
            PaywallTierCard(
                name: "Unlimited",
                detail: unlimitedDetail,
                product: product(for: .unlimited),
                isSelected: tier == .unlimited,
                isCurrent: app.passTier == .unlimited,
                action: { pick(.unlimited) }
            )
            .qAppear(index: 4)
        }
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: billing)
    }

    private var unlimitedDetail: String {
        if isYearly, let trial { return "Every reel \u{00B7} \(trial) free" }
        return "Every reel, no cap"
    }

    // MARK: Pinned actions

    private var actions: some View {
        VStack(spacing: QSpace.s) {
            if let message = store.message, hasProducts {
                Text(message)
                    .qText(.caption, color: QColor.bright)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
            QPillButton(purchaseTitle, style: .accent, haptic: .navigate) {
                Task { await buy() }
            }
            .shineSweep(active: selected != nil && store.purchasing == nil)
            .disabled(selected == nil || store.purchasing != nil || app.passTier == tier)
            QPillButton(copy.dismissTitle, style: .quiet, haptic: .navigate, action: onDismiss)
            PaywallSmallPrint(product: selected, trial: selectedTrial, isRestoring: isRestoring) {
                Task { await restore() }
            }
        }
        .padding(.horizontal, QSpace.margin)
        .padding(.top, QSpace.m)
        .padding(.bottom, QSpace.s)
        .background(QColor.groundDeep.ignoresSafeArea(edges: .bottom))
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: store.message)
    }

    private var purchaseTitle: String {
        if store.purchasing != nil { return "Opening the App Store" }
        return PaywallPricing.buttonTitle(trial: selectedTrial)
    }

    // MARK: Store

    private func product(for tier: Entitlement.Tier) -> Product? {
        switch (tier, isYearly) {
        case (.starter, true): return store.starterYearly
        case (.starter, false): return store.starterMonthly
        case (.unlimited, true): return store.unlimitedYearly
        case (.unlimited, false): return store.unlimitedMonthly
        case (.free, _): return nil
        }
    }

    private func pick(_ next: Entitlement.Tier) {
        guard next != tier else { return }
        QHaptics.shared.play(.select)
        qWithAnimation(QMotion.bouncy, reduceMotion: reduceMotion) { tier = next }
    }

    private func prepare() async {
        await store.loadProducts()
    }

    private func loadTrial() async {
        guard let yearly = store.unlimitedYearly else {
            trial = nil
            return
        }
        trial = await store.trialLength(of: yearly)
    }

    private func buy() async {
        guard let selected else { return }
        store.message = nil
        let unlocked = await store.purchase(selected)
        if unlocked && app.canGeneratePlan { unlock() }
    }

    private func unlock() {
        guard !didUnlock else { return }
        didUnlock = true
        QHaptics.shared.play(.success)
        onUnlocked()
    }

    private func restore() async {
        isRestoring = true
        store.message = nil
        await store.restore()
        isRestoring = false
        if app.canGeneratePlan { unlock() }
    }
}

/// The auto-renew terms, then Restore purchases, Terms and Privacy.
@MainActor
private struct PaywallSmallPrint: View {
    let product: Product?
    let trial: String?
    let isRestoring: Bool
    let onRestore: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let product {
                Text(PaywallPricing.terms(for: product, trial: trial))
                    .font(.caption2)
                    .foregroundStyle(QColor.textMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: QSpace.l) {
                Button(action: onRestore) {
                    link(isRestoring ? "Restoring" : "Restore purchases")
                }
                .buttonStyle(QPressableStyle(haptic: .navigate))
                .disabled(isRestoring)
                .accessibilityLabel("Restore purchases")
                if let terms = PaywallLinks.terms {
                    Link(destination: terms) { link("Terms") }
                        .accessibilityLabel("Terms, opens in browser")
                }
                if let privacy = PaywallLinks.privacy {
                    Link(destination: privacy) { link("Privacy") }
                        .accessibilityLabel("Privacy, opens in browser")
                }
            }
        }
    }

    private func link(_ title: String) -> some View {
        Text(title)
            .qText(.caption, color: QColor.blueLight)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }
}
