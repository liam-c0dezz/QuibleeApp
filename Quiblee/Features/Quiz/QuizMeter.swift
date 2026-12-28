import SwiftUI
import QuibleeCore

/// The live read-out in the quiz, on a frosted card: how much this reel matters (0 to 100) as
/// a big ink number over a sun-yellow bar, and the size of plan that score leads to, in words.
/// Both change while the person answers: the number rolls to its new value, the bar fills and
/// the plan size slides in from below.
struct QuizMeter: View {
    let importance: Int
    let intensity: PlanIntensity

    private static let fullScore = 100.0

    private var planSize: String {
        "\(LocalPlanGenerator.stepCount(for: intensity))-step plan"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            HStack(alignment: .firstTextBaseline, spacing: QSpace.m) {
                QNumberTicker(importance, style: .numeral, color: QColor.ink, haptic: false)
                VStack(alignment: .leading, spacing: QSpace.xxs) {
                    Text("importance")
                    Text(planSize)
                        .qSlideSwap(intensity, from: .bottom)
                }
                .qText(.caption, color: QColor.textSecondary)
            }
            QProgressBar(value: Double(importance) / Self.fullScore, tint: QColor.bright, height: 12)
                .accessibilityHidden(true)
        }
        .padding(QSpace.plinthCompact)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab)
        .qJelly(trigger: intensity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Importance \(importance) of 100. It gets a \(planSize).")
    }
}

/// The line of text that answers each pick.
enum QuizVoice {
    private static let scaleLines = [
        "Okay, barely.", "A little. Noted.", "Middle of the road.", "Ooh, that matters.", "Yes! Top of the list."
    ]
    /// Indexed by the "when would you start" answer, 1 (someday) to 4 (today).
    private static let whenLines = ["Someday is honest.", "This month. Okay.", "This week works.", "Today! Love it."]

    /// Shorter end labels for the two scales than the ones the scoring model carries.
    static func scaleEnds(for question: QuizQuestion, low: String, high: String) -> (low: String, high: String) {
        switch question.id {
        case "q_pull": return ("Barely", "Hard")
        case "q_fit": return ("Not close", "Exactly it")
        default: return (low, high)
        }
    }

    static func line(for question: QuizQuestion, answer: Int, areaTitle: String) -> String {
        switch question.kind {
        case .scale:
            return pick(scaleLines, at: answer - question.range.lowerBound) ?? "Noted."
        case .area:
            return "\(areaTitle). Good home for it."
        case .choice:
            switch question.id {
            case "q_when": return pick(whenLines, at: answer - question.range.lowerBound) ?? "Got it."
            case "q_time": return "Small is good. Small gets done."
            default: return "I will put it there."
            }
        }
    }

    private static func pick<Value>(_ values: [Value], at index: Int) -> Value? {
        values.indices.contains(index) ? values[index] : nil
    }
}
