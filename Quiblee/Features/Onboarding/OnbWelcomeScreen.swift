import SwiftUI

/// Screen 1: welcome. Quib waves over the name and one line, with one way forward.
@MainActor
struct OnbWelcomeScreen: View {
    @Environment(OnboardingModel.self) private var model

    private static let quibSize: CGFloat = 170
    private static let taglineWidth: CGFloat = 260

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: QSpace.l)
            VStack(spacing: QSpace.m + QSpace.xs) {
                OnbQuibSpot(.wave, size: Self.quibSize, entrance: .hop)
                Text("quiblee")
                    .qText(.display)
                    .accessibilityAddTraits(.isHeader)
                    .qAppear(index: 1)
                Text("Do the things you save.")
                    .qText(.headline, color: QColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: Self.taglineWidth)
                    .qAppear(index: 2)
            }
            .padding(.horizontal, QSpace.margin)
            Spacer(minLength: QSpace.l)
            OnbActions {
                QPillButton("Get started", haptic: .navigate) { model.next() }
                    .onbShine()
                    .qAppear(index: 3)
                Text("Takes about a minute. No account needed.")
                    .qText(.caption)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .qAppear(index: 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
