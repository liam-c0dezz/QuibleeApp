import SwiftUI

/// Slide 8: pick the time of day for the one daily nudge, on a dusk sky. Quib, on the leading
/// side, nods at the pick.
@MainActor
struct OnbSlotScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        OnbSlide(
            "When should your forecast arrive?", sub: "One nudge a day with the drops waiting for you.",
            pose: model.slot == nil ? .idle : .cheer, side: .leading, art: .clock
        ) {
            VStack(spacing: QSpace.m) {
                ForEach(Array(OnbSlot.all.enumerated()), id: \.offset) { index, slot in
                    OnbChoiceRow(
                        OnbOption(title: slot.title, detail: slot.detail), isSelected: model.slot == index
                    ) {
                        model.chooseSlot(index)
                    }
                    .qAppear(index: index + 2)
                }
            }
        } actions: {
            OnbContinue(isEnabled: model.slot != nil)
        }
    }
}
