import SwiftUI
import StoreKit
import QuibleeCore

/// One pass as a card: its name, what it gives, and its price from StoreKit. The selected
/// card is white with ink text. A pass the person already has reads "Your pass" and is off.
@MainActor
struct PaywallTierCard: View {
    let name: String
    let detail: String
    let product: Product?
    let isSelected: Bool
    let isCurrent: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var ink: Color { isSelected ? QColor.ink : QColor.textPrimary }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: QSpace.m) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(name)
                        .font(.system(.title3, weight: .black))
                        .foregroundStyle(ink)
                    Text(isCurrent ? "Your pass \u{00B7} \(detail)" : detail)
                        .qText(.caption, color: isSelected ? QColor.ink.opacity(0.8) : QColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                        .contentTransition(.opacity)
                }
                Spacer(minLength: QSpace.s)
                price
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? QGradient.white : QGradient.card)
                    .shadow(color: Color.black.opacity(0.35), radius: 12, x: 0, y: 6)
            }
        }
        .buttonStyle(QPressableStyle(haptic: nil))
        .disabled(isCurrent || product == nil)
        .opacity(isCurrent ? 0.55 : 1)
        .qSquash(trigger: isSelected, intensity: 0.4)
        .animation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion), value: isSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private var price: some View {
        if let product {
            VStack(alignment: .trailing, spacing: 2) {
                Text(product.displayPrice)
                    .font(.system(.headline, design: .monospaced, weight: .black))
                    .foregroundStyle(ink)
                    .contentTransition(.numericText())
                Text(PaywallPricing.perLine(product))
                    .qText(.label, color: ink.opacity(0.7))
            }
        } else {
            Text("Not available")
                .qText(.caption, color: QColor.textMuted)
        }
    }

    private var accessibilityText: String {
        let priceText = product.map { "\($0.displayPrice) \(PaywallPricing.perLine($0))" } ?? "not available"
        return "\(name), \(priceText), \(detail)\(isCurrent ? ", your pass" : "")"
    }
}

/// Shown while StoreKit is answering.
@MainActor
struct PaywallLoadingState: View {
    var body: some View {
        QSlab(tone: .slab, padding: QSpace.plinthCompact) {
            VStack(alignment: .leading, spacing: QSpace.xxs) {
                Text("Asking the App Store for prices").qText(.bodyStrong)
                Text("This takes a moment.").qText(.caption)
            }
        }
        .qPulse(active: true, scale: 1.015)
        .accessibilityElement(children: .combine)
    }
}

/// Shown when no products came back: says so plainly and offers a retry.
@MainActor
struct PaywallUnavailableState: View {
    private let message: String
    private let retry: () -> Void
    @State private var attempts = 0

    init(message: String, retry: @escaping () -> Void) {
        self.message = message
        self.retry = retry
    }

    var body: some View {
        QSlab(tone: .slab, padding: QSpace.plinthCompact) {
            VStack(alignment: .leading, spacing: QSpace.s) {
                Text("Prices did not load").qText(.bodyStrong)
                Text(message).qText(.caption)
                    .fixedSize(horizontal: false, vertical: true)
                QPillButton("Try again", icon: .arrowPath, style: .secondary, fullWidth: false) {
                    attempts += 1
                    retry()
                }
            }
        }
        .qShake(trigger: attempts)
        .qAppear(index: 3)
    }
}
