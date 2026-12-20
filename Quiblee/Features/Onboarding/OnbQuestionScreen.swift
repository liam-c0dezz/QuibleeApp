import SwiftUI

/// Screens 4, 5, 7 and 8: one of the four questions. Quib stands in a top corner, on the
/// leading side for odd questions and the trailing side for even ones, says the question,
/// then reacts to the answer with a new line and pose.
@MainActor
struct OnbQuestionScreen: View {
    let index: Int
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var question: OnbQuestion {
        OnbQuestion.all.indices.contains(index) ? OnbQuestion.all[index] : OnbQuestion.all[0]
    }

    private var pick: Int? { model.pick(forQuestion: index) }

    var body: some View {
        OnbAskLayout(
            question.line(for: pick), pose: question.pose(for: pick), onTrailing: index % 2 == 1
        ) {
            VStack(alignment: .leading, spacing: QSpace.s) {
                OnbKicker("Question \(index + 1) of \(OnbQuestion.all.count)")
                OnbHeading(question.prompt)
                    .frame(minHeight: 66, alignment: .topLeading)
            }
            VStack(spacing: QSpace.m) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { option, title in
                    row(title, option: option)
                        .qAppear(index: option + 2)
                }
            }
        } actions: {
            OnbContinue(isEnabled: pick != nil)
        }
    }

    private func row(_ title: String, option: Int) -> some View {
        let isSelected = pick == option
        return OnbChoiceCard(isSelected: isSelected, accessibilityText: title) {
            model.answer(question: index, option: option)
        } label: {
            HStack(spacing: QSpace.m) {
                Text(title)
                    .qText(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                QIconView(.check, size: 20)
                    .opacity(isSelected ? 1 : 0)
                    .scaleEffect(isSelected || reduceMotion ? 1 : 0.4)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(QColor.ink)
            .padding(.horizontal, QSpace.l)
            .padding(.vertical, QSpace.s)
        }
    }
}
