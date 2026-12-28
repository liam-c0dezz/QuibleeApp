import SwiftUI

/// Slide 1: welcome, on a dawn sky. Quib waves from the trailing side over the sun-and-cloud
/// picture, with one way forward.
@MainActor
struct OnbWelcomeScreen: View {
    @Environment(\.qSky) private var sky
    private static let quibSize: CGFloat = 220

    var body: some View {
        OnbSlide(
            "Your saved reels are weather.",
            sub: "I am Quib. I hold what you save, then let it rain as small steps you can do today.",
            pose: .wave, size: Self.quibSize, side: .trailing, art: .sunCloud
        ) {
            EmptyView()
        } actions: {
            OnbContinue("Check my forecast")
                .qAppear(index: 3)
            Text("Takes about a minute. No account needed.")
                .qText(.caption, color: sky.onSky.opacity(0.7))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .qAppear(index: 4)
        }
    }
}
