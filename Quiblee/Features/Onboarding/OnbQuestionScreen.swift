import SwiftUI

/// Slides 2 to 5: one of the four questions, each on its own sky. Quib stands on the leading
/// side for the first and third and on the trailing side for the second and fourth, and hops
/// when a choice is made.
@MainActor
struct OnbQuestionScreen: View {
    let index: Int
    @Environment(OnboardingModel.self) private var model

    private let columns = [GridItem(.flexible(), spacing: QSpace.m), GridItem(.flexible(), spacing: QSpace.m)]

    private var question: OnbQuestion {
        OnbQuestion.all.indices.contains(index) ? OnbQuestion.all[index] : OnbQuestion.all[0]
    }

    private var pick: Int? { model.pick(forQuestion: index) }

    var body: some View {
        OnbSlide(
            question.title, pose: question.pose, side: index % 2 == 0 ? .leading : .trailing, art: question.art
        ) {
            if question.isGrid {
                LazyVGrid(columns: columns, spacing: QSpace.m) { rows }
            } else {
                VStack(spacing: QSpace.m) { rows }
            }
        } actions: {
            OnbContinue(isEnabled: pick != nil)
        }
    }

    private var rows: some View {
        ForEach(Array(question.options.enumerated()), id: \.offset) { option, choice in
            OnbChoiceRow(choice, isSelected: pick == option) {
                model.answer(question: index, option: option)
            }
            .qAppear(index: option + 2)
        }
    }
}
