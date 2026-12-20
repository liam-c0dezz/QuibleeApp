import Foundation

/// One question of the importance quiz. Every question is answered with one tap or one drag.
public struct QuizQuestion: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// A drag along a scale; `low` and `high` label the two ends.
        case scale(low: String, high: String)
        /// One tap on a labelled choice. The answer is `range.lowerBound + index`.
        case choice([String])
        /// One tap on a life area. The answer is the area's position, 0 ... 5.
        case area
    }

    public let id: String
    public let prompt: String
    public let kind: Kind
    public let range: ClosedRange<Int>
    public let fallback: Int
}

public struct QuizResult: Equatable, Sendable {
    /// 0 ... 100.
    public let importance: Int
    public let intensity: PlanIntensity
    public let areaKey: String
    public let anchor: DayAnchor
    /// The most minutes any single step may take.
    public let minutesPerDay: Int
    public let stepCount: Int
}

/// The importance formula. It is the same arithmetic as the server's
/// `supabase/functions/_shared/scoring.ts`; change both together.
///
/// In plain logic:
/// 1. Each scaled answer becomes a number between 0 and 1.
/// 2. Importance = 100 x (0.35 fit + 0.25 pull + 0.25 when + 0.15 time).
/// 3. Little time or low importance makes a light plan. High importance with real time
///    makes a full plan. Everything else is a steady plan.
public enum QuizScoring {
    public static let areaKeys = ["body", "mind", "craft", "home", "people", "play"]
    public static let anchors: [DayAnchor] = [.morning, .midday, .afternoon, .evening, .night, .anytime]
    public static let minutesByTime = [1: 2, 2: 10, 3: 20, 4: 45]

    public static let questions: [QuizQuestion] = [
        QuizQuestion(
            id: "q_pull", prompt: "How hard did this pull at you?",
            kind: .scale(low: "A flicker", high: "Could not look away"), range: 1...5, fallback: 3
        ),
        QuizQuestion(
            id: "q_fit", prompt: "How close is it to the life you want?",
            kind: .scale(low: "Not really me", high: "Exactly me"), range: 1...5, fallback: 3
        ),
        QuizQuestion(id: "q_area", prompt: "Where does it belong?", kind: .area, range: 0...5, fallback: 0),
        QuizQuestion(
            id: "q_when", prompt: "When would you actually start?",
            kind: .choice(["Someday", "This month", "This week", "Today"]), range: 1...4, fallback: 2
        ),
        QuizQuestion(
            id: "q_time", prompt: "How much of a day can it have?",
            kind: .choice(["2 minutes", "10 minutes", "20 minutes", "45 minutes"]), range: 1...4, fallback: 2
        ),
        QuizQuestion(
            id: "q_slot", prompt: "When in your day?",
            kind: .choice(["Morning", "Midday", "Afternoon", "Evening", "Night", "Wherever it fits"]),
            range: 0...5, fallback: 5
        )
    ]

    /// Fills gaps with each question's fallback and clamps every answer into its range.
    public static func normalized(_ answers: [String: Int]) -> [String: Int] {
        var clean: [String: Int] = [:]
        for question in questions {
            let value = answers[question.id] ?? question.fallback
            clean[question.id] = min(max(value, question.range.lowerBound), question.range.upperBound)
        }
        return clean
    }

    public static func isComplete(_ answers: [String: Int]) -> Bool {
        questions.allSatisfy { answers[$0.id] != nil }
    }

    public static func score(_ answers: [String: Int]) -> QuizResult {
        let clean = normalized(answers)
        let pullAnswer = clean["q_pull"] ?? 3
        let fitAnswer = clean["q_fit"] ?? 3
        let whenAnswer = clean["q_when"] ?? 2
        let timeAnswer = clean["q_time"] ?? 2
        let areaAnswer = clean["q_area"] ?? 0
        let slotAnswer = clean["q_slot"] ?? 5

        let pull = Double(pullAnswer - 1) / 4
        let fit = Double(fitAnswer - 1) / 4
        let when = Double(whenAnswer - 1) / 3
        let time = Double(timeAnswer - 1) / 3
        let importance = Int((100 * (0.35 * fit + 0.25 * pull + 0.25 * when + 0.15 * time)).rounded())

        let intensity: PlanIntensity
        if importance < 40 || timeAnswer == 1 {
            intensity = .light
        } else if importance >= 70 && timeAnswer >= 3 {
            intensity = .full
        } else {
            intensity = .steady
        }

        let areaKey = areaKeys[areaAnswer]
        let slot = anchors[slotAnswer]
        let anchor = slot == .anytime ? LocalPlanGenerator.anchor(forAreaKey: areaKey) : slot

        return QuizResult(
            importance: importance,
            intensity: intensity,
            areaKey: areaKey,
            anchor: anchor,
            minutesPerDay: minutesByTime[timeAnswer] ?? 10,
            stepCount: LocalPlanGenerator.stepCount(for: intensity)
        )
    }
}
