import SwiftUI
import StoreKit
import QuibleeCore

/// The paywall itself, used by the sheet over the map (`PaywallView`) and by onboarding.
///
/// Top to bottom: a picture (an umbrella, or a rainbow once Drizzle is used up) floating on
/// the sky, then one frosted white sheet holding the headline "Rain needs a pass.", the
/// supporting line, a Monthly/Yearly switch and the Drizzle and Downpour cards. Pinned under
/// it on a white bar: one sun-yellow button, "Not now", and the small print with Restore,
/// Terms and Privacy. No mascot. Every word sits on white, so the text is ink on any sky; the
/// host puts the sky behind it (`PaywallView` uses dusk).
///
/// Drizzle and Downpour are only the names shown. Drizzle is the Starter pass (10 plans a
/// calendar month) and Downpour the Unlimited pass; product ids, prices and limits are unchanged.
///
/// In plain logic:
/// - Every price comes from StoreKit (`displayPrice`); none is written here.
/// - "7 days free" is shown only when the yearly Unlimited product really carries a free-trial
///   introductory offer the person can still use (`StoreService.trialLength(of:)`).
/// - A Drizzle pass that has used this month's plans sees that said plainly, with Downpour
///   picked and its own Drizzle card marked "Your pass".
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

    private static let artSize: CGFloat = 124
    private static let noAnswer = "The App Store did not answer. Check your connection."
    private static let sheetRadius: CGFloat = 32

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
            VStack(spacing: QSpace.m) {
                QArtView(copy.art, size: Self.artSize)
                    .frame(maxWidth: .infinity)
                sheet
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, topInset)
            .padding(.bottom, QSpace.l)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .task { await prepare() }
        .task(id: store.unlimitedYearly?.id) { await loadTrial() }
        .onChange(of: app.canGeneratePlan) { _, canGenerate in
            if canGenerate { unlock() }
        }
    }

    // MARK: Pieces

    /// The frosted sheet: headline, supporting line, billing switch and the two passes.
    private var sheet: some View {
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
                PaywallUnavailableState(message: store.message ?? Self.noAnswer) {
                    store.message = nil
                    Task { await store.loadProducts() }
                }
            }
        }
        .padding(QSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab, radius: Self.sheetRadius)
        .animation(QMotion.reduced(QMotion.settle, reduceMotion: reduceMotion), value: hasProducts)
    }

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
                name: PassName.starter,
                detail: "\(Entitlement.Tier.starterMonthlyPlans) plans a month",
                product: product(for: .starter),
                isSelected: tier == .starter,
                isCurrent: app.passTier == .starter,
                action: { pick(.starter) }
            )
            .qAppear(index: 3)
            PaywallTierCard(
                name: PassName.unlimited,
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
        if isYearly, let trial { return "Unlimited plans \u{00B7} \(trial) free" }
        return "Unlimited plans, no monthly limit"
    }

    // MARK: Pinned actions

    private var actions: some View {
        VStack(spacing: QSpace.s) {
            if let message = store.message, hasProducts {
                Text(message)
                    .qText(.caption, color: QColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
            QPillButton(purchaseTitle, style: .accent, haptic: .navigate) {
                Task { await buy() }
            }
            .disabled(selected == nil || store.purchasing != nil || app.passTier == tier)
            QPillButton(copy.dismissTitle, style: .quiet, haptic: .navigate, action: onDismiss)
            PaywallSmallPrint(product: selected, trial: selectedTrial, isRestoring: isRestoring) {
                Task { await restore() }
            }
        }
        .padding(.horizontal, QSpace.margin)
        .padding(.top, QSpace.m)
        .padding(.bottom, QSpace.s)
        .background { actionBar }
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: store.message)
    }

    /// The white bar the pinned buttons sit on, rounded at the top, down to the screen's edge.
    private var actionBar: some View {
        UnevenRoundedRectangle(
            topLeadingRadius: Self.sheetRadius, bottomLeadingRadius: 0,
            bottomTrailingRadius: 0, topTrailingRadius: Self.sheetRadius, style: .continuous
        )
        .fill(QGradient.white)
        .shadow(color: QColor.ink.opacity(0.18), radius: 16, x: 0, y: -6)
        .ignoresSafeArea(edges: .bottom)
    }

    private var purchaseTitle: String {
        if store.purchasing != nil { return "Opening the App Store" }
        return PaywallPricing.buttonTitle(tier: tier, trial: selectedTrial)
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
                    .foregroundStyle(QColor.textSecondary)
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
            .qText(.caption, color: QColor.blueDeep)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }
}
