import SwiftUI

/// Screen 13: pick the time of day for the one daily nudge. Quib, on the leading side, nods
/// at the pick.
@MainActor
struct OnbSlotScreen: View {
    @Environment(OnboardingModel.self) private var model

    private var line: String {
        guard let index = model.slot, OnbSlot.all.indices.contains(index) else {
            return "I only nudge once a day."
        }
        return "\(OnbSlot.all[index].title). I will keep it small."
    }

    var body: some View {
        OnbAskLayout(line, pose: model.slot == nil ? .think : .proud, onTrailing: false) {
            OnbHeading("When do you have a few minutes?")
            VStack(spacing: QSpace.m) {
                ForEach(Array(OnbSlot.all.enumerated()), id: \.offset) { index, slot in
                    row(slot, index: index)
                        .qAppear(index: index + 1)
                }
            }
        } actions: {
            OnbContinue(isEnabled: model.slot != nil)
        }
    }

    private func row(_ slot: OnbSlot, index: Int) -> some View {
        OnbChoiceCard(isSelected: model.slot == index, accessibilityText: "\(slot.title), \(slot.detail)") {
            model.chooseSlot(index)
        } label: {
            HStack(spacing: QSpace.m) {
                Text(slot.title).qText(.headline)
                Spacer(minLength: 0)
                Text(slot.detail).qText(.caption)
            }
            .padding(.horizontal, QSpace.l)
            .padding(.vertical, QSpace.s)
        }
    }
}
