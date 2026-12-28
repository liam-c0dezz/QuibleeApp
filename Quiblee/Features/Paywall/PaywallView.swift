import SwiftUI

/// The paywall as a sheet over the sky map, on a dusk sky. "Not now" and a swipe down both
/// close it; the reel stays saved as a cloud. `onUnlocked` runs once plans can be written.
@MainActor
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    private let context: PaywallContext
    private let onUnlocked: () -> Void

    private static let sky = QSky.dusk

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
        .qSky(Self.sky, clouds: 4)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(Self.sky.gradient)
    }
}
