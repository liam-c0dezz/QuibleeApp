import Foundation

/// One of the four onboarding questions about how the person saves reels.
public struct MotivationQuestion: Identifiable, Equatable, Sendable {
    public let id: String
    public let prompt: String
    public let options: [String]
}

/// The person's four onboarding answers, each the index of the option they tapped.
/// Out-of-range values are clamped, so a stored answer can never break the read.
public struct MotivationAnswers: Codable, Equatable, Sendable {
    /// "Do you send motivational reels to yourself?" 0 yes all the time, 1 sometimes, 2 not really.
    public private(set) var q1: Int
    /// "How many a day?" 0: 1 or 2, 1: 3 to 5, 2: 6 to 10, 3: more than 10.
    public private(set) var q2: Int
    /// "How often do you actually act on one?" 0 almost never, 1 now and then, 2 most of the time.
    public private(set) var q3: Int
    /// "When you save one, do you know the next step?" 0 yes always, 1 roughly, 2 no idea.
    public private(set) var q4: Int

    public static let questions: [MotivationQuestion] = [
        MotivationQuestion(id: "q1", prompt: "Do you send motivational reels to yourself?",
                           options: ["Yes, all the time", "Sometimes", "Not really"]),
        MotivationQuestion(id: "q2", prompt: "How many a day?",
                           options: ["1 or 2", "3 to 5", "6 to 10", "More than 10"]),
        MotivationQuestion(id: "q3", prompt: "How often do you actually act on one?",
                           options: ["Almost never", "Now and then", "Most of the time"]),
        MotivationQuestion(id: "q4", prompt: "When you save one, do you know the next step?",
                           options: ["Yes, always", "Roughly", "No idea"])
    ]

    public init(q1: Int, q2: Int, q3: Int, q4: Int) {
        self.q1 = Self.clamp(q1, question: 0)
        self.q2 = Self.clamp(q2, question: 1)
        self.q3 = Self.clamp(q3, question: 2)
        self.q4 = Self.clamp(q4, question: 3)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            q1: try container.decode(Int.self, forKey: .q1), q2: try container.decode(Int.self, forKey: .q2),
            q3: try container.decode(Int.self, forKey: .q3), q4: try container.decode(Int.self, forKey: .q4)
        )
    }

    enum CodingKeys: String, CodingKey {
        case q1, q2, q3, q4
    }

    private static func clamp(_ value: Int, question: Int) -> Int {
        min(max(value, 0), questions[question].options.count - 1)
    }

    public var read: MotivationRead { MotivationRead(answers: self) }
}

/// Which kind of saver the answers describe.
public enum MotivationKind: String, Codable, CaseIterable, Sendable {
    case collector, sometimesDoer, finisher

    public var line: String {
        switch self {
        case .collector: return "You save plenty. The step after saving is what is missing."
        case .sometimesDoer: return "You act on some. A plan would catch the rest."
        case .finisher: return "You may not need me much. Have a look anyway."
        }
    }
}

/// The "motivation read": rough estimates drawn from the four answers. It mirrors the
/// approved preview exactly:
///   weekSaved    = round([10, 28, 56, 90][q2] x (q1 == 2 ? 0.3 : 1))
///   actedPercent = [5, 25, 70][q3]
///   lostPerWeek  = round(unrounded weekSaved x (1 - actedPercent / 100))
///   fit          = (q1: 2/1/0) + (q3: 2/1/0) + (q4 reversed: 0/1/2)
///   kind         = fit >= 4 collector, fit >= 2 sometimesDoer, else finisher
public struct MotivationRead: Equatable, Sendable {
    public static let savedPerWeek = [10, 28, 56, 90]
    public static let actedPercents = [5, 25, 70]
    public static let notReallyFactor = 0.3

    public let weekSaved: Int
    public let actedPercent: Int
    public let lostPerWeek: Int
    public let fit: Int
    public let kind: MotivationKind

    public init(answers: MotivationAnswers) {
        let factor = answers.q1 == 2 ? Self.notReallyFactor : 1
        let week = Double(Self.savedPerWeek[answers.q2]) * factor
        let acted = Self.actedPercents[answers.q3]
        weekSaved = Int(week.rounded())
        actedPercent = acted
        lostPerWeek = Int((week * (1 - Double(acted) / 100)).rounded())
        let fit = (2 - answers.q1) + (2 - answers.q3) + answers.q4
        self.fit = fit
        if fit >= 4 {
            kind = .collector
        } else if fit >= 2 {
            kind = .sometimesDoer
        } else {
            kind = .finisher
        }
    }
}
