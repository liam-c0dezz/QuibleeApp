import SwiftUI

/// Screen 12: pick one starting area from six cards in two columns. Quib, on the trailing
/// side, cheers the pick.
@MainActor
struct OnbAreaScreen: View {
    @Environment(OnboardingModel.self) private var model

    private static let cardHeight: CGFloat = 74
    private let columns = [GridItem(.flexible(), spacing: QSpace.m), GridItem(.flexible(), spacing: QSpace.m)]

    private var line: String {
        guard let index = model.area, OnbAreaChoice.all.indices.contains(index) else {
            return "Pick one. You can add more later."
        }
        return "\(OnbAreaChoice.all[index].title). Good place to start."
    }

    var body: some View {
        OnbAskLayout(line, pose: model.area == nil ? .think : .cheer, onTrailing: true) {
            OnbHeading("What should your reels change first?")
            LazyVGrid(columns: columns, spacing: QSpace.m) {
                ForEach(Array(OnbAreaChoice.all.enumerated()), id: \.offset) { index, area in
                    card(area, index: index)
                        .qAppear(index: index + 1)
                }
            }
        } actions: {
            OnbContinue(isEnabled: model.area != nil)
        }
    }

    private func card(_ area: OnbAreaChoice, index: Int) -> some View {
        OnbChoiceCard(isSelected: model.area == index, accessibilityText: "\(area.title), \(area.detail)") {
            model.chooseArea(index)
        } label: {
            VStack(alignment: .leading, spacing: QSpace.xs) {
                Text(area.title).qText(.headline)
                Text(area.detail).qText(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: Self.cardHeight, alignment: .leading)
            .padding(.horizontal, QSpace.m)
            .padding(.vertical, QSpace.s)
        }
    }
}
