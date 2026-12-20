import SwiftUI

/// The paywall as a bottom sheet over the map. "Not now" and a swipe down both close it; the
/// reel stays saved and locked on the map. `onUnlocked` runs once plans can be written.
@MainActor
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    private let context: PaywallContext
    private let onUnlocked: () -> Void

    init(context: PaywallContext, onUnlocked: @escaping () -> Void = {}) {
        self.context = context
        self.onUnlocked = onUnlocked
    }

    var body: some View {
        PaywallContent(
            context: context,
            topInset: QSpace.l,
            onDismiss: { dismiss() },
            onUnlocked: {
                onUnlocked()
                dismiss()
            }
        )
        .background(QGround())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(QGradient.ground)
    }
}
