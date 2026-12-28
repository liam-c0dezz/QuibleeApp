import SwiftUI

/// Slide 9: the last slide, on a night sky. There is no skip: the one button saves everything
/// and opens the app.
@MainActor
struct OnbReadyScreen: View {
    private let onFinish: () -> Void

    private static let quibSize: CGFloat = 230

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        OnbSlide(
            "Send your first reel.", sub: "Paste one link. I will hold it as your first cloud.",
            pose: .wave, size: Self.quibSize, side: .center, art: .link
        ) {
            EmptyView()
        } actions: {
            OnbMainButton("Add my first reel", icon: .plus, haptic: nil, action: onFinish)
                .qAppear(index: 4)
        }
    }
}
